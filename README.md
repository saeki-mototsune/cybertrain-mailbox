# cybertrain-mailbox

Receiving mail in [CyberTrain](https://github.com/saeki-mototsune/CyberTrain)
applications, as Rails' Action Mailbox does it: a mail server posts each
message to the application, which stores it, and a job routes it to a mailbox
class. `Cybertrain::InboundMail`, which reads the message, works without the
rest. It is a spin package, compiled into the application that depends on it.

```sh
cybertrain spin add cybertrain-mailbox --git https://github.com/saeki-mototsune/cybertrain-mailbox --ref v0.1.0
cybertrain generate active_storage   # unless the application has it: the raw messages are blobs
cybertrain generate action_mailbox
cybertrain generate mailbox support
cybertrain db migrate
```

It needs CyberTrain 0.7.0 or newer. Of the older releases only 0.6.1 receives
mail, with these files in CyberTrain itself.

`generate action_mailbox` writes the migration of Rails' table
`action_mailbox_inbound_emails` and `app/mailboxes/application_mailbox.rb`;
`generate mailbox NAME` writes `app/mailboxes/NAME_mailbox.rb`. Each leaves a
file that is there as it is, and adds one line to `bin/gen.rb`, after `require
"cybertrain/generator"`:

```ruby
require "cybertrain/generator/mailbox"
```

With mailboxes written by hand, add that line by hand.

## Mailboxes

```ruby
# app/mailboxes/application_mailbox.rb
class ApplicationMailbox < Cybertrain::Mailbox::Base
  routing /^support@/i => :support
  routing "billing@example.com" => :billing
  routing all: :inbox
end

# app/mailboxes/support_mailbox.rb
class SupportMailbox < ApplicationMailbox
  before_processing :require_customer

  def process
    customer = Customer.find_by(email: mail.from.first)
    Ticket.create!(customer_id: customer.id, title: mail.subject, body: mail.decoded)
  end

  def require_customer
    return if Customer.where(email: mail.from.first).exists?

    bounce_with Cybertrain::MailMessage.new(to: mail.from.first, from: "support@example.com",
                                            subject: "Unknown sender", body: "Sign up first.")
  end
end
```

`spin run gen` then writes `gen/mailboxes.rb`, the routing and the callbacks,
and `gen/app.rb` requires `cybertrain/mailbox` and loads both: the programs in
`bin/` need no line. CyberTrain's
[guide](https://github.com/saeki-mototsune/CyberTrain/blob/main/docs/guide/external-services.md#receiving-e-mail)
has the rest: the order in which a message is routed, what `mail` answers, the
charsets, and the test helpers `receive_inbound_email_from_mail` and
`receive_inbound_email_from_source`.

| `require` | |
| --- | --- |
| `cybertrain/mailbox` | the ingress, the table's rows, the routing job and `Cybertrain::Mailbox::Base`. It loads the jobs, the mailer and `deliver_later` |
| `cybertrain/inbound_mail` | `Cybertrain::InboundMail.parse`, alone: for a program that reads messages from elsewhere |
| `cybertrain/generator/mailbox` | `gen/mailboxes.rb` and the lines in `gen/app.rb` |

`require "cybertrain"` loads none of them.

## The ingress

The mail server, or the mail service that forwards raw messages, posts each
one:

```sh
curl -u "actionmailbox:$PASSWORD" -H "Content-Type: message/rfc822" --data-binary @message.eml \
  https://example.com/rails/action_mailbox/relay/inbound_emails
```

`PASSWORD` is the application's `CYBERTRAIN_INBOUND_EMAIL_PASSWORD`
(`c.inbound_email_password` in `config/app.rb`). Until one is set the path is
a 404. The answer is 204 for a message that was stored, or was already; 405
for another method than POST; 401 for another password; 415 for another
`Content-Type` than `message/rfc822`; 413 for a message that is too large.

A message may have 25 MiB, but the server takes only `c.max_body_bytes` of any
request, 10 MiB unless set. For larger mails raise it for this path:

```ruby
c.body_limits = { "/rails/action_mailbox/" => 26_214_400 }
```

## What CyberTrain keeps

Sending mail, and the setting `inbound_email_password`. An application that
only sends mail needs no package.

## Development

```sh
spin test                         # script/generator-test and script/test: what `spin publish` asks for
script/test                       # every test, compiled: some minutes each
script/test mailbox gen_mailbox   # these ones
script/test --cruby               # the same under Ruby, in seconds: no proof that they compile
script/generator-test             # what the generators write, and CyberTrain's lists of names; needs no Spinel
script/application-test           # an application with a mailbox, built, served and sent mails
script/jis-table                  # writes cybertrain/inbound_mail/jis_table.rb from Ruby's converters
```

They use a checkout of CyberTrain in `../CyberTrain`, or in `CYBERTRAIN_ROOT`,
and need Ruby; `script/test` and `script/application-test` also need the
Spinel release that checkout pins on `PATH`.

`spin test`, which `spin publish` runs first, is the program `test/package.rb`:
it runs `script/generator-test` and `script/test`, compiled, and shows their
output only when they fail. The tests in `test/framework` need the framework,
which this package does not depend on, so `script/test` runs them in a package
that depends on both.

CI (`.github/workflows/ci.yml`) runs all of the above on the CyberTrain branch
or release `FRAMEWORK_REF` names, and once a week on CyberTrain's main.

## License

MIT, see [LICENSE](LICENSE).
