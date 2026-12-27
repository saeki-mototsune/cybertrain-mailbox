# Receiving mail (app/mailboxes) as an extension of gen: gen/mailboxes.rb
# while app/mailboxes has a class, and the lines of both in gen/app.rb.
require "cybertrain/generator/extension"
require "cybertrain/generator/source_text"
require "cybertrain/generator/mailbox_scan"

module Cybertrain
  module Gen
    class MailboxExtension < Extension
      def extension_name = "mailbox"

      # What MailboxScan cannot read, and a routing whose mailbox is not
      # there, which the emitter finds.
      def extension_refusal(tree)
        infos = MailboxScan.scan_dir("#{tree.tree_root}/app/mailboxes")
        MailboxesEmitter.emit(infos) unless infos.empty?
        ""
      rescue MailboxScan::Error => e
        e.message
      end

      def extension_outputs(tree)
        out = Array.new(0) { ["", ""] }
        infos = MailboxScan.scan_dir("#{tree.tree_root}/app/mailboxes")
        out << [MailboxesEmitter::PATH, MailboxesEmitter.emit(infos)] unless infos.empty?
        out
      end

      def extension_files = [[MailboxesEmitter::PATH, MailboxesEmitter::HEADER]]

      def extension_requires(root)
        out = Array.new(0) { "" }
        out << "cybertrain/mailbox" if mailbox_classes?(root)
        out
      end

      # Every file of app/mailboxes, ApplicationMailbox's first, then
      # gen/mailboxes.rb, which reopens their classes.
      def extension_loads(root)
        out = Array.new(0) { "" }
        base = "../app/mailboxes/application_mailbox"
        files = SourceText.ruby_files("#{root}/app/mailboxes").map do |path|
          "../#{path.delete_prefix("#{root}/").delete_suffix(".rb")}"
        end
        out << base if files.include?(base)
        files.each { |file| out << file unless file == base }
        out << "mailboxes" if mailbox_classes?(root)
        out
      end

      private

      def mailbox_classes?(root) = !MailboxScan.scan_dir("#{root}/app/mailboxes").empty?
    end
  end
end

Cybertrain::Gen::Extensions.register_extension(Cybertrain::Gen::MailboxExtension.new)
