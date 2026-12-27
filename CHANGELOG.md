# Changelog

## 0.1.0 (not released)

- Receiving mail, which CyberTrain 0.6.1 held itself: the relay ingress,
  mailboxes and `InboundMail`, under the same `require "cybertrain/mailbox"`
  and `require "cybertrain/inbound_mail"`.
- `cybertrain/generator/mailbox`, with which `spin run gen` writes
  `gen/mailboxes.rb` of `app/mailboxes`. The mailboxes load after the
  controllers and their concerns, where they loaded before them.
- `cybertrain generate action_mailbox` and `cybertrain generate mailbox NAME`,
  which also add that line to `bin/gen.rb`.
