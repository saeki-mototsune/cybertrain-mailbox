# `cybertrain generate mailbox NAME`: app/mailboxes/NAME_mailbox.rb, written
# once, and the line of bin/gen.rb with which `spin run gen` reads
# app/mailboxes.
require "cybertrain/cli/generator_base"
require_relative "mailbox/files"

class Cybertrain::Generators::MailboxGenerator < Cybertrain::Generators::Base
  USAGE = "usage: cybertrain generate mailbox NAME"

  usage <<~TEXT
    #{USAGE}

    Writes app/mailboxes/NAME_mailbox.rb, a mailbox with `process`, and adds the
    line of bin/gen.rb that makes gen/mailboxes.rb of app/mailboxes. Its base
    class and the table are `cybertrain generate action_mailbox`'s. A file that
    is there is left as it is.
  TEXT

  def generate
    refuse USAGE unless args.size == 1 && !force?

    under = args[0].downcase.delete_suffix("_mailbox")
    refuse "a mailbox name is lower-case letters, digits and _ (support, bug_report)" unless under.match?(/\A[a-z][a-z0-9_]*\z/)

    files = Cybertrain::Generators::MailboxFiles
    files.write_once(root, "app/mailboxes/#{under}_mailbox.rb", files.mailbox_source(under))
    add_gen_extension(files::EXTENSION)
    puts ""
    puts "next:"
    puts "  routing ... => :#{args[0].downcase}  # in app/mailboxes/application_mailbox.rb"
  end
end
