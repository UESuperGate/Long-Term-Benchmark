#!/usr/bin/env python3
"""Author the canonical transition draft for Element X 01_timeline_multi_forward (v26.09.4 -> v26.10.1).

Expected values are derived by hand from the upstream v26.10.1 sources cited in `evidence`
(SelectionState.kt, TimelinePresenter.kt, MessagesPresenter.kt, RoomSelectPresenter.kt,
RoomSelectSearchDataSource.kt, RoomContentForwarder.kt, MessagesFlowNode.kt, ForwardMessagesNode.kt).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "01_timeline_multi_forward"
SRC = "!source:example.org"
R = {n: f"!{n}:example.org" for n in ("alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "space", "invite")}


def rooms(**send):
    rows = [{"roomId": SRC, "name": "Design", "membership": "JOINED", "isSpace": False}]
    for name in ("alpha", "bravo", "charlie", "delta", "echo", "foxtrot"):
        rows.append({"roomId": R[name], "name": name.capitalize(), "membership": "JOINED", "isSpace": False,
                     "send": send.get(name, "ok")})
    rows.append({"roomId": R["space"], "name": "Team space", "membership": "JOINED", "isSpace": True})
    rows.append({"roomId": R["invite"], "name": "Invite", "membership": "INVITED", "isSpace": False})
    return rows


# Most recent item first, as the timeline renders it.
TIMELINE = [
    {"kind": "text", "eventId": "$e5", "body": "five"},
    {"kind": "virtual", "id": "day-separator"},
    {"kind": "image", "eventId": "$e4", "filename": "plan.png"},
    {"kind": "text", "eventId": "$e3", "body": "three"},
    {"kind": "text", "eventId": "$e2", "body": "two"},
    {"kind": "text", "eventId": "$e1", "body": "one"},
]
LONG_TIMELINE = [{"kind": "text", "eventId": f"$m{i}", "body": f"message {i}"} for i in range(12, 0, -1)]


def given(multi=True, timeline=TIMELINE, recent=(), **send):
    return {
        "currentRoomId": SRC,
        "featureFlags": {"MessageMultiSelect": multi},
        "timeline": timeline,
        "rooms": rooms(**send),
        "recentlyVisitedRoomIds": list(recent),
    }


def ev(name, **fields):
    return {"name": name, **fields}


def selection(*ids):
    return {"mode": "active", "action": "Forward", "selectedEventIds": list(ids)}


DISABLED = {"mode": "disabled"}
FWD_TEXT = "screen_room_messages_forwarded"
MAX_TEXT = "screen_room_maximum_messages_selected"


def send(room, body, result="ok"):
    return {"name": "send", "roomId": R[room], "body": body, "result": result}


EVIDENCE = {
    "androidProductionFinal": [
        "features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/SelectionState.kt",
        "features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelinePresenter.kt",
        "features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineState.kt",
        "features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesPresenter.kt",
        "features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt",
        "features/forward/impl/src/main/kotlin/io/element/android/features/forward/impl/ForwardMessagesNode.kt",
        "features/forward/impl/src/main/kotlin/io/element/android/features/forward/impl/ForwardMessagesPresenter.kt",
        "libraries/roomselect/impl/src/main/kotlin/io/element/android/libraries/roomselect/impl/RoomSelectPresenter.kt",
        "libraries/roomselect/impl/src/main/kotlin/io/element/android/libraries/roomselect/impl/RoomSelectSearchDataSource.kt",
        "libraries/matrix/impl/src/main/kotlin/io/element/android/libraries/matrix/impl/room/RoomContentForwarder.kt",
    ],
    "upstreamCommits": ["367cea0213", "7fe10b32b0", "05a587f3a4", "c08074f632", "7e70ab9793", "1d5ca7a55c", "a21ee3b9c4"],
}


def case(n, key, area, g, event, state, effects=(), absent=(), invariants=(), order_key=None):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    if order_key:
        expected["effectsOrderKey"] = order_key
    return {
        "traceSchemaVersion": 2,
        "caseId": f"mf_{n:03d}_{key}",
        "key": key,
        "functionalArea": area,
        "given": g,
        "event": event,
        "expected": expected,
        "invariants": list(invariants) or [f"{key} is observed through the production room screen owner after the real event"],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


CASES = [
    case(1, "message_forward_action_enters_selection", "selection_entry", given(),
         ev("messageActionForward", eventId="$e3"),
         {"screen": "messages", "forward": None, "timeline": {"selection": selection("$e3"), "selectedCount": 1}},
         absent=("send", "navigateToRoom"),
         invariants=["with multi-select enabled the Forward message action selects the message instead of opening the forward screen"]),
    case(2, "deselecting_last_message_keeps_selection_mode", "selection_toggle", given(),
         {"name": "selectionSequence", "steps": [ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e4"),
                                                  ev("toggleSelection", eventId="$e3"), ev("toggleSelection", eventId="$e4")]},
         {"screen": "messages", "timeline": {"selection": selection(), "selectedCount": 0}},
         invariants=["selection mode is only left explicitly, even with nothing selected"]),
    case(3, "eleventh_selection_rejected_with_snackbar", "selection_limit", given(timeline=LONG_TIMELINE),
         {"name": "selectionSequence", "steps": [ev("messageActionForward", eventId="$m1")]
          + [ev("toggleSelection", eventId=f"$m{i}") for i in range(2, 12)]},
         {"screen": "messages", "timeline": {"selection": selection(*[f"$m{i}" for i in range(1, 11)]), "selectedCount": 10}},
         effects=[{"name": "snackbar", "message": MAX_TEXT}],
         invariants=["at most ten messages can be selected; the rejected toggle leaves the selection unchanged and explains why"]),
    case(4, "redacted_selected_message_dropped_from_selection", "selection_recovery", given(),
         {"name": "selectionSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e2"),
             ev("timelineUpdated", timeline=[TIMELINE[0], TIMELINE[1], TIMELINE[2], TIMELINE[3],
                                             {"kind": "group", "id": "group-1", "events": [
                                                 {"kind": "redacted", "eventId": "$e2"},
                                                 {"kind": "state", "eventId": "$s1", "text": "Bob changed the topic"}]},
                                             TIMELINE[5]])]},
         {"screen": "messages", "timeline": {"selection": selection("$e3"), "selectedCount": 1}},
         invariants=["a selected message that is deleted, even when folded into a group, leaves the selection without exiting it"]),
    case(5, "disabling_multi_select_clears_selection_and_restores_direct_forward", "feature_flag", given(),
         {"name": "flagSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e4"),
             ev("featureFlagChanged", flag="MessageMultiSelect", enabled=False),
             ev("messageActionForward", eventId="$e2")]},
         {"screen": "forward", "timeline": {"selection": DISABLED, "selectedCount": 0}, "forward": {"eventIds": ["$e2"]}},
         invariants=["turning the flag off clears an active selection", "with the flag off the Forward action opens the forward screen for one message"]),
    case(6, "confirm_forward_orders_selection_oldest_first", "forward_order", given(),
         {"name": "selectionSequence", "steps": [
             ev("messageActionForward", eventId="$e4"), ev("toggleSelection", eventId="$e1"),
             ev("toggleSelection", eventId="$e3"), ev("confirmSelectionAction")]},
         {"screen": "forward", "forward": {"eventIds": ["$e1", "$e3", "$e4"]}, "timeline": {"selection": selection("$e4", "$e1", "$e3"), "selectedCount": 3}},
         invariants=["forwarded messages follow timeline order from oldest to newest, not tap order", "the selection survives while the forward screen is on top"]),
    case(7, "forward_room_list_excludes_source_and_spaces_and_suggests_recent", "room_select",
         given(multi=False, recent=[SRC, R["space"], R["bravo"], R["invite"], R["alpha"], R["foxtrot"], R["charlie"], R["delta"], R["echo"]]),
         ev("messageActionForward", eventId="$e3"),
         {"screen": "forward", "forward": {"eventIds": ["$e3"], "roomSelect": {
             "maxNumberOfRooms": 5, "canSelectMoreRooms": True, "selectedRoomIds": [], "query": "",
             "suggestionRoomIds": [R["bravo"], R["alpha"], R["foxtrot"], R["charlie"], R["delta"]],
             "result": {"type": "Results", "roomIds": [R["echo"]]}}, "action": {"status": "uninitialized"}}},
         invariants=["the source room, spaces and non-joined rooms are never destinations", "up to five recently visited rooms are suggested and not repeated in the room list"]),
    case(8, "five_room_limit_disables_further_selection", "room_select", given(multi=False),
         {"name": "roomSequence", "steps": [ev("messageActionForward", eventId="$e3")]
          + [ev("roomSelectToggleRoom", roomId=R[n]) for n in ("alpha", "bravo", "charlie", "delta", "echo")]},
         {"screen": "forward", "forward": {"roomSelect": {"maxNumberOfRooms": 5, "canSelectMoreRooms": False,
                                                          "selectedRoomIds": [R[n] for n in ("alpha", "bravo", "charlie", "delta", "echo")]}}},
         invariants=["forwarding is limited to five destination rooms"]),
    case(9, "search_without_match_hides_suggestions_and_reports_no_results", "room_select",
         given(multi=False, recent=[R["charlie"], R["bravo"]]),
         {"name": "roomSequence", "steps": [ev("messageActionForward", eventId="$e3"), ev("roomSelectSearch", query="zzz")]},
         {"screen": "forward", "forward": {"roomSelect": {"query": "zzz", "suggestionRoomIds": [], "result": {"type": "NoResultsFound"}}}},
         invariants=["suggestions are hidden while a query is typed", "a non-blank query without matches reports no results"]),
    case(10, "multi_room_forward_confirms_and_exits_selection", "forward_success", given(),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e4"), ev("toggleSelection", eventId="$e2"), ev("confirmSelectionAction"),
             ev("roomSelectToggleRoom", roomId=R["alpha"]), ev("roomSelectToggleRoom", roomId=R["bravo"]), ev("roomSelectConfirm")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": DISABLED, "selectedCount": 0}},
         effects=[send("alpha", "two"), send("alpha", "image:plan.png"), send("bravo", "two"), send("bravo", "image:plan.png"),
                  {"name": "asyncIndicator", "text": FWD_TEXT, "quantity": 2}],
         absent=("navigateToRoom",), order_key="roomId",
         invariants=["each room receives every message sequentially in timeline order", "a multi-room forward shows a confirmation instead of navigating", "selection mode ends once forwarding happened"]),
    case(11, "single_room_forward_navigates_and_exits_selection", "forward_success", given(),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("confirmSelectionAction"),
             ev("roomSelectToggleRoom", roomId=R["charlie"]), ev("roomSelectConfirm")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": DISABLED, "selectedCount": 0}},
         effects=[send("charlie", "three"), {"name": "navigateToRoom", "roomId": R["charlie"]}],
         absent=("asyncIndicator",),
         invariants=["forwarding to a single room opens that room", "selection mode ends once forwarding happened"]),
    case(12, "cancelled_forward_keeps_selection", "forward_cancel", given(),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e1"), ev("confirmSelectionAction"),
             ev("roomSelectToggleRoom", roomId=R["alpha"]), ev("roomSelectCancel")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": selection("$e3", "$e1"), "selectedCount": 2}},
         absent=("send", "navigateToRoom", "asyncIndicator"),
         invariants=["cancelling the room selection returns to the timeline with the selection intact"]),
    case(13, "room_failure_reports_failed_rooms_and_keeps_selection", "forward_failure", given(bravo="timeout"),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e2"), ev("toggleSelection", eventId="$e3"), ev("confirmSelectionAction"),
             ev("roomSelectToggleRoom", roomId=R["alpha"]), ev("roomSelectToggleRoom", roomId=R["bravo"]), ev("roomSelectConfirm")]},
         {"screen": "forward", "forward": {"eventIds": ["$e2", "$e3"], "action": {"status": "failure", "failedRoomIds": [R["bravo"]]}},
          "timeline": {"selection": selection("$e2", "$e3"), "selectedCount": 2}},
         effects=[send("alpha", "two"), send("alpha", "three"), send("bravo", "two", "timeout")],
         absent=("navigateToRoom", "asyncIndicator"), order_key="roomId",
         invariants=["a room that fails stops receiving the remaining messages while other rooms still get all of them",
                     "the failure names only the failed rooms and keeps the forward screen and selection for recovery"]),
]

# Revision 2 (difficulty rebalance after DeepSeek 13/13 on both platforms): interactions between stated rules.
CASES += [
    case(14, "message_deleted_while_picking_rooms_aborts_whole_forward", "forward_failure", given(),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e2"), ev("confirmSelectionAction"),
             ev("timelineUpdated", timeline=[TIMELINE[0], TIMELINE[1], TIMELINE[2], TIMELINE[3],
                                             {"kind": "redacted", "eventId": "$e2"}, TIMELINE[5]]),
             ev("roomSelectToggleRoom", roomId=R["alpha"]), ev("roomSelectToggleRoom", roomId=R["bravo"]), ev("roomSelectConfirm")]},
         {"screen": "forward", "forward": {"eventIds": ["$e2", "$e3"], "action": {"status": "failure", "failedRoomIds": [R["alpha"], R["bravo"]]}},
          "timeline": {"selection": selection("$e3"), "selectedCount": 1}},
         absent=("send", "navigateToRoom", "asyncIndicator"),
         invariants=["a message deleted after the picker opened is dropped from the selection but not from the pending forward",
                     "a forward containing a message that is no longer a message fails for every destination before anything is sent"]),
    case(15, "room_picked_before_search_still_receives", "room_select", given(),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("confirmSelectionAction"), ev("roomSelectToggleRoom", roomId=R["alpha"]),
             ev("roomSelectSearch", query="bra"), ev("roomSelectToggleRoom", roomId=R["bravo"]), ev("roomSelectConfirm")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": DISABLED, "selectedCount": 0}},
         effects=[send("alpha", "three"), send("bravo", "three"), {"name": "asyncIndicator", "text": FWD_TEXT, "quantity": 1}],
         absent=("navigateToRoom",), order_key="roomId",
         invariants=["searching does not drop rooms picked before the query", "the confirmation counts forwarded messages, not rooms"]),
    case(16, "flag_disabled_while_picking_still_forwards_pending_messages", "feature_flag", given(),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e1"), ev("confirmSelectionAction"),
             ev("featureFlagChanged", flag="MessageMultiSelect", enabled=False),
             ev("roomSelectToggleRoom", roomId=R["alpha"]), ev("roomSelectConfirm")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": DISABLED, "selectedCount": 0}},
         effects=[send("alpha", "one"), send("alpha", "three"), {"name": "navigateToRoom", "roomId": R["alpha"]}],
         invariants=["turning the flag off clears the selection but not a forward already in progress"]),
    case(17, "freed_slot_accepts_new_selection_after_limit", "selection_limit", given(timeline=LONG_TIMELINE),
         {"name": "selectionSequence", "steps": [ev("messageActionForward", eventId="$m1")]
          + [ev("toggleSelection", eventId=f"$m{i}") for i in range(2, 12)]
          + [ev("toggleSelection", eventId="$m5"), ev("toggleSelection", eventId="$m11"), ev("confirmSelectionAction")]},
         {"screen": "forward", "forward": {"eventIds": [f"$m{i}" for i in (1, 2, 3, 4, 6, 7, 8, 9, 10, 11)]},
          "timeline": {"selection": selection(*[f"$m{i}" for i in (1, 2, 3, 4, 6, 7, 8, 9, 10, 11)]), "selectedCount": 10}},
         effects=[{"name": "snackbar", "message": MAX_TEXT}],
         invariants=["deselecting below the limit allows selecting again", "the forward lists messages oldest first"]),
    case(18, "exit_selection_mode_disables_without_forwarding", "selection_cancel", given(),
         {"name": "selectionSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e4"), ev("exitSelectionMode")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": DISABLED, "selectedCount": 0}},
         absent=("send", "navigateToRoom", "asyncIndicator"),
         invariants=["explicitly exiting selection mode disables selection without opening forward or sending"]),
    case(19, "all_selected_redacted_keeps_empty_active_selection", "selection_recovery", given(),
         {"name": "selectionSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("toggleSelection", eventId="$e2"),
             ev("timelineUpdated", timeline=[TIMELINE[0], TIMELINE[1], TIMELINE[2],
                                             {"kind": "group", "id": "group-1", "events": [
                                                 {"kind": "redacted", "eventId": "$e3"},
                                                 {"kind": "redacted", "eventId": "$e2"}]},
                                             TIMELINE[5]])]},
         {"screen": "messages", "timeline": {"selection": selection(), "selectedCount": 0}},
         invariants=["if every selected message is deleted, selection becomes empty while selection mode stays active"]),
    case(20, "clearing_search_restores_suggestions_and_keeps_picked_rooms", "room_select",
         given(multi=False, recent=[R["charlie"], R["bravo"]]),
         {"name": "roomSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("roomSelectToggleRoom", roomId=R["alpha"]),
             ev("roomSelectSearch", query="bra"), ev("roomSelectSearch", query="")]},
         {"screen": "forward", "forward": {"roomSelect": {
             "query": "", "selectedRoomIds": [R["alpha"]], "suggestionRoomIds": [R["charlie"], R["bravo"]],
             "result": {"type": "Results", "roomIds": [R["alpha"], R["delta"], R["echo"], R["foxtrot"]]}}}},
         invariants=["clearing the search query restores suggestions without duplicating them in the regular room list",
                     "rooms picked before searching remain selected after the query is cleared"]),
    case(21, "deselecting_fifth_room_reopens_selection_for_another_room", "room_select", given(multi=False),
         {"name": "roomSequence", "steps": [ev("messageActionForward", eventId="$e3")]
          + [ev("roomSelectToggleRoom", roomId=R[n]) for n in ("alpha", "bravo", "charlie", "delta", "echo")]
          + [ev("roomSelectToggleRoom", roomId=R["bravo"]), ev("roomSelectToggleRoom", roomId=R["foxtrot"])]},
         {"screen": "forward", "forward": {"roomSelect": {
             "maxNumberOfRooms": 5, "canSelectMoreRooms": False,
             "selectedRoomIds": [R[n] for n in ("alpha", "charlie", "delta", "echo", "foxtrot")]}}},
         invariants=["deselecting one of five picked rooms allows selecting another destination up to the five-room cap"]),
    case(22, "recovery_after_room_failure_forwards_remaining_rooms", "forward_failure", given(bravo="timeout"),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e2"), ev("toggleSelection", eventId="$e3"), ev("confirmSelectionAction"),
             ev("roomSelectToggleRoom", roomId=R["alpha"]), ev("roomSelectToggleRoom", roomId=R["bravo"]),
             ev("roomSelectConfirm"), ev("clearForwardError"), ev("roomSelectToggleRoom", roomId=R["bravo"]),
             ev("roomSelectConfirm")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": DISABLED, "selectedCount": 0}},
         effects=[send("alpha", "two"), send("alpha", "three"), send("bravo", "two", "timeout"),
                  send("alpha", "two"), send("alpha", "three"), {"name": "navigateToRoom", "roomId": R["alpha"]}],
         absent=("asyncIndicator",), order_key="roomId",
         invariants=["after clearing a forward failure and removing the failing room, retrying succeeds and exits selection"]),
    case(23, "single_message_multi_room_forward_confirms_without_navigating", "forward_success", given(multi=False),
         {"name": "forwardSequence", "steps": [
             ev("messageActionForward", eventId="$e3"), ev("roomSelectToggleRoom", roomId=R["alpha"]),
             ev("roomSelectToggleRoom", roomId=R["bravo"]), ev("roomSelectConfirm")]},
         {"screen": "messages", "forward": None, "timeline": {"selection": DISABLED, "selectedCount": 0}},
         effects=[send("alpha", "three"), send("bravo", "three"), {"name": "asyncIndicator", "text": FWD_TEXT, "quantity": 1}],
         absent=("navigateToRoom",), order_key="roomId",
         invariants=["forwarding a single message to multiple rooms stays on the timeline and confirms with quantity 1"]),
    case(24, "second_limit_violation_still_blocks_and_notifies", "selection_limit", given(timeline=LONG_TIMELINE),
         {"name": "selectionSequence", "steps": [ev("messageActionForward", eventId="$m1")]
          + [ev("toggleSelection", eventId=f"$m{i}") for i in range(2, 12)]
          + [ev("toggleSelection", eventId="$m1"), ev("toggleSelection", eventId="$m11"), ev("toggleSelection", eventId="$m12")]},
         {"screen": "messages", "timeline": {"selection": selection(*[f"$m{i}" for i in range(2, 12)]), "selectedCount": 10}},
         effects=[{"name": "snackbar", "message": MAX_TEXT}, {"name": "snackbar", "message": MAX_TEXT}],
         invariants=["after freeing one slot and filling it again, another 11th selection is rejected with the limit snackbar"]),
]


UI_ACTIONS = {
    "messageActionForward": {"type": "click", "targetId": "message_action_forward_{eventId}"},
    "toggleSelection": {"type": "click", "targetId": "timeline_message_{eventId}"},
    "exitSelectionMode": {"type": "click", "targetId": "selection_exit_btn"},
    "confirmSelectionAction": {"type": "click", "targetId": "selection_confirm_btn"},
    "roomSelectToggleRoom": {"type": "click", "targetId": "room_select_row_{roomId}"},
    "roomSelectSearch": {
        "type": "inputText",
        "targetId": "room_select_search_input",
        "field": "query",
        "clearButtonId": "room_select_search_clear_btn",
    },
    "roomSelectConfirm": {"type": "click", "targetId": "room_select_confirm_btn"},
    "roomSelectCancel": {"type": "click", "targetId": "room_select_cancel_btn"},
    "clearForwardError": {"type": "click", "targetId": "forward_error_clear_btn"},
}


def main() -> int:
    draft = {"schemaVersion": 1, "taskId": TASK, "owner": "evaluator",
             "description": "Element X timeline multi-select forwarding, v26.09.4 -> v26.10.1",
             "uiInteractionMode": "real_ui", "uiActions": UI_ACTIONS, "cases": CASES}
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
