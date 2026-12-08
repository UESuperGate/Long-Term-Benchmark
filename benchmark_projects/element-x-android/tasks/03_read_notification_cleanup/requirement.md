# Dismiss notifications of rooms read elsewhere, and show the total unread count

Element X Android `v26.09.4` → `v26.10.0`.

When a user reads a room on another device, its notification stays in this device's notification
shade until the user opens the room here. This release dismisses such notifications automatically,
fixes how thread notifications are mapped back to their room, makes the logged in event processing
safe to start more than once, and shows the total unread count on the home screen.

## Dismissing notifications of read rooms

- While the logged in flow is observing events, every **sync heartbeat** (each sync response, even an
  empty one) checks the displayed notifications of the session.
- For each displayed notification whose tag identifies a room, the room's info is read from the session
  client. If the room has **no** unread notifications, unread messages, or unread mentions, its
  notification is dismissed. Rooms with any unread count keep their notification.
- Message notification tags are the room id, or `<roomId>|<threadId>` for thread notifications; a tag
  that does not start with a valid room id (for instance the fallback notification's tag) is ignored.
- Notifications of rooms the client cannot resolve are left alone.
- If the session client cannot be restored, nothing is dismissed; the next heartbeat tries again.
- After dismissing, the group summary notification is dismissed if it is the only notification left
  (existing behavior of the other clearing paths).

## Logged in event processing lifecycle

- The logged in flow starts observing when it is created and stops when it is destroyed.
- Starting to observe while already observing must not start a second observation (no duplicate
  snackbars, no duplicate cleanup).
- Stopping cancels all observation: membership change snackbars and heartbeat cleanup.
- Existing membership snackbars (left room/space, rejected invite, cancelled knock) are unchanged.

## Total unread count on the home screen

- The home screen state exposes the total unread count across rooms, read from the session client
  when the screen is created and read again after every sync heartbeat. If it cannot be read, it is 0.
- The Chats navigation item shows that count as a counter, only when it is greater than 0.

## Out of scope

Rendering of new notifications, notification settings, multi-account counts, and UI styling.
