---
name: catch-up
description: How to summarize what happened on WhatsApp in a period (today, since yesterday, this week) with get_digest and list_chats, and point out what is waiting for the user, without marking anything as read.
---
# Catching up on WhatsApp

For "what did I miss", "summarize today", "anything I need to answer?". It only reads.

## 1. Get the period

Call `get_digest` with `after` (and `before` for a closed period; the default is now). Give the
user's offset, since a date alone is UTC: today in Brasília is
`after: "2026-11-04T00:00:00-03:00"`.

The digest lists chats busiest first. Each chat has a heading with its name, JID, the number of
messages in the period and the unread count, then its latest messages in order (oldest first).

- `max_chats` (default 20, at most 100) and `max_messages_per_chat` (default 30, at most 100) cap it.
  When a chat's count is above the messages shown, it was cut: read the rest with `list_messages`
  (`chat_jid`, the same `after`, `include_context: false`) if it matters.
- For only what is still unread: `list_chats` with `unread_only: true`, then the digest or
  `list_messages` for those chats.

## 2. Write the summary

- One short block per chat that matters, busiest or most important first. Group the noise
  (stickers, "ok", "kkk", reactions) into a line or leave it out.
- Say who said what, with names, and keep dates and times people committed to.
- Put first what waits for the user: direct questions, requests, invitations and deadlines, and
  chats where the last message is not `Me`.
- Voice notes come as their transcript in the text. Say a point came from a voice note when that
  matters, since transcripts can be wrong.
- Do not invent context the messages do not have. If something is unclear, say so and offer to
  read more of the chat.

## 3. Afterwards

- Do not call `mark_chat_read` unless the user asks: it sends blue ticks to the other people.
- Answering a chat is a separate step: see the `reply-with-care` skill.
