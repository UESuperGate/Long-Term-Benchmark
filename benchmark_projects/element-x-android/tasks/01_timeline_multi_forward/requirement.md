# Timeline multi-select forwarding

Element X Android `v26.09.4` → `v26.10.1`.

Today a user can forward one message at a time: the **Forward** action of a message opens a room
picker, and the message is sent to the picked rooms. This release lets users select several
messages in the timeline and forward them together, and reworks the room picker used for
forwarding. All the new behavior is gated by the `MessageMultiSelect` feature flag.

## Selection mode

- With `MessageMultiSelect` enabled, the **Forward** message action no longer opens the room
  picker. It enters a selection mode for forwarding, with that message selected. With the flag
  disabled, the action keeps opening the room picker for that single message.
- In selection mode, tapping a message toggles it. Selection mode is only left explicitly (back,
  close, or a completed forward): deselecting the last message keeps it active with nothing selected.
- At most **10** messages can be selected. Trying to select an 11th leaves the selection unchanged
  and shows a snackbar with the `screen_room_maximum_messages_selected` string.
- A selected message that can no longer be forwarded, for instance because it was deleted (possibly
  folded into a group of deleted/state events), is removed from the selection. Selection mode stays active.
- Turning the `MessageMultiSelect` flag off while selecting clears the selection.
- The selection must survive the room picker being displayed on top of the timeline.

## Forwarding the selection

- Confirming the selection opens the room picker for all selected messages. Messages are forwarded
  in timeline order, oldest first, whatever order they were tapped in.
- Each destination room receives every message, sent one after the other in that order. A room
  that fails stops receiving the remaining messages; other rooms still receive all of them. If any
  room fails, the forward fails and reports exactly the rooms that failed; the picker and the
  selection stay so the user can recover.
- When forwarding succeeds:
  - to a single room: open that room (as before);
  - to several rooms: stay on the timeline and show a short confirmation using the
    `screen_room_messages_forwarded` plural string with the number of forwarded messages.
  - In both cases selection mode ends.
- Cancelling the room picker returns to the timeline with the selection unchanged.

## Room picker when forwarding

- At most **5** destination rooms can be selected when forwarding (previously 10).
- The room the content comes from, spaces, and rooms the user has not joined are never offered.
- Without a search query, up to 5 of the most recently visited eligible rooms are shown as
  suggestions, most recent first, and are not repeated in the regular room list.
- While a search query is typed, suggestions are hidden and matching rooms (including suggested
  ones) appear in the results; a non-blank query without matches shows "no results".
- These rules apply to both the single-message (flag disabled) and multi-message forward.

## Out of scope

Sharing content from other apps, account switching in the room picker, UI animations and
accessibility details, and the native rendering of the selection indicator.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_feature_gate_and_selection_mode` — Feature flag gating & selection mode lifecycle**: Enter selection mode on forward action, preserve mode on empty deselect, cleanly exit without forwarding, and honor live feature flag fallback.
2. **`cp2_selection_limits_and_recovery` — 10-message limit & redaction recovery**: Enforce 10-message selection limit across repeat attempts, reopen slots on deselection, and prune redacted messages dynamically.
3. **`cp3_destination_room_picker` — Destination room picker & 5-room limit**: Filter source/spaces and suggest recent rooms, search while keeping prior picks, and enforce 5-room selection limit.
4. **`cp4_forward_execution_and_failures` — Ordered forwarding, cancellation & failure recovery**: Sort forwarded messages oldest-first, handle single/multi-room delivery and navigation, cancel without losing selection, and recover after room failures/deletions.
