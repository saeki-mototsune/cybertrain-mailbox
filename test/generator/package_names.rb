require "cybertrain/test"
require "cybertrain/preview"
require "cybertrain"
require "cybertrain/mailbox"
require "cybertrain/generator"
require "cybertrain/generator/mailbox"
require "cybertrain/cli/port/scan/services/mail"

# CyberTrain holds names of this package as data, since it cannot read the
# package: what `cybertrain port` lets a mailbox call on `mail`, and the errors
# a job may name in retry_on. This holds those lists to what the package
# defines. CRuby only, as the tests beside it.

ROOT = File.expand_path("../..", __dir__)
PORT = Cybertrain::CLI::Port::MailScan
ERRORS = Cybertrain::Gen::JobScan::FRAMEWORK_ERRORS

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
end

Cybertrain::Test.run!
