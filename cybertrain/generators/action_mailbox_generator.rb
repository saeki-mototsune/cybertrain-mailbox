# `cybertrain generate action_mailbox`: the migration of Rails' Action
# Mailbox table and app/mailboxes/application_mailbox.rb, each written once,
# and the line of bin/gen.rb with which `spin run gen` reads app/mailboxes.
require "cybertrain/cli/generator_base"
require_relative "mailbox/files"

class Cybertrain::Generators::ActionMailboxGenerator < Cybertrain::Generators::Base
  USAGE = "usage: cybertrain generate action_mailbox"

  usage <<~TEXT
    #{USAGE}

    Writes the migration of Rails' Action Mailbox table and
    app/mailboxes/application_mailbox.rb, and adds the line of bin/gen.rb that
    makes gen/mailboxes.rb of app/mailboxes. It needs `cybertrain generate
    active_storage`: the raw messages are blobs. A file that is there is left as
    it is.
  TEXT

  def generate
    refuse USAGE unless args.empty? && !force?

    files = Cybertrain::Generators::MailboxFiles
    files.write_once(root, migration_path("create_action_mailbox_tables"), files::MIGRATION)
    files.write_once(root, "app/mailboxes/application_mailbox.rb", files::APPLICATION_MAILBOX)
    add_gen_extension(files::EXTENSION)
    puts ""
    puts "next:"
    puts "  cybertrain generate active_storage  # unless done: the raw messages are blobs"
    puts "  cybertrain db migrate"
    puts "  cybertrain generate mailbox NAME    # then routing in app/mailboxes/application_mailbox.rb"
  end
end
