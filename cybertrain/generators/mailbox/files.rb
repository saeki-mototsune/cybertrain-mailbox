# What `cybertrain generate action_mailbox` and `cybertrain generate mailbox`
# (../action_mailbox_generator.rb, ../mailbox_generator.rb) write, and how: a
# file that is there stays as it is, whatever it holds. CRuby only: no program
# compiles it.
module Cybertrain
  module Generators
    module MailboxFiles
      # With this line in bin/gen.rb `spin run gen` writes gen/mailboxes.rb.
      EXTENSION = "cybertrain/generator/mailbox"

      # Rails' table. The raw messages are Active Storage blobs.
      MIGRATION = <<~RUBY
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

      APPLICATION_MAILBOX = <<~RUBY
        class ApplicationMailbox < Cybertrain::Mailbox::Base
          # routing /^support@/i => :support
          # routing "help@example.com" => :support
          # routing all: :inbox
        end
      RUBY

      # The class of app/mailboxes/<under>_mailbox.rb.
      # @param under [String] "bug_report"
      # @return [String]
      def self.mailbox_source(under)
        klass = under.split("_").map(&:capitalize).join
        "class #{klass}Mailbox < ApplicationMailbox\n  def process\n    # mail.from, mail.subject, " \
          "mail.decoded, mail.attachments\n  end\nend\n"
      end

      # Writes root/path unless it is there, and prints which.
      # @return [nil]
      def self.write_once(root, path, source)
        full = File.join(root, path)
        if File.exist?(full)
          puts "identical #{path}"
        else
          dir = File.dirname(full)
          Dir.mkdir(dir) unless File.directory?(dir)
          File.write(full, source)
          puts "create #{path}"
        end
        nil
      end
    end
  end
end
