# Global search: recent searches and search backfill

Element X Android `v26.09.2` → `v26.10.0`.

The home screen global search lets users search rooms (by name) and messages. This release adds a
history of recent searches, a foreground backfill of the message search index while search is open,
and restricts room results to rooms the user has joined.

## Room results

- Room results only include rooms the user has **joined** (invites and other memberships are excluded),
  still matched by normalized room name.

## Search backfill

- While message search is enabled (`MessageSearch` feature flag), opening the search screen starts a
  **foreground** search backfill through the SDK's search backfill service.
- The app watches the running backfill. Once it completes, its handle is released and no new backfill is
  started for the rest of the screen's lifetime, even if search is closed and reopened.
- Closing search while a backfill is still running releases it; opening search again starts a new one.
- If the SDK refuses to start a backfill (for instance one is already running), nothing needs to be
  released; the next time search is opened a start is attempted again.
- No backfill is started while message search is disabled.

## Recent searches

- The history holds two kinds of entries: **queries** and **rooms**. It is ordered most recent first.
- Triggering the keyboard search action records the current query (as typed) unless it is blank.
- Opening a room or message from the search results records that room.
- Recording an entry that already exists moves it to the front instead of duplicating it.
- At most **25** entries are kept; the oldest ones are dropped.
- The history is persisted per session in a `search_history` file in the session file directory, as a
  JSON array of `{"type": "query", "term": ...}` and `{"type": "room", "roomId": ...}` objects, most recent
  first. It is written after every change. An unreadable file is treated as an empty history (and replaced on
  the next change).
- The displayed history maps entries to list items; room entries whose room the session doesn't know
  are not displayed, but stay persisted.
- Selecting a recent **query** fills the search field with it and shows the room results for it (the
  target switches to rooms). The history order doesn't change.
- Selecting a recent **room** opens that room, which records it again (moving it to the front).
- Users can remove a single entry, or clear the whole history, which deletes the persisted file.

## Out of scope

UI layout and animations, background (WorkManager) backfill scheduling, message search pagination,
encryption of the history file.
