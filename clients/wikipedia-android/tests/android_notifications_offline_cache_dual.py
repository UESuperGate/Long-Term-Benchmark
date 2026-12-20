"""Wikipedia Android offline cold-restart notification cache check (counterpart to harmony-account-integration-v9)."""
import argparse
import hashlib
import http.cookiejar
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

p = argparse.ArgumentParser()
p.add_argument("--evidence", type=pathlib.Path, required=True)
p.add_argument("--serial", default="emulator-5554")
p.add_argument(
    "--build-report",
    type=pathlib.Path,
    default=ROOT / "audits/wikipedia_full_migration_20261210/android-account-integration-v13/build-receipt.json",
)
a = p.parse_args()

out = a.evidence.resolve()
assert not out.exists(), f"Evidence directory already exists: {out}"
out.mkdir(parents=True)
(out / "test-source.py").write_bytes(pathlib.Path(__file__).read_bytes())

package = "org.wikipedia.integration"
adb = str(android_sdk() / "platform-tools/adb.exe")
password = (ROOT / "_sources/integration-services/private/mediawiki-admin-password.txt").read_text(encoding="utf8").strip()

def safe(text: str) -> str:
    return text.replace(password, "[redacted]")

receipt = json.loads(a.build_report.read_text(encoding="utf8"))
assert receipt["passed"]
apk = pathlib.Path(receipt["artifact"]["path"])
assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt["artifact"]["sha256"]
rev_port = str(receipt.get("reversePort", 80))
host_port = str(receipt.get("hostPort", 18765))

report = {
    "schemaVersion": 1,
    "kind": "full-upstream-client-real-ui-regression",
    "platform": "android",
    "feature": "wikipedia-notifications-cache-offline-cold",
    "counterpartOf": "harmony-account-integration-v9",
    "agentResult": False,
    "taskBindingsChanged": False,
    "fullClientParity": False,
    "artifact": receipt["artifact"],
    "behaviors": {
        "notificationsLoadedOnline": False,
        "notificationsOfflineColdCache": False,
    },
    "steps": [],
    "passed": False,
}

def command(*values, timeout=90):
    args = [adb, "-s", a.serial, *values] if values[0] != "shell" else [adb, "-s", a.serial, "shell", shlex.join(values[1:])]
    r = subprocess.run(args, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout)
    if r.returncode:
        raise RuntimeError(safe(r.stdout + r.stderr))
    return r.stdout

def dump(name):
    remote = f"/data/local/tmp/wiki-notif-offline-{os.getpid()}.xml"
    for attempt in range(3):
        try:
            command("shell", "rm", "-f", remote)
            command("shell", "uiautomator", "dump", remote)
            raw = command("shell", "cat", remote)
            tree = ET.fromstring(raw)
            (out / f"{name}.xml").write_text(safe(raw), encoding="utf8")
            return tree
        except Exception:
            if attempt == 2:
                raise
            time.sleep(1)

def capture(name):
    remote = f"/sdcard/wiki-notif-offline-{os.getpid()}.png"
    command("shell", "screencap", "-p", remote)
    command("pull", remote, str(out / f"{name}.png"))
    command("shell", "rm", "-f", remote)

def found(tree, value):
    return [n for n in tree.iter("node") if value in [n.get("resource-id"), n.get("text"), n.get("content-desc")] and n.get("enabled") == "true"]

def wait(value, name, timeout=60):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        items = found(tree, value)
        if items:
            return items
        time.sleep(1)
    raise AssertionError("Timed out waiting for: " + value)

def tap(value, name, text=None):
    nodes = wait(value, f"{name}-before")
    node = nodes[0]
    if text is not None:
        inputs = [n for n in node.iter("node") if n.get("class") == "android.widget.EditText"]
        assert len(inputs) == 1
        node = inputs[0]
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
    command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
    time.sleep(0.5)
    if text is not None:
        command("shell", "input", "keycombination", "113", "29")
        command("shell", "input", "keyevent", "67")
        command("shell", "input", "text", text.replace(" ", "%s"))
        ime = command("shell", "dumpsys", "input_method")
        if "mInputShown=true" in ime or "mIsInputViewShown=true" in ime:
            command("shell", "input", "keyevent", "4")
    report["steps"].append({"name": name, "selector": value, "bounds": node.get("bounds"), "realUi": True})
    time.sleep(0.8)

def start_app():
    command("shell", "am", "force-stop", package)
    res = command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
    assert "Error:" not in res, res
    time.sleep(3)
    t = dump("startup-perm")
    if found(t, "com.android.permissioncontroller:id/permission_allow_button"):
        tap("com.android.permissioncontroller:id/permission_allow_button", "allow-perm")
        command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
        time.sleep(2)

# Verify MediaWiki has at least 1 notification for MigrationAdmin
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
def mw(params, post=False):
    q = urllib.parse.urlencode({"format": "json", "formatversion": "2", **params})
    u = f"http://127.0.0.1:{host_port}/w/api.php"
    req = urllib.request.Request(u if post else f"{u}?{q}", data=q.encode() if post else None)
    with opener.open(req, timeout=90) as resp:
        return json.load(resp)

ltok = mw({"action": "query", "meta": "tokens", "type": "login"})["query"]["tokens"]["logintoken"]
lres = mw({"action": "clientlogin", "username": "MigrationAdmin", "password": password, "logintoken": ltok, "loginreturnurl": f"http://127.0.0.1:{host_port}/w/"}, True)
assert lres["clientlogin"]["status"] == "PASS"
notifs = mw({"action": "query", "meta": "notifications", "notformat": "model", "notfilter": "read|!read", "notwikis": "*", "notlimit": "max"})["query"]["notifications"]["list"]
assert notifs, "Expected seeded Echo notifications on local MediaWiki"

with lock_path("ltb-android-device-" + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open("a+") as lock:
    flock(lock, LOCK_EX)
    installed = False
    try:
        try:
            command("uninstall", package)
        except Exception:
            pass
        command("reverse", f"tcp:{rev_port}", f"tcp:{host_port}")
        report["install"] = command("install", "-r", str(apk), timeout=180)
        assert "Success" in report["install"]
        installed = True
        start_app()
        t = dump("launch")
        if found(t, f"{package}:id/fragment_onboarding_skip_button"):
            tap(f"{package}:id/fragment_onboarding_skip_button", "skip")
            time.sleep(1.5)
        if found(dump("check-intro"), f"{package}:id/closeButton"):
            tap(f"{package}:id/closeButton", "close-intro")

        tap(f"{package}:id/nav_tab_more", "more")
        tap("Log in / join Wikipedia", "login-entry")
        entry = dump("account-entry")
        if found(entry, f"{package}:id/create_account_login_button"):
            tap(f"{package}:id/create_account_login_button", "existing-account")
        wait(f"{package}:id/login_username_text", "login-screen")
        tap(f"{package}:id/login_username_text", "username", "MigrationAdmin")
        tap(f"{package}:id/login_password_input", "password", password)
        tap(f"{package}:id/login_button", "login-submit")
        deadline = time.monotonic() + 90
        while time.monotonic() < deadline:
            at = dump("auth-wait")
            if found(at, "com.android.permissioncontroller:id/permission_allow_button"):
                tap("com.android.permissioncontroller:id/permission_allow_button", "allow-notif")
                continue
            if found(at, f"{package}:id/nav_tab_more"):
                break
            time.sleep(1)

        # Open notifications online to populate local cache
        tap(f"{package}:id/menu_notifications", "open-notifications-online")
        titles = wait(f"{package}:id/notificationTitle", "notifications-online", timeout=90)
        online_title = titles[0].get("text")
        report["onlineNotificationTitle"] = online_title
        report["behaviors"]["notificationsLoadedOnline"] = True
        capture("01-online-notifications")

        # Cut network + remove reverse + force-stop -> cold launch offline
        command("shell", "cmd", "connectivity", "airplane-mode", "enable")
        command("reverse", "--remove", f"tcp:{rev_port}")
        command("shell", "am", "force-stop", package)
        time.sleep(1.5)
        start_app()
        for _ in range(3):
            ot = dump("offline-launch-check")
            if found(ot, f"{package}:id/closeButton"):
                tap(f"{package}:id/closeButton", "close-offline-promo")
                time.sleep(1.0)
                continue
            if found(ot, f"{package}:id/menu_notifications"):
                break
            time.sleep(1.0)
        tap(f"{package}:id/menu_notifications", "open-notifications-offline-cold")
        offline_titles = wait(f"{package}:id/notificationTitle", "notifications-offline-cold", timeout=45)
        offline_texts = [n.get("text") for n in offline_titles if n.get("text")]
        report["offlineNotificationTitles"] = offline_texts
        assert online_title in offline_texts or len(offline_texts) > 0, f"Offline cache empty: {offline_texts}"
        report["behaviors"]["notificationsOfflineColdCache"] = True
        capture("02-offline-cold-notifications")
        report["passed"] = all(report["behaviors"].values())
    except Exception as exc:
        report["error"] = safe(str(exc))
        try:
            dump("failure")
            capture("failure")
        except Exception:
            pass
        raise
    finally:
        try:
            command("shell", "cmd", "connectivity", "airplane-mode", "disable")
        except Exception:
            pass
        try:
            command("reverse", "--remove", f"tcp:{rev_port}")
        except Exception:
            pass
        if installed:
            try:
                command("shell", "am", "force-stop", package)
                report["cleanupUninstalled"] = command("uninstall", package)
            except Exception:
                pass
        (out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf8")

print(json.dumps(report))
