require "tmpdir"
require "stringio"
require "cybertrain/cli/generator_gems"
require "cybertrain/generator/runner"
require "cybertrain/generator/mailbox"
require_relative "file_tree"

# The application of test/generator/*_generator.rb: `cybertrain new shop` in a
# scratch directory, the current one, removed at the end. CRuby only.
ENV["CYBERTRAIN_TIMESTAMP"] = "20260925120000"
TMP = Dir.mktmpdir("cybertrain-mailbox-generators")
Dir.chdir(TMP)

at_exit do
  Dir.chdir("/")
  FileTree.remove(TMP)
end

# The directory of this package.
PACKAGE = File.expand_path("../..", __dir__)

# What the block prints.
def capture
  before = $stdout
  $stdout = StringIO.new
  yield
  $stdout.string
ensure
  $stdout = before
end

# What `cybertrain generate ARGS` exits with inside the application, which
# depends on this package.
def generate(args)
  toml = File.read("shop/spin.toml")
  File.write("shop/spin.toml", "#{toml}cybertrain-mailbox = { path = \"#{PACKAGE}\" }\n") unless toml.include?("cybertrain-mailbox")
  Dir.chdir("shop") { Cybertrain::CLI::GeneratorGems.run(["generate"] + args) }
end

# Every file of the application, by its path, with its text.
def shop_files
  Dir.glob("**/*", File::FNM_DOTMATCH, base: "shop").select { |path| File.file?("shop/#{path}") }
     .sort.to_h { |path| [path, File.binread("shop/#{path}")] }
end

# The lines of bin/gen.rb that require this package's half of gen.
def extension_lines
  File.read("shop/bin/gen.rb").lines.map(&:chomp).select { |line| line.include?("cybertrain/generator/mailbox") }
end

EXTENSION_LINE = "require \"cybertrain/generator/mailbox\""

capture { Cybertrain::CLI::NewApp.create("shop", "{ path = \"../cybertrain\" }") }
