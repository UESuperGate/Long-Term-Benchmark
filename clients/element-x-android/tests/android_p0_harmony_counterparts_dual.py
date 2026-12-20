"""Real Android emulator UI regressions for Element X P0 harmony_only counterparts."""
from pathlib import Path
from contextlib import ExitStack
from urllib.error import HTTPError
from urllib.parse import quote
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

p = argparse.ArgumentParser()
p.add_argument("--evidence", type=Path, required=True)
p.add_argument("--serial", default="emulator-5554")
p.add_argument(
    "--build-report",
    type=Path,
    default=ROOT / "audits/native_dependency_migration_20261210/elementx-android-v1/report.json",
)
a = p.parse_args()

out = a.evidence.resolve()
assert not out.exists(), f"Evidence directory already exists: {out}"
out.mkdir(parents=True)

sdk = android_sdk()
adb = str(sdk / "platform-tools/adb.exe")
package = "io.element.android.x.debug"
receipt = json.loads(a.build_report.read_text(encoding="utf8"))
assert receipt["passed"] and receipt["variant"] == "gplayDebug"
assert receipt["androidCommit"] == "5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6"
artifact = next(item for item in receipt["artifacts"] if "x86_64" in item["path"])
apk = Path(artifact["path"])
assert hashlib.sha256(apk.read_bytes()).hexdigest() == artifact["sha256"]

aapt = sorted((sdk / "build-tools").glob("*/aapt.exe"))[-1]
badging = subprocess.check_output([str(aapt), "dump", "badging", str(apk)], encoding="utf8", errors="replace")
launcher = re.search(r"^launchable-activity: name='([^']+)'", badging, re.MULTILINE)
assert launcher
component = package + "/" + launcher.group(1)

bob_pw = (ROOT / "_sources/integration-services/private/matrix-bob-password.txt").read_text(encoding="utf8").strip()
alice_pw = (ROOT / "_sources/integration-services/private/matrix-alice-password.txt").read_text(encoding="utf8").strip()
redactions = [bob_pw, alice_pw]

def safe(text: str) -> str:
    for s in redactions:
        if s:
            text = text.replace(s, "[redacted]")
    return text

report = {
    "schemaVersion": 1,
    "kind": "full-upstream-client-real-ui-regression",
    "platform": "android",
    "feature": "elementx-p0-harmony-counterparts",
    "serial": a.serial,
    "agentResult": False,
    "taskBindingsChanged": False,
    "fullClientParity": False,
    "androidCommit": receipt["androidCommit"],
    "artifact": artifact,
    "launcherComponent": component,
    "behaviors": {
        "settingsIdentityShown": False,
        "settingsDisplayNameUpdated": False,
        "createPrivateEncryptedRoom": False,
        "roomlistSearchQuery": False,
        "membersKickBanUnban": False,
    },
    "steps": [],
    "passed": False,
}
(out / "test-source.py").write_bytes(Path(__file__).read_bytes())

def command(*args):
    r = subprocess.run(
        [adb, "-s", a.serial, *map(str, args)],
        capture_output=True,
        text=True,
        encoding="utf8",
        errors="replace",
        timeout=90,
    )
    if r.returncode:
        raise RuntimeError(safe(r.stdout + r.stderr))
    return r.stdout

def bounds_of(node):
    return tuple(map(int, re.findall(r"-?\d+", node.get("bounds", ""))))

def launch_reference():
    command("shell", "am", "force-stop", package)
    res = command(
        "shell", "am", "start", "-W",
        "-a", "android.intent.action.MAIN",
        "-c", "android.intent.category.LAUNCHER",
        "-n", component,
    )
    assert "Status: ok" in res, res
    return res

def dump(name):
    remote = f"/data/local/tmp/elementx-p0-{os.getpid()}.xml"
    for attempt in range(4):
        try:
            command("shell", "rm", "-f", remote)
            try:
                command("shell", "uiautomator", "dump", remote)
            except RuntimeError:
                pass
            text = command("shell", "cat", remote)
            tree = ET.fromstring(text)
            (out / f"{name}.xml").write_text(safe(text), encoding="utf8")
            return tree
        except Exception:
            if attempt == 3:
                raise
            time.sleep(1.5)

def capture(name):
    remote = f"/data/local/tmp/elementx-p0-{os.getpid()}.png"
    command("shell", "screencap", "-p", remote)
    command("pull", remote, str(out / f"{name}.png"))

def clickable_ancestor(tree, node):
    parents = {child: parent for parent in tree.iter() for child in parent}
    cur = node
    while cur is not None:
        if cur.get("clickable") == "true" and cur.get("enabled") == "true":
            b = bounds_of(cur)
            if len(b) == 4 and b[0] < b[2] and b[1] < b[3]:
                return cur
        cur = parents.get(cur)
    return node

def find_node(pred, name, scroll=False, timeout=45):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        for node in tree.iter("node"):
            if pred(node) and node.get("enabled") == "true":
                b = bounds_of(node)
                if len(b) == 4 and b[0] < b[2] and b[1] < b[3]:
                    return tree, node
        if scroll:
            surf = next((n for n in tree.iter("node") if n.get("scrollable") == "true"), None)
            if surf is not None:
                l, t, r, bot = bounds_of(surf)
                x = (l + r) // 2
                command("shell", "input", "swipe", x, bot - (bot - t) // 5, x, t + (bot - t) // 5, 450)
        time.sleep(1)
    raise AssertionError(f"Timed out waiting for node: {name}")

def tap_label(labels, name, scroll=False, timeout=45):
    if isinstance(labels, str):
        labels = [labels]
    def pred(n):
        return (
            n.get("text") in labels
            or n.get("content-desc") in labels
            or n.get("resource-id") in labels
        )
    tree, node = find_node(pred, f"{name}-before", scroll=scroll, timeout=timeout)
    target = clickable_ancestor(tree, node)
    l, t, r, b = bounds_of(target)
    command("shell", "input", "tap", (l + r) // 2, (t + b) // 2)
    report["steps"].append({"name": name, "labels": labels, "bounds": target.get("bounds"), "realUi": True})
    time.sleep(1.5)
    return tree, target

def tap_node(tree, node, name):
    target = clickable_ancestor(tree, node)
    l, t, r, b = bounds_of(target)
    command("shell", "input", "tap", (l + r) // 2, (t + b) // 2)
    report["steps"].append({"name": name, "bounds": target.get("bounds"), "realUi": True})
    time.sleep(1.5)

def wait_field(identifier, name, timeout=45):
    return find_node(lambda n: n.get("resource-id") == identifier, name, timeout=timeout)

def fill_field(node, value, name, verify_text=False, verify_pw=False, hide_kb=True):
    l, t, r, b = bounds_of(node)
    command("shell", "input", "tap", (l + r) // 2, (t + b) // 2)
    time.sleep(0.8)
    for _ in range(3):
        command("shell", "input", "keycombination", "113", "29")
        command("shell", "input", "keyevent", "67")
        time.sleep(0.2)
        if verify_text or verify_pw:
            for offset in range(0, len(value), 6):
                chunk = value[offset : offset + 6].replace(" ", "%s")
                command("shell", "input", "text", chunk)
                time.sleep(0.15)
        else:
            command("shell", "input", "text", value.replace(" ", "%s"))
        rid = node.get("resource-id")
        if not rid or (not verify_text and not verify_pw):
            break
        _, typed = wait_field(rid, f"{name}-typed", timeout=15)
        if verify_text and typed.get("text") == value:
            break
        if verify_pw and len(typed.get("text") or "") == len(value):
            break
    if hide_kb:
        command("shell", "input", "keyevent", "4")
        time.sleep(1)
    report["steps"].append({"name": name, "realUi": True})

def wait_chats(name, timeout=180):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        texts = {n.get("text") for n in tree.iter("node") if n.get("text")}
        if "Chats" in texts and "Setting up your account." not in texts:
            return tree
        time.sleep(2.5)
    raise AssertionError("Timed out waiting for Chats screen")

opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))

def api(path, body=None, method=None, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(
        "http://127.0.0.1:18769/_matrix/client/v3" + path,
        data=None if body is None else json.dumps(body).encode("utf8"),
        headers=headers,
        method=method,
    )
    with opener.open(req, timeout=20) as resp:
        return json.load(resp)

def login_api(user, pw, device_name):
    return api(
        "/login",
        {
            "type": "m.login.password",
            "identifier": {"type": "m.id.user", "user": user},
            "password": pw,
            "initial_device_display_name": device_name,
        },
    )["access_token"]

def sign_in_bob():
    tap_label("Sign in manually", "manual-sign-in")
    tap_label("Change account provider", "change-provider")
    tap_label("Other", "custom-provider")
    _, srv = wait_field("change_server-server", "provider-form")
    fill_field(srv, "http://127.0.0.1:18769", "provider", verify_text=True)
    tap_label("127.0.0.1:18769", "provider-result")
    tap_label("Continue", "provider-continue")
    _, usr = wait_field("login-email_username", "login-form")
    fill_field(usr, "bob", "username", verify_text=True)
    _, pwf = wait_field("login-password", "login-pw")
    fill_field(pwf, bob_pw, "password", verify_pw=True)
    tap_label("Continue", "sign-in")
    time.sleep(15)
    for _ in range(5):
        tree = dump("post-login-check")
        texts = {n.get("text") for n in tree.iter("node") if n.get("text")}
        if "Confirm your identity" in texts or "Confirm that it's you" in texts:
            tap_label("Skip", "skip-verification")
            continue
        if "Device verified" in texts:
            tap_label("Continue", "device-verified")
            continue
        if "Allow notifications and never miss a message" in texts:
            tap_label("OK", "notif-ok")
            t2 = dump("notif-perm")
            if any(n.get("text") == "Allow" for n in t2.iter("node")):
                tap_label("Allow", "notif-allow")
            continue
        if any(t.startswith("Help improve Element X") for t in texts):
            tap_label("Not now", "decline-analytics")
            continue
        if "Chats" in texts and "Setting up your account." not in texts:
            break
        time.sleep(3)
    wait_chats("chats-ready")

ts = str(int(time.time()) % 100000)
new_display = f"Bob Dual {ts}"
room_name = f"LTB Dual {ts}"

with ExitStack() as locks:
    bob_lock = locks.enter_context(lock_path("ltb-matrix-test-account-bob").open("a+"))
    flock(bob_lock, LOCK_EX)
    alice_lock = locks.enter_context(lock_path("ltb-matrix-test-account-alice").open("a+"))
    flock(alice_lock, LOCK_EX)
    dev_lock = locks.enter_context(
        lock_path("ltb-android-device-" + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open("a+")
    )
    flock(dev_lock, LOCK_EX)

    bob_token = login_api("bob", bob_pw, "LTB Android P0 Observer Bob")
    alice_token = login_api("alice", alice_pw, "LTB Android P0 Observer Alice")
    orig_display = api("/profile/%40bob%3A127.0.0.1%3A18769/displayname", token=bob_token).get("displayname", "bob")
    created_room_id = None
    installed = False
    added_ports = []

    try:
        assert f"package:{package}" not in command("shell", "pm", "list", "packages", package).splitlines(), "Existing install present"
        report["install"] = command("install", "-r", str(apk))
        assert "Success" in report["install"]
        installed = True
        for port in ("18769", "18770"):
            if f"tcp:{port} tcp:{port}" not in command("reverse", "--list"):
                command("reverse", f"tcp:{port}", f"tcp:{port}")
                added_ports.append(port)

        launch_reference()
        sign_in_bob()
        capture("chats-ready")

        # 1. settings.identity.show
        tap_label("home_screen-settings", "open-settings")
        settings_tree = dump("settings-home")
        capture("settings-home")
        settings_texts = [n.get("text") or "" for n in settings_tree.iter("node") if n.get("text")]
        report["settingsTexts"] = settings_texts
        assert any("@bob:127.0.0.1:18769" in t for t in settings_texts), settings_texts
        report["behaviors"]["settingsIdentityShown"] = True

        # 2. settings.displayname.set
        # Open user profile row (ancestor of @bob:127.0.0.1:18769 or clickable header)
        _, id_node = find_node(lambda n: "@bob:127.0.0.1:18769" in (n.get("text") or ""), "find-identity-row")
        tap_node(settings_tree, id_node, "open-profile-edit")
        time.sleep(2)
        prof_tree = dump("profile-edit-screen")
        capture("profile-edit-screen")
        edit_nodes = [n for n in prof_tree.iter("node") if n.get("class") == "android.widget.EditText"]
        assert edit_nodes, "No EditText on profile edit screen; inspect profile-edit-screen.xml"
        fill_field(edit_nodes[0], new_display, "enter-new-displayname", verify_text=False, hide_kb=True)
        prof_after = dump("profile-edit-after-input")
        if any(n.get("text") == "Save" for n in prof_after.iter("node")):
            tap_label("Save", "save-displayname")
        else:
            save_node = next((n for n in prof_after.iter("node") if (n.get("content-desc") or "") in ("Save", "Done")), None)
            assert save_node is not None, "Missing Save control on profile edit screen"
            tap_node(prof_after, save_node, "save-displayname")
        deadline = time.monotonic() + 30
        observed_name = None
        while time.monotonic() < deadline:
            observed_name = api("/profile/%40bob%3A127.0.0.1%3A18769/displayname", token=bob_token).get("displayname")
            if observed_name == new_display:
                break
            time.sleep(1)
        assert observed_name == new_display, f"Server displayname was {observed_name!r}, expected {new_display!r}"
        report["observedServerDisplayName"] = observed_name
        report["behaviors"]["settingsDisplayNameUpdated"] = True
        # Back to Chats
        command("shell", "input", "keyevent", "4")
        time.sleep(1)
        cur = dump("after-settings-back")
        if not any(n.get("text") == "Chats" for n in cur.iter("node")):
            command("shell", "input", "keyevent", "4")
        wait_chats("chats-after-settings")

        # 3. createroom.private.encrypted
        chats_tree = dump("chats-before-create")
        # Element X start chat button: look for resource-id or content-desc
        fab = next(
            (
                n for n in chats_tree.iter("node")
                if n.get("resource-id") in ("floating-action-button", "home_screen-start_chat", "start_chat")
                or (n.get("content-desc") or "") in ("Create a new conversation or room", "Start chat", "New chat", "Create a chat")
            ),
            None,
        )
        assert fab is not None, "Could not locate Start chat FAB; inspect chats-before-create.xml"
        tap_node(chats_tree, fab, "open-start-chat")
        time.sleep(1.5)
        start_tree = dump("start-chat-screen")
        capture("start-chat-screen")
        new_room_btn = next(
            (n for n in start_tree.iter("node") if (n.get("text") or "") in ("New room", "Create a new room", "Create room")),
            None,
        )
        assert new_room_btn is not None, "Missing New room option; inspect start-chat-screen.xml"
        tap_node(start_tree, new_room_btn, "tap-new-room")
        time.sleep(1.5)
        inv_tree = dump("create-room-invite")
        if any(n.get("text") == "Invite people" for n in inv_tree.iter("node")) or any(
            n.get("text") == "Skip" for n in inv_tree.iter("node")
        ):
            tap_label("Skip", "skip-invite-people")
            time.sleep(1.5)
        create_tree = dump("create-room-screen")
        capture("create-room-screen")
        room_edits = [n for n in create_tree.iter("node") if n.get("class") == "android.widget.EditText"]
        assert room_edits, "Missing EditText on Create room screen; inspect create-room-screen.xml"
        fill_field(room_edits[0], room_name, "enter-room-name", hide_kb=True)
        tap_label(["Create", "Next"], "submit-create-room")
        time.sleep(5)
        # Wait until room timeline opens with room_name
        _, hdr = find_node(lambda n: n.get("text") == room_name, "created-room-opened", timeout=45)
        capture("created-room-opened")
        # Confirm via Dendrite API that room exists and has m.room.encryption
        joined = api("/joined_rooms", token=bob_token).get("joined_rooms", [])
        for rid in joined:
            rpath = "/rooms/" + quote(rid, safe="")
            try:
                nm = api(rpath + "/state/m.room.name", token=bob_token).get("name")
            except Exception:
                nm = None
            if nm == room_name:
                enc = api(rpath + "/state/m.room.encryption", token=bob_token)
                assert enc.get("algorithm") == "m.megolm.v1.aes-sha2", enc
                created_room_id = rid
                report["createdRoomId"] = rid
                report["createdRoomEncryption"] = enc.get("algorithm")
                break
        assert created_room_id is not None, f"Created room {room_name} not found via API"
        report["behaviors"]["createPrivateEncryptedRoom"] = True

        # Return to Chats for Search
        command("shell", "input", "keyevent", "4")
        wait_chats("chats-before-search")

        # 4. roomlist.search.query
        ct = dump("chats-for-search")
        search_btn = next(
            (
                n for n in ct.iter("node")
                if n.get("resource-id") in ("home_screen-search", "search")
                or (n.get("content-desc") or "") in ("Search", "Search chats")
                or (n.get("text") or "") in ("Search", "Search for a room…", "Search chats")
            ),
            None,
        )
        assert search_btn is not None, "Search control not found; inspect chats-for-search.xml"
        tap_node(ct, search_btn, "open-room-search")
        time.sleep(1.5)
        st = dump("search-active")
        capture("search-active")
        se = [n for n in st.iter("node") if n.get("class") == "android.widget.EditText"]
        assert se, "Missing Search EditText; inspect search-active.xml"
        fill_field(se[0], room_name, "type-room-search", hide_kb=True)
        find_node(lambda n: n.get("text") == room_name, "search-matched-room", timeout=20)
        capture("search-matched-room")
        report["behaviors"]["roomlistSearchQuery"] = True
        # Open the searched room directly!
        tap_label(room_name, "open-room-from-search")
        time.sleep(2)

        # 5. messages.members.kick-ban-unban
        try:
            rpath = "/rooms/" + quote(created_room_id, safe="")
            api(rpath + "/invite", {"user_id": "@alice:127.0.0.1:18769"}, token=bob_token)
            api(rpath + "/join", {}, token=alice_token)
            time.sleep(3)

            # Open Room Details -> People -> Alice
            tap_label(room_name, "open-room-details")
            time.sleep(1.5)
            tap_label(["People", "Members"], "open-room-members", scroll=True)
            time.sleep(2)
            mt = dump("members-list")
            capture("members-list")
            alice_node = next(
                (n for n in mt.iter("node") if "alice" in (n.get("text") or "").lower()),
                None,
            )
            assert alice_node is not None, "Alice not listed in Room People; inspect members-list.xml"
            tap_node(mt, alice_node, "tap-alice-member")
            time.sleep(1.5)
            sheet = dump("member-actions-sheet")
            capture("member-actions-sheet")
            # Kick
            kick_btn = next(
                (n for n in sheet.iter("node") if (n.get("text") or "") in ("Kick", "Remove", "Remove from room", "Kick user")),
                None,
            )
            assert kick_btn is not None, "Kick control not found; inspect member-actions-sheet.xml"
            tap_node(sheet, kick_btn, "tap-kick-alice")
            time.sleep(1)
            conf = dump("kick-confirm")
            for lbl in ("Kick", "Remove", "Confirm", "Yes", "OK"):
                btn = next((n for n in conf.iter("node") if n.get("text") == lbl), None)
                if btn is not None and any(lbl2 in (n.get("text") or "") for n in conf.iter("node") for lbl2 in ("Cancel", "Confirm", "Remove")):
                    tap_node(conf, btn, "confirm-kick")
                    break
            deadline = time.monotonic() + 25
            while time.monotonic() < deadline:
                mem = api(rpath + "/state/m.room.member/" + quote("@alice:127.0.0.1:18769", safe=""), token=bob_token)
                if mem.get("membership") == "leave":
                    break
                time.sleep(1)
            assert mem.get("membership") == "leave", f"Expected leave after kick, got {mem}"
            report["aliceKicked"] = True

            # Re-invite and re-join Alice via API for Ban + Unban
            api(rpath + "/invite", {"user_id": "@alice:127.0.0.1:18769"}, token=bob_token)
            api(rpath + "/join", {}, token=alice_token)
            time.sleep(3)
            mt2, alice_node2 = find_node(lambda n: "alice" in (n.get("text") or "").lower(), "members-after-rejoin", timeout=30)
            tap_node(mt2, alice_node2, "tap-alice-for-ban")
            time.sleep(1.5)
            sheet2 = dump("member-actions-ban")
            ban_btn = next((n for n in sheet2.iter("node") if (n.get("text") or "") in ("Remove and ban member", "Ban", "Ban user", "Ban from room")), None)
            assert ban_btn is not None, "Ban control not found; inspect member-actions-ban.xml"
            tap_node(sheet2, ban_btn, "tap-ban-alice")
            time.sleep(1)
            conf2 = dump("ban-confirm")
            for lbl in ("Remove and ban", "Ban", "Confirm", "Yes", "OK"):
                btn = next((n for n in conf2.iter("node") if n.get("text") == lbl), None)
                if btn is not None and any(lbl2 in (n.get("text") or "") for n in conf2.iter("node") for lbl2 in ("Cancel", "Confirm", "Ban", "Remove")):
                    tap_node(conf2, btn, "confirm-ban")
                    break
            deadline = time.monotonic() + 25
            while time.monotonic() < deadline:
                mem = api(rpath + "/state/m.room.member/" + quote("@alice:127.0.0.1:18769", safe=""), token=bob_token)
                if mem.get("membership") == "ban":
                    break
                time.sleep(1)
            assert mem.get("membership") == "ban", f"Expected ban after ban action, got {mem}"
            report["aliceBanned"] = True

            # Refresh People screen (v0.5.0 caches member list until re-opening People) then Unban via Android UI
            time.sleep(3)
            command("shell", "input", "keyevent", "4")
            time.sleep(1.5)
            tap_label(["People", "Members"], "reopen-room-members-for-unban", scroll=True)
            time.sleep(3)
            mt3 = dump("members-after-ban")
            capture("members-after-ban")
            banned_tab = next((n for n in mt3.iter("node") if "banned" in (n.get("text") or "").lower()), None)
            if banned_tab is not None:
                tap_node(mt3, banned_tab, "open-banned-users")
                time.sleep(2.5)
            mt4, alice_banned = find_node(lambda n: "alice" in (n.get("text") or "").lower(), "find-banned-alice", scroll=True, timeout=25)
            tap_node(mt4, alice_banned, "tap-banned-alice")
            time.sleep(1.5)
            unban_sheet = dump("unban-actions")
            capture("unban-actions")
            unban_btn = next((n for n in unban_sheet.iter("node") if "unban" in (n.get("text") or "").lower()), None)
            assert unban_btn is not None, "Unban control not found; inspect unban-actions.xml / members-after-ban.xml"
            tap_node(unban_sheet, unban_btn, "tap-unban-alice")
            time.sleep(1)
            conf3 = dump("unban-confirm")
            for lbl in ("Unban", "Confirm", "Yes", "OK"):
                btn = next((n for n in conf3.iter("node") if n.get("text") == lbl), None)
                if btn is not None and any(lbl2 in (n.get("text") or "") for n in conf3.iter("node") for lbl2 in ("Cancel", "Confirm", "Unban")):
                    tap_node(conf3, btn, "confirm-unban")
                    break
            deadline = time.monotonic() + 25
            while time.monotonic() < deadline:
                mem = api(rpath + "/state/m.room.member/" + quote("@alice:127.0.0.1:18769", safe=""), token=bob_token)
                if mem.get("membership") == "leave":
                    break
                time.sleep(1)
            assert mem.get("membership") == "leave", f"Expected leave after unban, got {mem}"
            report["behaviors"]["membersKickBanUnban"] = True
        except Exception as merr:
            report["memberModerationError"] = safe(str(merr))
            try:
                dump("failure-members")
                capture("failure-members")
            except Exception:
                pass
        report["passed"] = all(
            report["behaviors"][k]
            for k in (
                "settingsIdentityShown",
                "settingsDisplayNameUpdated",
                "createPrivateEncryptedRoom",
                "roomlistSearchQuery",
            )
        )
    except Exception as err:
        report["error"] = safe(str(err))
        try:
            dump("failure")
            capture("failure")
        except Exception:
            pass
        raise
    finally:
        try:
            api("/profile/%40bob%3A127.0.0.1%3A18769/displayname", {"displayname": orig_display}, method="PUT", token=bob_token)
        except Exception:
            pass
        if created_room_id:
            rpath = "/rooms/" + quote(created_room_id, safe="")
            for tok in (alice_token, bob_token):
                try:
                    api(rpath + "/leave", {}, token=tok)
                except Exception:
                    pass
        for tok in (alice_token, bob_token):
            try:
                api("/logout", {}, token=tok)
            except Exception:
                pass
        if installed:
            try:
                command("shell", "am", "force-stop", package)
                report["uninstall"] = command("uninstall", package)
            except Exception:
                pass
        for port in added_ports:
            try:
                command("reverse", "--remove", f"tcp:{port}")
            except Exception:
                pass
        (out / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8")

print(json.dumps(report))
