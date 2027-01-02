require "tmpdir"
require "cybertrain/test"
require "cybertrain/router"
require "cybertrain/generator"
require "cybertrain/generator/mailbox"
require "cybertrain/generator"
require "cybertrain/generator/mailbox"
require_relative "support/file_tree"

# What `spin run gen` makes of app/mailboxes (docs/design.md D170) with this
# package's line in bin/gen.rb: gen/mailboxes.rb, equal to the one
# test/framework/mailbox.rb runs, and its lines in gen/app.rb; and what it refuses. The
# generator's two requires are here twice, as nothing says that an
# application has them once. The scratch application is the current directory,
# which gen names its files by. Text only (no database).
GEN_MAILBOX_FIXTURE = Dir.pwd + "/test/fixtures/gen_mailbox"
GEN_MAILBOX_ROOT = Dir.mktmpdir("cybertrain-gen-mailbox")
Dir.chdir(GEN_MAILBOX_ROOT)
at_exit do
  Dir.chdir("/")
  FileTree.remove(GEN_MAILBOX_ROOT)
end

APPLICATION_MAILBOX = "app/mailboxes/application_mailbox.rb"
SUPPORT_MAILBOX = "app/mailboxes/support_mailbox.rb"

def put(rel, source)
  FileTree.make_dirs(File.dirname(rel))
  File.write(rel, source)
  nil
end

def gen(args = [""])
  Cybertrain::Gen::Runner.run(".", args.reject { |arg| arg == "" })
end

# Every file under dir with what it holds, in one String.
def tree_text(dir)
  out = +""
  Dir.children(dir).sort.each do |name|
    path = "#{dir}/#{name}"
    out << (File.directory?(path) ? tree_text(path) : "== #{path}\n#{File.read(path)}")
  end
  out
end

# The numbers of the lines `wanted` in text, 0 for one that is not there or
# there twice.
def places(text, wanted)
  lines = text.split("\n")
  wanted.map { |line| lines.count(line) == 1 ? lines.index(line).to_i + 1 : 0 }
end

# app/mailboxes with these two files and no other.
def mailboxes(application, support)
  FileTree.remove("app/mailboxes")
  put(APPLICATION_MAILBOX, application) unless application == ""
  put(SUPPORT_MAILBOX, support) unless support == ""
  nil
end

# gen's exit status for these two files; the line it prints is in the
# snapshot of this test, one a call. Whatever it says, no file changes.
def refused(application, support)
  mailboxes(application, support)
  before = tree_text(".")
  status = gen
  assert_equal before, tree_text(".")
  assert_equal status, gen(["--check"])
  assert_equal before, tree_text(".")
  status
end

put("app/controllers/application_controller.rb", "class ApplicationController < Cybertrain::Controller\nend\n")
Cybertrain::Routes.reset!
Cybertrain::Routes.draw { get "/", to: "home#index" }
put("app/controllers/home_controller.rb", "class HomeController < ApplicationController\n  def index\n  end\nend\n")

test "one extension, mailbox, is registered" do
  assert_equal ["mailbox"], Cybertrain::Gen::Extensions::ALL.map(&:extension_name)
  assert !Cybertrain::Gen::Extensions.register_extension(Cybertrain::Gen::MailboxExtension.new)
  assert_equal 1, Cybertrain::Gen::Extensions::ALL.size
end

test "an application without mailboxes gets nothing of it" do
  assert_equal 0, gen
  put("app/mailboxes/.keep", "")
  assert_equal 0, gen(["--check"])
  assert !File.exist?("gen/mailboxes.rb")
  app = File.read("gen/app.rb")
  assert_includes app, "require_relative \"concerns\"\n"
  assert app.index("mailbox").nil?, app
end

test "gen/mailboxes.rb is the fixture's, and gen/app.rb loads the mailboxes after the concerns, before the tasks" do
  FileTree.copy(GEN_MAILBOX_FIXTURE + "/app/mailboxes", "app/mailboxes")
  put("app/mailers/user_mailer.rb",
      "class UserMailer < Cybertrain::Mailer::Base\n  def hello\n    mail(to: \"ann@example.com\", subject: \"Hello\")\n  end\nend\n")
  put("app/views/user_mailer/hello.text.erb", "Hello\n")
  put("lib/tasks/sweep.rake", "task :sweep do\n  puts \"swept\"\nend\n")
  assert_equal 0, gen
  assert_equal File.read(GEN_MAILBOX_FIXTURE + "/gen/mailboxes.rb"), File.read("gen/mailboxes.rb")
  found = places(File.read("gen/app.rb"),
                 ["require \"cybertrain/mailer/base\"",
                  "require \"cybertrain/mailbox\"",
                  "require_relative \"routes\"",
                  "require_relative \"../app/controllers/home_controller\"",
                  "require_relative \"concerns\"",
                  "require_relative \"../app/mailboxes/application_mailbox\"",
                  "require_relative \"../app/mailboxes/billing_mailbox\"",
                  "require_relative \"../app/mailboxes/support_mailbox\"",
                  "require_relative \"mailboxes\"",
                  "require_relative \"tasks/sweep\""])
  assert !found.include?(0), File.read("gen/app.rb")
  assert_equal found.sort, found
  assert_equal 0, gen(["--check"])
end

test "a file of app/mailboxes without a class is loaded, and nothing is written for it" do
  FileTree.remove("app/mailboxes")
  put("app/mailboxes/greeting.rb", "module Greeting\n  WORD = \"Hello\"\nend\n")
  assert_equal 1, gen(["--check"])
  assert File.exist?("gen/mailboxes.rb")
  assert_equal 0, gen
  assert !File.exist?("gen/mailboxes.rb")
  app = File.read("gen/app.rb")
  assert_includes app, "require_relative \"../app/mailboxes/greeting\"\n"
  assert !app.include?("require_relative \"mailboxes\""), app
  assert !app.include?("require \"cybertrain/mailbox\""), app
end

test "without the last mailbox gen/mailboxes.rb goes, unless it is not gen's" do
  mailboxes("class ApplicationMailbox < Cybertrain::Mailbox::Base\nend\n", "")
  assert_equal 0, gen
  assert File.exist?("gen/mailboxes.rb")
  FileTree.remove("app/mailboxes")
  assert_equal 1, gen(["--check"])
  assert File.exist?("gen/mailboxes.rb")
  assert_equal 0, gen
  assert !File.exist?("gen/mailboxes.rb")
  assert !File.read("gen/app.rb").include?("mailbox")
  put("gen/mailboxes.rb", "# written by hand\n")
  assert_equal 0, gen
  assert_equal "# written by hand\n", File.read("gen/mailboxes.rb")
  File.delete("gen/mailboxes.rb")
end

BASE = "class ApplicationMailbox < Cybertrain::Mailbox::Base\n"
SUPPORT = "class SupportMailbox < ApplicationMailbox\n"

test "a mailbox gen cannot read is refused in one line, and no file is written or removed" do
  mailboxes("#{BASE}  routing all: :support\nend\n", "#{SUPPORT}end\n")
  assert_equal 0, gen
  assert_equal 1, refused("", "#{SUPPORT}end\n")
  assert_equal 1, refused("#{BASE}  routing all: :ghost\nend\n", "")
  assert_equal 1, refused("#{BASE}end\n", "#{SUPPORT}  routing all: :support\nend\n")
  assert_equal 1, refused("#{BASE}  routing ->(mail) { true } => :support\nend\n", "")
  assert_equal 1, refused("#{BASE}  routing /^a@/z => :support\nend\n", "")
  assert_equal 1, refused("#{BASE}  routing \"a@example.com\"\nend\n", "")
  assert_equal 1, refused("#{BASE}  routing \"a@example.com\" => \"support\"\nend\n", "")
  assert_equal 1, refused("#{BASE}  routing all: \"support\"\nend\n", "")
  assert_equal 1, refused("#{BASE}    routing all: :support\nend\n", "")
  assert_equal 1, refused("#{BASE}  LOG = 1; routing all: :support\nend\n", "")
  assert_equal 1, refused("class ApplicationMailbox < Cybertrain::Mailbox::Base; routing all: :support; end\n", "")
  assert_equal 1, refused("#{BASE}end\n", "#{SUPPORT}  before_processing \"check\"\nend\n")
  assert_equal 1, refused("#{BASE}end\n", "#{SUPPORT}  after_processing :a, :b\nend\n")
  assert_equal 1, refused("#{BASE}  NOTE = <<~TEXT\n    never closed\nend\n", "")
end

test "mailboxes read the same lines as components and Current" do
  boxes = Array.new(0) { Cybertrain::Gen::MailboxInfo.new("", "", "") }
  Cybertrain::Gen::MailboxScan.scan_file("app/mailboxes/application_mailbox.rb",
                                         "class ApplicationMailbox < Cybertrain::Mailbox::Base\n  routing(all: :inbox)\nend\n", boxes)
  assert_equal "inbox", boxes[0].routes[0].route_mailbox
  msg = assert_raises("MailboxScan::Error") do
    Cybertrain::Gen::MailboxScan.scan_file("app/mailboxes/application_mailbox.rb",
                                           "class ApplicationMailbox < Cybertrain::Mailbox::Base\n    routing all: :inbox\nend\n", boxes)
  end
  assert_equal "app/mailboxes/application_mailbox.rb:2: gen reads routing only in the body of a top-level class, " \
               "indented by two spaces", msg
end

Cybertrain::Test.run!
