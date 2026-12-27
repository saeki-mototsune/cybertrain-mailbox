require "cybertrain/test"
require "cybertrain/preview"
require "cybertrain"
require "cybertrain/mailbox"
require "cybertrain/generator"
require "cybertrain/generator/mailbox"
require "cybertrain/cli"
require "cybertrain/cli/port/scan/services/mail"
require_relative "../../cybertrain/generators/mailbox_generator"

# CyberTrain holds names of this package as data, since it cannot read the
# package: what `cybertrain port` lets a mailbox call on `mail`, the errors a
# job may name in retry_on, the catalog `cybertrain generate`, `spin run gen`
# and `cybertrain update` name the package from, and what the core may not
# mention. This holds those lists to what the package defines. CRuby only, as
# the tests beside it.

ROOT = File.expand_path("../..", __dir__)
PORT = Cybertrain::CLI::Port::MailScan
ERRORS = Cybertrain::Gen::JobScan::FRAMEWORK_ERRORS
Catalog = Cybertrain::FeatureCatalog
PACKAGE = "cybertrain-mailbox"
MOVE = Cybertrain::CLI::PackageMigration::MOVES.find { |one| one[0] == "mailbox" }

framework = File.expand_path("../..", $LOADED_FEATURES.find { |path| path.end_with?("/cybertrain/cli.rb") })
CLOSURE = File.read(File.join(framework, "script/check-core-closure"))

# The package's files the application compiles: all but the generators', which
# CRuby alone loads, and gen's.
RUNTIME_FILES = Dir.glob("cybertrain/**/*.rb", base: ROOT)
                   .reject { |path| path.start_with?("cybertrain/generators/", "cybertrain/generator/") }.sort

# The optional subsystems a subsystem loads, by the catalog's rows, itself not.
def loaded_by(name, found = [])
  row = Catalog::ROWS.find { |one| one[0] == name }
  row[5].split.each do |other|
    next if found.include?(other)

    found << other
    loaded_by(other, found)
  end
  found
end

test "every name cybertrain port knows of a received mail is a public method of InboundMail" do
  assert PORT::INBOUND_MAIL.size > 10
  assert_equal [], PORT::INBOUND_MAIL - Cybertrain::InboundMail.public_instance_methods(false)
end

test "the errors a job may name are the package's, each with the file that defines it" do
  # Every exception class of the runtime: [name, the file under cybertrain/].
  defined = [Cybertrain::InboundMail, Cybertrain::InboundEmail, Cybertrain::Mailbox].flat_map do |holder|
    holder.constants(false).map { |name| holder.const_get(name) }
          .select { |one| one.is_a?(Class) && one < StandardError }
          .map { |one| [one.name, Object.const_source_location(one.name)[0].delete_prefix("#{ROOT}/cybertrain/").delete_suffix(".rb")] }
  end
  assert_equal 2, defined.size
  assert_equal defined.sort, ERRORS.select { |row| row[1].start_with?("mailbox", "inbound_mail") }.sort
  names = defined.map { |row| row[0] }.sort
  assert_equal names.map { |name| [name, "mailbox"] }, Cybertrain::Gen::JobScan::PACKAGE_ERRORS.sort
  assert_equal names, MOVE[4].split.sort
end

test "the catalog's row is the subsystem the package's files are, with those they require" do
  rows = Catalog::ROWS.select { |one| one[6] == PACKAGE }
  # No view helper, role or command.
  assert_equal [["mailbox", "cybertrain/mailbox", "", "", ""]], rows.map { |row| row[0, 5] }
  assert File.file?(File.join(ROOT, "cybertrain/mailbox.rb"))
  required = RUNTIME_FILES.flat_map { |path| File.read(File.join(ROOT, path)).scan(/^require "([^"]+)"/).flatten }
  optional = required.uniq.filter_map { |spec| Catalog::ROWS.find { |one| one[1] == spec && one[6] != PACKAGE }&.first }
  assert_equal (optional + optional.flat_map { |name| loaded_by(name) }).uniq.sort, loaded_by("mailbox").sort
end

# Whether the release a catalog row names may stand beside spin.toml's
# version. The catalog may be behind: a version is bumped here before there is
# a release for CyberTrain to name. It may not be ahead.
def release_not_newer?(ref, version)
  ref.match?(/\Av\d+\.\d+\.\d+\z/) && Gem::Version.new(ref.delete_prefix("v")) <= Gem::Version.new(version)
end

test "a release of the catalog newer than spin.toml's version does not pass" do
  assert release_not_newer?("v0.1.0", "0.1.0")
  assert release_not_newer?("v0.9.0", "0.10.0")
  assert !release_not_newer?("v0.1.1", "0.1.0")
  assert !release_not_newer?("v0.10.0", "0.9.0")
  assert !release_not_newer?("main", "0.1.0")
end

test "the catalog has the package's release, its line for gen and its generators" do
  version = File.read(File.join(ROOT, "spin.toml"))[/^version = "([^"]+)"/, 1]
  row = Catalog::PACKAGES.find { |one| one[0] == PACKAGE }
  assert_equal [PACKAGE, "https://github.com/saeki-mototsune/cybertrain-mailbox"], row[0, 2]
  assert release_not_newer?(row[2], version), "the catalog names #{row[2]}, spin.toml has #{version}"
  lines = Catalog::GEN_LINES.select { |one| one[0] == "mailbox" }.map { |one| one[1] }
  assert_equal [Cybertrain::Generators::MailboxFiles::EXTENSION], lines
  assert File.file?(File.join(ROOT, "#{lines[0]}.rb"))
  files = Dir.glob("*_generator.rb", base: File.join(ROOT, "cybertrain/generators"))
  assert_equal files.map { |file| file.delete_suffix("_generator.rb") }.sort,
               Catalog::GENERATORS.select { |one| one[1] == PACKAGE }.map { |one| one[0] }.sort
end

test "every file an application may require is a use for gen, and with gen's own for cybertrain update" do
  under = ->(files, spec) { files.any? { |file| spec == file || spec.start_with?("#{file}/") } }
  specs = RUNTIME_FILES.map { |path| path.delete_suffix(".rb") }
  assert_equal [], specs.reject { |spec| under.call(Cybertrain::Gen::Extensions::MAIL_FILES, spec) }
  gens = Dir.glob("cybertrain/generator/**/*.rb", base: ROOT).map { |path| path.delete_suffix(".rb") }
  assert_equal [], (specs + gens).reject { |spec| under.call([Catalog.require_line("mailbox")] + MOVE[3].split, spec) }
end

test "script/check-core-closure keeps the package's files and constants from the core" do
  row = CLOSURE[/^  "mailbox" => \{\n.*?^  \}/m].to_s
  patterns = row[/files: %w\[([^\]]*)\]/, 1].to_s.split
  assert_equal [], RUNTIME_FILES.reject { |path| patterns.any? { |pattern| File.fnmatch?(pattern, path) } }
  assert_equal [], patterns.reject { |pattern| RUNTIME_FILES.any? { |path| File.fnmatch?(pattern, path) } }
  constants = Cybertrain.constants.select do |name|
    Cybertrain.const_source_location(name).to_a[0].to_s.start_with?("#{ROOT}/cybertrain/")
  end
  assert_equal constants.map(&:to_s).sort, row[/constants: %w\[([^\]]*)\]/, 1].to_s.split.sort
end

Cybertrain::Test.run!
