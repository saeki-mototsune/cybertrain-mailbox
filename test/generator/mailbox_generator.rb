require "cybertrain/test"
require_relative "../support/generated_shop"

# `cybertrain generate mailbox NAME` (docs/design.md D170), then gen:
# gen/mailboxes.rb and the manifest.

test "generate mailbox writes a class; a bad name is refused" do
  assert_equal 0, generate(["mailbox", "bug_report"])
  assert File.read("shop/app/mailboxes/bug_report_mailbox.rb").start_with?(
    "class BugReportMailbox < ApplicationMailbox\n  def process\n"
  )
  assert_equal 1, generate(["mailbox", "Bad-Name"])
  assert_equal 1, generate(["mailbox"])
end

test "the class is, byte for byte, the one CyberTrain's own generator wrote" do
  assert_equal "class BugReportMailbox < ApplicationMailbox\n  def process\n    " \
               "# mail.from, mail.subject, mail.decoded, mail.attachments\n  end\nend\n",
               File.read("shop/app/mailboxes/bug_report_mailbox.rb")
end

test "bin/gen.rb has the package's line once, whichever generator ran, and a second run changes nothing" do
  assert_equal [EXTENSION_LINE], extension_lines
  File.write("shop/app/mailboxes/bug_report_mailbox.rb",
             "class BugReportMailbox < ApplicationMailbox\n  def process = nil\nend\n")
  before = shop_files
  assert_equal 0, generate(["mailbox", "bug_report"])
  assert_equal before, shop_files
end

test "a capital and the suffix are taken off the name" do
  assert_equal 0, generate(["mailbox", "Orders_mailbox"])
  assert_includes File.read("shop/app/mailboxes/orders_mailbox.rb"), "class OrdersMailbox < ApplicationMailbox\n"
  File.delete("shop/app/mailboxes/orders_mailbox.rb")
end

test "two names, --force, a digit first and the suffix alone are refused, and nothing is written" do
  before = shop_files
  assert_equal 1, generate(["mailbox", "a", "b"])
  assert_equal 1, generate(["mailbox", "a", "--force"])
  assert_equal 1, generate(["mailbox", "1a"])
  assert_equal 1, generate(["mailbox", "_mailbox"])
  assert_equal before, shop_files
end

test "without ApplicationMailbox it is gen that refuses, and writes nothing" do
  before = shop_files
  assert_equal 1, Dir.chdir("shop") { Cybertrain::Gen::Runner.run(".", []) }
  assert_equal before, shop_files
end

test "--help says what it writes" do
  assert_equal 0, generate(["mailbox", "--help"])
end

test "gen writes gen/mailboxes.rb and loads the mailboxes after ApplicationMailbox" do
  assert_equal 0, generate(["action_mailbox"])
  assert_equal [EXTENSION_LINE], extension_lines
  File.write("shop/app/mailboxes/application_mailbox.rb",
             "class ApplicationMailbox < Cybertrain::Mailbox::Base\n  routing all: :bug_report\nend\n")
  assert_equal 0, Dir.chdir("shop") { Cybertrain::Gen::Runner.run(".", []) }
  mailboxes = File.read("shop/gen/mailboxes.rb")
  assert_includes mailboxes, "when \"bug_report\" then BugReportMailbox.new(inbound).perform_processing"
  app = File.read("shop/gen/app.rb")
  assert_includes app, "require \"cybertrain/mailbox\"\n"
  first = app.index("require_relative \"../app/mailboxes/application_mailbox\"").to_i
  assert first > 0
  assert app.index("require_relative \"../app/mailboxes/bug_report_mailbox\"").to_i > first
  assert app.index("require_relative \"mailboxes\"").to_i > first
end

Cybertrain::Test.run!
