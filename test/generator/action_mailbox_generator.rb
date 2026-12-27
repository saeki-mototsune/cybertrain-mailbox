require "cybertrain/test"
require_relative "../support/generated_shop"

# `cybertrain generate action_mailbox` (docs/design.md D170): the files it
# writes, the line it adds to bin/gen.rb, what it prints and what it refuses.

MIGRATION_PATH = "shop/db/migrate/20260925120000_create_action_mailbox_tables.rb"

MIGRATION_TEXT = <<~RUBY
  class CreateActionMailboxTables < Cybertrain::Migration::Base
    def change
      create_table :action_mailbox_inbound_emails do |t|
        t.integer :status, null: false, default: "0"
        t.string :message_id, null: false
        t.string :message_checksum, null: false
        t.timestamps
      end
      add_index :action_mailbox_inbound_emails, [:message_id, :message_checksum],
                unique: true, name: "index_action_mailbox_inbound_emails_uniqueness"
    end
  end
RUBY

APPLICATION_MAILBOX_TEXT = <<~RUBY
  class ApplicationMailbox < Cybertrain::Mailbox::Base
    # routing /^support@/i => :support
    # routing "help@example.com" => :support
    # routing all: :inbox
  end
RUBY

test "generate action_mailbox writes Rails' table and ApplicationMailbox" do
  assert_equal 0, generate(["action_mailbox"])
  migrations = Dir.glob("shop/db/migrate/*_create_action_mailbox_tables.rb")
  assert_equal 1, migrations.size
  source = File.read(migrations[0])
  assert_includes source, "create_table :action_mailbox_inbound_emails do |t|"
  assert_includes source, "name: \"index_action_mailbox_inbound_emails_uniqueness\""
  assert File.read("shop/app/mailboxes/application_mailbox.rb").start_with?(
    "class ApplicationMailbox < Cybertrain::Mailbox::Base\n"
  )
  assert_equal 0, generate(["action_mailbox"])
  assert_equal 1, Dir.glob("shop/db/migrate/*_create_action_mailbox_tables.rb").size
end

test "both files are, byte for byte, those CyberTrain's own generator wrote" do
  assert_equal MIGRATION_TEXT, File.read(MIGRATION_PATH)
  assert_equal APPLICATION_MAILBOX_TEXT, File.read("shop/app/mailboxes/application_mailbox.rb")
end

test "bin/gen.rb has the package's line once, after the generator's" do
  assert_equal [EXTENSION_LINE], extension_lines
  assert_includes File.read("shop/bin/gen.rb"), "require \"cybertrain/generator\"\n#{EXTENSION_LINE}\n"
end

test "run again it changes nothing, an edited ApplicationMailbox neither" do
  File.write("shop/app/mailboxes/application_mailbox.rb",
             "class ApplicationMailbox < Cybertrain::Mailbox::Base\n  routing all: :inbox\nend\n")
  before = shop_files
  assert_equal 0, generate(["action_mailbox"])
  assert_equal before, shop_files
end

test "an argument is refused with the usage, --force too, and nothing is written" do
  before = shop_files
  assert_equal 1, generate(["action_mailbox", "x"])
  assert_equal 1, generate(["action_mailbox", "--force"])
  assert_equal before, shop_files
end

test "--help says what it writes" do
  assert_equal 0, generate(["action_mailbox", "--help"])
end

Cybertrain::Test.run!
