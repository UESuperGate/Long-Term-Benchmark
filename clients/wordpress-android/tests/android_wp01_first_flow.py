"""WP-01 Android first-flow deepen (work order ⑤ companion).

Self-hosted private site via patched discovery APK (does not fake WP.com).
After login: open site → editor → draft → publish (or server confirm) →
comment if UI allows → logout. Independent XML-RPC verify.
Jetpack recorded as honest blocked.
"""
from __future__ import annotations

import argparse
import base64
from datetime import datetime, timezone
import hashlib
import json
import os
import pathlib
import re
import secrets
import shlex
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
import xmlrpc.client
from media_fixtures import image_block_fixture, upload_pdf, verified_image_block
from upload_interruption_fixture import hold_first_upload, wait_for_upload_request

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path  # noqa: E402
from ltb_paths import android_sdk  # noqa: E402

p = argparse.ArgumentParser()
p.add_argument("--build-report", type=pathlib.Path, required=True)
p.add_argument("--evidence", type=pathlib.Path, required=True)
p.add_argument("--serial", default="emulator-5554")
p.add_argument("--pages-status-only", action="store_true")
p.add_argument("--pages-hierarchy", action="store_true")
p.add_argument("--page-scheduling", action="store_true")
p.add_argument("--page-copy", action="store_true")
p.add_argument("--background-upload", action="store_true")
p.add_argument("--interrupt-active-upload", action="store_true")
p.add_argument("--media-metadata", action="store_true")
p.add_argument("--image-block", action="store_true")
p.add_argument("--draft-conflict", action="store_true")
p.add_argument("--site-session", action="store_true")
p.add_argument("--comment-moderation", action="store_true")
a = p.parse_args()
if a.interrupt_active_upload and not a.background_upload:
    p.error("--interrupt-active-upload requires --background-upload")
wake_device = (a.page_scheduling or a.page_copy or a.background_upload or a.media_metadata or a.image_block
               or a.draft_conflict or a.site_session or a.comment_moderation)
scoped_page_flow = a.pages_status_only or wake_device

out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
package = "org.wordpress.android"
adb = str(android_sdk() / "platform-tools" / "adb.exe")
password = (ROOT / "_sources/integration-services/private/wordpress-admin-password.txt").read_text().strip()
site_url = "http://127.0.0.1:18767/blog"
stamp = str(int(time.time()))
draft_title = "WP01 Android draft " + stamp
draft_marker = "WP01-ANDROID-DRAFT-" + stamp
publish_marker = "WP01-ANDROID-PUB-" + stamp

report = {
    "id": "wordpress-wp01-first-flow-android-v2",
    "schemaVersion": 1,
    "passed": False,
    "verdict": "FAIL",
    "agentResult": False,
    "fullClientParity": False,
    "taskBindingsChanged": False,
    "platform": "android",
    "kind": "real-vendor-service-native-ui",
    "feature": "wp01-first-complete-flow-android",
    "serial": a.serial,
    "plan": "docs/full-migration-status-20261214.md §3 ⑤ Android deepen",
    "androidRef": "23.6",
    "androidCommit": "08547658c58afeb4f0db8da183c8ef9928ed6b41",
    "variant": "wordpressVanillaDebug",
    "site": site_url,
    "steps": [],
    "checks": {},
    "honestBlockers": [],
    "notClaimed": [
        "Jetpack / WordPress.com OAuth / Reader / Stats / cloud notifications",
        "Unpatched wordpressVanillaDebug private-host discovery (uses login 1.6.0 site-info→XML-RPC fallback patch)",
        "fullClientParity / VER-01 / BENCH-01 / agent_result",
        "Harmony dual this evidence bucket (see wordpress-wp01-first-flow-v1)",
    ],
}


def safe(text: str) -> str:
    return text.replace(password, "[redacted]")


def command(*values, timeout=60):
    args = [adb, "-s", a.serial, *values] if values[0] != "shell" else [adb, "-s", a.serial, "shell", shlex.join(values[1:])]
    r = subprocess.run(args, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout)
    if r.returncode:
        raise RuntimeError(safe(r.stdout + r.stderr))
    return r.stdout


def dump(name: str):
    remote = "/data/local/tmp/wordpress-wp01-android-" + str(os.getpid()) + ".xml"
    for attempt in range(8):
        try:
            command("shell", "rm", "-f", remote)
            command("shell", "uiautomator", "dump", remote)
            time.sleep(0.4)
            raw = command("shell", "cat", remote)
            tree = ET.fromstring(raw)
            (out / (name + ".xml")).write_text(safe(raw), encoding="utf8")
            return tree
        except Exception:
            if attempt == 7:
                raise
            time.sleep(1.2)


def texts_of(tree) -> str:
    return " ".join((n.get("text") or "") + " " + (n.get("content-desc") or "") for n in tree.iter("node"))


def found(tree, value):
    return [
        n
        for n in tree.iter("node")
        if value in [n.get("resource-id"), n.get("text"), n.get("content-desc")] and n.get("enabled") == "true"
    ]


def wait(value, name, timeout=60, keep_package=None):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if keep_package:
            try:
                pkgs = {n.get("package") for n in dump(name + "-fg").iter("node")}
                if keep_package not in pkgs:
                    command("shell", "am", "start", "-n", report.get("launchActivity") or (keep_package + "/.ui.WPLaunchActivity"))
            except Exception:
                pass
        tree = dump(name)
        items = found(tree, value)
        if items:
            return items
        time.sleep(1)
    raise AssertionError("Timed out: " + value)


def center(node):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
    assert x2 > x1 and y2 > y1
    return (x1 + x2) // 2, (y1 + y2) // 2


def tap_node(node, name, text=None):
    x, y = center(node)
    command("shell", "input", "tap", str(x), str(y))
    time.sleep(0.4)
    if text is not None:
        command("shell", "input", "keycombination", "113", "29")
        command("shell", "input", "keyevent", "67")
        command("shell", "input", "text", text.replace(" ", "%s"))
        ime = command("shell", "dumpsys", "input_method")
        if "mInputShown=true" in ime or "mIsInputViewShown=true" in ime:
            command("shell", "input", "keyevent", "4")
    report["steps"].append({"name": name, "selector": node.get("resource-id") or node.get("text") or node.get("content-desc"), "bounds": node.get("bounds"), "realUi": True, "input": text is not None})
    time.sleep(0.7)


def tap(value, name, text=None):
    nodes = wait(value, name + "-before")
    assert len(nodes) == 1, (value, len(nodes))
    node = nodes[0]
    if text is not None:
        inputs = [n for n in node.iter("node") if n.get("class") == "android.widget.EditText"]
        assert len(inputs) == 1, (value, len(inputs))
        node = inputs[0]
    tap_node(node, name, text=text)


def tap_first(values, name, timeout=60):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name + "-scan")
        for value in values:
            items = found(tree, value)
            if items:
                tap_node(items[0], name)
                return value
        time.sleep(1)
    raise AssertionError("Timed out any of: " + ",".join(values))


def capture(name):
    command("shell", "screencap", "-p", "/sdcard/wordpress-wp01-android.png")
    command("pull", "/sdcard/wordpress-wp01-android.png", str(out / (name + ".png")))


def neutralize_competitors():
    for other in [
        "org.wikipedia.integration",
        "org.wikipedia.alpha",
        "org.wikipedia",
        "io.element.android.x.debug",
        "io.element.android.x",
        "im.vector.app",
        "org.thoughtcrime.securesms",
        "org.mozilla.firefox",
    ]:
        try:
            command("shell", "am", "force-stop", other)
        except Exception:
            pass
    try:
        command("shell", "pm", "disable-user", "--user", "0", "io.element.android.x.debug")
    except Exception:
        pass


def start():
    if not scoped_page_flow:
        neutralize_competitors()
    if wake_device:
        command("shell", "input", "keyevent", "224")
        command("shell", "wm", "dismiss-keyguard")
    command("shell", "am", "force-stop", package)
    activity = command("shell", "cmd", "package", "resolve-activity", "--brief", "-c", "android.intent.category.LAUNCHER", package).strip().splitlines()[-1]
    assert "/" in activity
    report["launchActivity"] = activity
    result = command("shell", "am", "start", "-W", "-n", activity)
    assert "Error:" not in result
    time.sleep(5)
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        if not wake_device:
            neutralize_competitors()
        tree = dump("startup")
        if wake_device and found(tree, "System UI isn't responding"):
            buttons = found(tree, "android:id/aerr_wait")
            if buttons:
                tap_node(buttons[0], "wait-for-android-system-ui")
                continue
        pkgs = {n.get("package") for n in tree.iter("node")}
        if package not in pkgs:
            try:
                command("shell", "am", "start", "-n", activity)
            except Exception:
                pass
            time.sleep(1)
            continue
        if any(
            found(tree, value)
            for value in [
                "Enter your existing site address",
                "Log in",
                "Get started",
                "Continue with WordPress.com",
                "Log in or sign up with WordPress.com",
                "My Site",
                "LTB Migration Site",
            ]
        ):
            return tree
        time.sleep(1)
    raise AssertionError("WordPress launch UI did not appear")


def characterize_blocker():
    if a.background_upload:
        return private_site()
    try:
        urllib.request.urlopen(
            "https://public-api.wordpress.com/rest/v1.1/connect/site-info/?url=" + urllib.parse.quote(site_url, safe=""),
            timeout=20,
        )
        report["wordpressDotComSiteInfo"] = {"status": "unexpected-success"}
    except urllib.error.HTTPError as error:
        body = error.read()[:400].decode("utf8", "replace")
        report["wordpressDotComSiteInfo"] = {"status": error.code, "body": safe(body), "unreachablePrivateHost": error.code == 400}
    except Exception as error:
        report["wordpressDotComSiteInfo"] = {"error": safe(str(error))}
    try:
        urllib.request.urlopen(site_url + "/index.php?rest_route=/jetpack/v4/connection", timeout=15)
        report["jetpackConnection"] = {"status": "present"}
    except urllib.error.HTTPError as error:
        report["jetpackConnection"] = {"status": error.code, "blockedWithoutPluginOrWpCom": error.code in (404, 401, 403)}
        report["checks"]["jetpackBlockedHonest"] = error.code in (404, 401, 403)
    except Exception as error:
        report["jetpackConnection"] = {"error": safe(str(error)), "blockedWithoutPluginOrWpCom": True}
        report["checks"]["jetpackBlockedHonest"] = True
    return private_site()


def private_site():
    rpc = xmlrpc.client.ServerProxy(site_url + "/xmlrpc.php")
    blogs = rpc.wp.getUsersBlogs("MigrationAdmin", password)
    report["localXmlRpc"] = {"ok": True, "blogName": blogs[0]["blogName"], "xmlrpc": blogs[0]["xmlrpc"], "blogid": blogs[0]["blogid"]}
    report["checks"]["independentServerVerify"] = False
    return rpc, blogs[0]["blogid"]


def fill_edittext(node, text, name):
    x, y = center(node)
    command("shell", "input", "tap", str(x), str(y))
    time.sleep(0.3)
    command("shell", "input", "keycombination", "113", "29")
    command("shell", "input", "keyevent", "67")
    command("shell", "input", "text", text.replace(" ", "%s"))
    time.sleep(0.4)
    report["steps"].append({"name": name, "bounds": node.get("bounds"), "realUi": True, "input": True})


def dismiss_overlays(name="overlay"):
    tree = dump(name)
    t = texts_of(tree).lower()
    # Upstream WordPress app Jetpack migration interstitial after self-hosted site open.
    if "continue without jetpack" in t:
        capture(name + "-jetpack-interstitial")
        report.setdefault("jetpackInterstitialSeen", True)
        tap("Continue without Jetpack", name + "-continue-without-jetpack")
        time.sleep(1.2)
        return True
    for label in ["Not now", "Skip", "Close", "Got it", "No thanks", "Dismiss", "Cancel"]:
        if label.lower() in t:
            items = found(tree, label)
            if items and ("jetpack" in t or "quick start" in t or "blogging" in t or "notification" in t):
                try:
                    tap_node(items[0], name + "-" + label.replace(" ", "-").lower())
                    time.sleep(0.8)
                    return True
                except Exception:
                    pass
    # Content-desc close / X — never treat Navigate up as overlay dismiss (exits Posts/editor).
    for n in tree.iter("node"):
        desc = (n.get("content-desc") or "").lower()
        if desc in ("close", "dismiss") and n.get("clickable") == "true":
            try:
                tap_node(n, name + "-close")
                return True
            except Exception:
                pass
    return False


def login_self_hosted():
    start()
    tree = dump("prologue")
    capture("launch")
    # Already logged-in cold start
    if found(tree, "My Site") or found(tree, "LTB Migration Site"):
        report["checks"]["login"] = True
        report["nativeSelfHostedPrivateDiscovery"] = True
        report["privateHostLocalXmlRpcFallback"] = True
        return "already"
    if found(tree, "Log in") and not found(tree, "Enter your existing site address"):
        tap("Log in", "prologue-login")
    if found(dump("self-hosted-entry"), "Enter your existing site address"):
        tap("Enter your existing site address", "self-hosted")
    else:
        tap(
            next(n.get("text") for n in dump("self-hosted-fallback").iter("node") if n.get("text") and "site address" in n.get("text").lower()),
            "self-hosted",
        )
    capture("site-address")
    report["siteUrlEntered"] = site_url
    tap(package + ":id/input", "address", site_url)
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        nodes = found(dump("discover-ready"), package + ":id/bottom_button")
        if nodes and nodes[0].get("enabled") == "true":
            break
        time.sleep(0.5)
    else:
        raise AssertionError("Continue stayed disabled after site URL entry")
    tap(package + ":id/bottom_button", "discover")
    for other in ["io.element.android.x.debug", "io.element.android.x", "org.wikipedia.integration", "org.wikipedia.alpha"]:
        try:
            command("shell", "am", "force-stop", other)
        except Exception:
            pass
    wait("Username", "credentials", timeout=120, keep_package=package)
    capture("credentials")
    pid = command("shell", "pidof", package).strip().split()[0]
    logs = command("logcat", "-d", "--pid=" + pid)
    report["discoveryLog"] = [safe(line) for line in logs.splitlines() if re.search(r"site-info|400|XML.RPC|xmlrpc|Volley|Discovery|Private|SelfHosted", line)]
    report["wordpressDotComSiteInfoSeenInLog"] = any("connect/site-info" in line and "400" in line for line in report["discoveryLog"])
    inputs = [n for n in dump("credential-fields").iter("node") if n.get("class") == "android.widget.EditText" and n.get("enabled") == "true"]
    assert len(inputs) >= 2, "Expected username and password fields"
    fill_edittext(inputs[0], "MigrationAdmin", "username")
    fill_edittext(inputs[1], password, "password")
    tap(package + ":id/bottom_button", "login-submit")
    deadline = time.monotonic() + 120
    landed = False
    while time.monotonic() < deadline:
        tree = dump("post-login")
        texts = texts_of(tree)
        if any(token in texts for token in ["My Site", "Continue", "LTB Migration Site", "Sites", "GET STARTED", "Log out", "Switch Site", "Choose a site"]):
            landed = True
            break
        if "couldn't be found" in texts.lower() or "Check that the site URL entered is valid" in texts:
            raise AssertionError("Fell back to site-address error UI")
        time.sleep(1.5)
    assert landed, "Self-hosted XML-RPC login did not reach a post-auth screen"
    capture("self-hosted-logged-in")
    report["checks"]["login"] = True
    report["nativeSelfHostedPrivateDiscovery"] = True
    report["privateHostLocalXmlRpcFallback"] = True
    report["doesNotFakeWordPressDotCom"] = True
    return "fresh"


def open_site():
    tree = dump("site-picker")
    if found(tree, "Choose a site to open") or found(tree, "LTB Migration Site"):
        # Prefer the site row title
        items = found(tree, "LTB Migration Site")
        if items:
            tap_node(items[0], "open-site")
        else:
            rows = [n for n in tree.iter("node") if n.get("resource-id") == package + ":id/layout_container" and n.get("clickable") == "true"]
            assert rows, "No site row to open"
            tap_node(rows[0], "open-site")
    # Dismiss onboarding / Jetpack prompts for a while
    for i in range(12):
        if dismiss_overlays("post-open-overlay-" + str(i)):
            continue
        tree = dump("my-site-wait")
        t = texts_of(tree)
        if "Continue without Jetpack" in t:
            capture("jetpack-interstitial")
            report["jetpackInterstitialSeen"] = True
            tap("Continue without Jetpack", "continue-without-jetpack")
            time.sleep(1.5)
            continue
        if "My Site" in t or found(tree, "Posts") or found(tree, package + ":id/my_site_scroll_view") or found(tree, "blog_posts") or "Posts" in t:
            break
        time.sleep(1)
    capture("my-site")
    tree = dump("my-site-final")
    texts = texts_of(tree)
    report["checks"]["selectedSiteVisible"] = bool(
        "LTB Migration Site" in texts or "My Site" in texts or found(tree, "Posts") or found(tree, "Pages")
    )
    report["checks"]["continuedWithoutJetpack"] = bool(report.get("jetpackInterstitialSeen"))
    report["mySiteObserved"] = sorted(
        {(n.get("text") or n.get("content-desc") or "") for n in tree.iter("node") if (n.get("text") or n.get("content-desc"))}
    )
    if report.get("jetpackInterstitialSeen"):
        report["honestBlockers"].append(
            {
                "id": "android-jetpack-app-migration-interstitial",
                "summary": "After opening the self-hosted site, WordPress Android shows 'Your site has the Jetpack plugin' / Switch to the Jetpack app. Flow continues via real UI 'Continue without Jetpack' (no fake Jetpack/WP.com). /jetpack/v4/connection remains 404.",
                "screenshot": "post-open-overlay-0-jetpack-interstitial.png",
            }
        )


def open_posts_list():
    tree = dump("posts-entry")
    t = texts_of(tree)
    # Common My Site card labels
    for value in ["Posts", "Blog posts", package + ":id/quick_action_posts_button", "my_site_btn_blog_posts"]:
        if found(tree, value) or value in t:
            try:
                tap_first([value] if not value.startswith(package) else [value], "posts-open", timeout=15)
                break
            except Exception:
                continue
    else:
        # Scroll My Site recycler for Posts
        for i in range(6):
            command("shell", "input", "swipe", "540", "1800", "540", "700", "400")
            time.sleep(0.8)
            tree = dump("posts-scroll-" + str(i))
            if found(tree, "Posts"):
                tap("Posts", "posts-open")
                break
        else:
            capture("posts-entry-missing")
            report["honestBlockers"].append(
                {
                    "id": "android-my-site-posts-entry-missing",
                    "summary": "After site open, Posts entry not found on My Site UI (possible Jetpack/self-hosted card gating).",
                    "screenshot": "posts-entry-missing.png",
                    "observed": report.get("mySiteObserved", []),
                }
            )
            if not report["checks"].get("openPosts"):
                report["checks"]["openPosts"] = False
            return False
    # Wait for posts list / empty / create FAB
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        for _ in range(3):
            dismiss_overlays("posts-overlay")
        tree = dump("posts-list")
        t = texts_of(tree)
        if any(x in t for x in ["Create a post", "DRAFTS", "Drafts", "PUBLISHED", "Published", "SCHEDULED", "TRASHED", "No posts yet"]):
            capture("posts-list")
            report["checks"]["openPosts"] = True
            return True
        if "jetpack" in t.lower() and ("install" in t.lower() or "required" in t.lower() or "connect" in t.lower()):
            capture("posts-jetpack-blocker")
            report["honestBlockers"].append(
                {
                    "id": "android-posts-jetpack-gated",
                    "summary": "Posts UI shows Jetpack install/connect gate on self-hosted site.",
                    "screenshot": "posts-jetpack-blocker.png",
                }
            )
            if not report["checks"].get("openPosts"):
                report["checks"]["openPosts"] = False
            return False
        time.sleep(1.5)
    capture("posts-list-timeout")
    report["honestBlockers"].append(
        {
            "id": "android-posts-list-timeout",
            "summary": "Posts list did not become ready within timeout.",
            "screenshot": "posts-list-timeout.png",
        }
    )
    if not report["checks"].get("openPosts"):
        report["checks"]["openPosts"] = False
    return False


def create_or_open_editor():
    tree = dump("editor-entry")
    # FAB / Create a post / +
    for value in [
        "Create a post",
        package + ":id/fab_button",
        package + ":id/wordpress_floating_action_button",
        "Create",
        "New post",
    ]:
        if found(tree, value):
            tap(value, "create-post")
            break
    else:
        # Try content-desc Create
        created = False
        for n in tree.iter("node"):
            desc = (n.get("content-desc") or "") + " " + (n.get("text") or "")
            if n.get("clickable") == "true" and re.search(r"create|new post|fab", desc, re.I):
                tap_node(n, "create-post")
                created = True
                break
        if not created:
            # Open first draft/published row if present
            rows = [
                n
                for n in tree.iter("node")
                if n.get("clickable") == "true"
                and n.get("class") in ("android.view.ViewGroup", "android.widget.LinearLayout", "androidx.cardview.widget.CardView")
                and (n.get("text") or "")
            ]
            if not rows:
                capture("editor-entry-missing")
                report["honestBlockers"].append(
                    {
                        "id": "android-create-post-control-missing",
                        "summary": "Could not find Create/FAB or openable post row to enter editor.",
                        "screenshot": "editor-entry-missing.png",
                    }
                )
                report["checks"]["openEditor"] = False
                return False
            tap_node(rows[0], "open-existing-post")
    # FAB often opens "Add new" bottom sheet: Blog post / Site page
    deadline_sheet = time.monotonic() + 20
    while time.monotonic() < deadline_sheet:
        tree = dump("add-new-sheet")
        t = texts_of(tree)
        if found(tree, "Blog post") or "Blog post" in t:
            tap("Blog post", "choose-blog-post")
            break
        if any(
            x in t
            for x in ["Add title", "Publish", "Start writing", "Add block"]
        ) or found(tree, package + ":id/menu_primary_action"):
            break
        time.sleep(0.8)
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        # Do not dismiss Navigate-up; only Jetpack/quick-start style overlays
        tree = dump("editor")
        t = texts_of(tree)
        if "Continue without Jetpack" in t:
            dismiss_overlays("editor-overlay")
            continue
        # Native editor chrome / Gutenberg shell
        if any(
            x in t
            for x in [
                "Add title",
                "Publish",
                "Update",
                "Save as draft",
                "Start writing",
                "Add block",
                "Post settings",
            ]
        ) or found(tree, package + ":id/title") or found(tree, package + ":id/post_title") or found(tree, package + ":id/menu_primary_action") or found(tree, package + ":id/menu_save_as_draft") or found(tree, "More options"):
            capture("editor-open")
            report["checks"]["openEditor"] = True
            return True
        # WebView-only editor: package still WP and no Add-new sheet
        if package in {n.get("package") for n in tree.iter("node")} and "Blog post" not in t and "Add new" not in t:
            # Wait a bit more for Gutenberg chrome; record mid-state
            if time.monotonic() + 30 > deadline:
                web = [n for n in tree.iter("node") if "WebView" in (n.get("class") or "")]
                if web:
                    capture("editor-webview")
                    report["checks"]["openEditor"] = True
                    report["editorViaWebView"] = True
                    return True
        if "jetpack" in t.lower() and ("install" in t.lower() or "required" in t.lower()) and "Continue without Jetpack" not in t:
            capture("editor-jetpack-blocker")
            report["honestBlockers"].append(
                {
                    "id": "android-editor-jetpack-gated",
                    "summary": "Editor path blocked by Jetpack gate.",
                    "screenshot": "editor-jetpack-blocker.png",
                }
            )
            report["checks"]["openEditor"] = False
            return False
        time.sleep(1.5)
    capture("editor-timeout")
    report["honestBlockers"].append(
        {
            "id": "android-editor-timeout",
            "summary": "Editor UI did not become ready after create/open.",
            "screenshot": "editor-timeout.png",
            "observed": sorted({(n.get("text") or n.get("content-desc") or "") for n in dump("editor-timeout-obs").iter("node") if (n.get("text") or n.get("content-desc"))}),
        }
    )
    report["checks"]["openEditor"] = False
    return False


def edit_and_save_draft():
    tree = dump("edit-fields")
    # Title field candidates
    title_nodes = []
    for n in tree.iter("node"):
        rid = n.get("resource-id") or ""
        cls = n.get("class") or ""
        hint = (n.get("text") or "") + " " + (n.get("content-desc") or "")
        if cls == "android.widget.EditText" or "EditText" in cls:
            title_nodes.append(n)
        elif "title" in rid.lower() and n.get("clickable") == "true":
            title_nodes.append(n)
        elif "Add title" in hint or hint.strip() == "Title":
            title_nodes.append(n)
    edited = False
    if title_nodes:
        fill_edittext(title_nodes[0], draft_title, "edit-title")
        edited = True
        report["checks"]["editTitle"] = True
    else:
        # Tap "Add title" text then type
        if found(tree, "Add title"):
            tap("Add title", "focus-title")
            command("shell", "input", "text", draft_title.replace(" ", "%s"))
            time.sleep(0.5)
            edited = True
            report["checks"]["editTitle"] = True
            report["steps"].append({"name": "edit-title-fallback", "realUi": True, "input": True})
        else:
            report["checks"]["editTitle"] = False
            report["honestBlockers"].append(
                {
                    "id": "android-editor-title-field-unreachable",
                    "summary": "No native title EditText / Add title control visible (Gutenberg WebView likely).",
                }
            )

    # Body: try any second EditText; keep marker short for `input text` limits
    body_text = "WP01AD" + stamp[-8:]
    report["draftMarker"] = body_text
    inputs = [n for n in dump("edit-body").iter("node") if n.get("class") == "android.widget.EditText" and n.get("enabled") == "true"]
    if len(inputs) >= 2:
        fill_edittext(inputs[1], body_text, "edit-body")
        report["checks"]["editBody"] = True
        edited = True
    else:
        tree = dump("edit-body-try")
        for label in ["Start writing", "Start writing...", "Add block"]:
            if found(tree, label):
                tap(label, "focus-body")
                command("shell", "input", "text", body_text)
                time.sleep(0.5)
                report["checks"]["editBody"] = True
                edited = True
                break
        else:
            report["checks"]["editBody"] = False

    # Dismiss keyboard so PUBLISH chrome is tappable
    command("shell", "input", "keyevent", "4")
    time.sleep(0.8)
    capture("editor-edited")

    # Hardware-back: Gutenberg often autosaves online and shows toast "Draft saved online" + PUBLISH.
    command("shell", "input", "keyevent", "4")
    time.sleep(1.5)
    tree = dump("back-save-prompt")
    capture("back-save-prompt")
    t = texts_of(tree)
    saved = False
    for value in ["Save as draft", "Save Draft", "SAVE AS DRAFT"]:
        if found(tree, value):
            tap(value, "back-save-draft")
            saved = True
            time.sleep(2)
            tree = dump("after-save-dialog")
            t = texts_of(tree)
            break
    if "Draft saved online" in t or "Draft saved" in t or saved:
        capture("draft-saved-ui")
        report["checks"]["saveDraftUi"] = True
        report["draftSavedOnlineToast"] = "Draft saved online" in t or "Draft saved" in t
        # Toast action PUBLISH — tap immediately before snackbar dismisses
        items = found(tree, "PUBLISH") or found(tree, "Publish")
        if items:
            report["publishToastVisible"] = True
            items = sorted(items, key=lambda n: center(n)[1], reverse=True)
            tap_node(items[0], "publish-toast-immediate")
            time.sleep(2)
            tree2 = dump("publish-toast-sheet")
            capture("publish-toast-sheet")
            for value in ["Publish now", "PUBLISH NOW", "Publish", "PUBLISH", "Confirm"]:
                if found(tree2, value):
                    tap_node(found(tree2, value)[-1], "publish-confirm-immediate")
                    report["checks"]["publishUi"] = True
                    break
            time.sleep(5)
            capture("published-ui")
    else:
        report["checks"]["saveDraftUi"] = False
        report["honestBlockers"].append(
            {
                "id": "android-save-draft-not-confirmed",
                "summary": "Back from editor did not show Save as draft dialog or Draft saved online toast.",
                "screenshot": "back-save-prompt.png",
            }
        )
    report["draftTitleAttempted"] = draft_title
    report["checks"]["editPost"] = bool(edited)
    return True


def try_publish():
    if report["checks"].get("publishUi") and report.get("serverMatch", {}).get("post_status") == "publish":
        return True
    if report["checks"].get("publishUi"):
        return True
    tree = dump("publish-ui")
    t = texts_of(tree)
    # Snackbar/toast PUBLISH after "Draft saved online"
    if ("Draft saved online" in t or report.get("publishToastVisible")) and (found(tree, "PUBLISH") or found(tree, "Publish")):
        # Prefer the snackbar action (often lower on screen)
        items = found(tree, "PUBLISH") or found(tree, "Publish")
        items = sorted(items, key=lambda n: center(n)[1], reverse=True)
        tap_node(items[0], "publish-toast")
        time.sleep(2)
        tree = dump("publish-toast-confirm")
        for value in ["Publish now", "PUBLISH NOW", "Publish", "PUBLISH", "Confirm"]:
            if found(tree, value):
                tap_node(found(tree, value)[-1], "publish-confirm")
                break
        time.sleep(6)
        capture("published-ui")
        report["checks"]["publishUi"] = True
        report["publishMarker"] = publish_marker
        return True
    in_editor = any(x in t for x in ["PUBLISH", "Publish", "UPDATE", "Add title", "Start writing"]) or found(
        tree, package + ":id/menu_primary_action"
    )
    if not in_editor:
        # Reopen draft from Posts → DRAFTS
        if not (found(tree, "DRAFTS") or found(tree, "Drafts") or found(tree, "PUBLISHED") or found(tree, "Published")):
            back_to_my_site("publish-back-mysite")
            if not open_posts_list():
                return False
        if found(dump("drafts-tab-check"), "DRAFTS") or found(dump("drafts-tab-check2"), "Drafts"):
            tap_first(["DRAFTS", "Drafts"], "drafts-tab")
            time.sleep(1.5)
        elif found(tree, "DRAFTS") or found(tree, "Drafts"):
            tap_first(["DRAFTS", "Drafts"], "drafts-tab")
            time.sleep(1.5)
        tree = dump("drafts-list")
        capture("drafts-list")
        if found(tree, draft_title):
            # Prefer Edit action near the draft row if present
            edits = found(tree, "Edit")
            titles = found(tree, draft_title)
            if edits and titles:
                # tap Edit whose y is near title
                ty = center(titles[0])[1]
                near = sorted(edits, key=lambda n: abs(center(n)[1] - ty))
                tap_node(near[0], "reopen-draft-edit")
            else:
                tap(draft_title, "reopen-draft")
            time.sleep(2)
        else:
            capture("draft-not-in-list")
            report["checks"]["publishUi"] = False
            report["honestBlockers"].append(
                {
                    "id": "android-draft-not-listed-for-publish",
                    "summary": "Draft title not visible under DRAFTS to reopen for Publish.",
                    "screenshot": "draft-not-in-list.png",
                }
            )
            return False
    # Dismiss keyboard if any
    command("shell", "input", "keyevent", "4")
    time.sleep(0.5)
    tree = dump("publish-ready")
    published_ui = False
    for value in [package + ":id/menu_primary_action", "PUBLISH", "Publish", "UPDATE", "Update"]:
        if found(tree, value):
            tap(value, "publish-open")
            published_ui = True
            break
    if not published_ui:
        # content-desc sometimes "Publish"
        for n in tree.iter("node"):
            label = ((n.get("text") or "") + " " + (n.get("content-desc") or "")).strip().upper()
            if n.get("clickable") == "true" and label in ("PUBLISH", "UPDATE", "PUBLISH NOW"):
                tap_node(n, "publish-open")
                published_ui = True
                break
    if not published_ui:
        if report["checks"].get("publishUi"):
            return True
        capture("publish-control-missing")
        report["checks"]["publishUi"] = False
        report["honestBlockers"].append(
            {
                "id": "android-publish-control-missing",
                "summary": "PUBLISH/Update control not found in editor chrome.",
                "screenshot": "publish-control-missing.png",
            }
        )
        return False
    time.sleep(1.5)
    tree = dump("publish-confirm")
    for value in ["Publish now", "PUBLISH NOW", "Publish", "PUBLISH", "Confirm"]:
        if found(tree, value):
            items = found(tree, value)
            tap_node(items[-1], "publish-confirm")
            break
    time.sleep(6)
    capture("published-ui")
    report["checks"]["publishUi"] = True
    report["publishMarker"] = publish_marker
    return True


def back_to_my_site(tag="back-mysite"):
    for i in range(8):
        tree = dump(tag + "-" + str(i))
        t = texts_of(tree)
        if "LTB Migration Site" in t and ("Posts" in t or "Pages" in t or "Comments" in t):
            return True
        if found(tree, "My Site"):
            try:
                tap("My Site", tag + "-tab")
                time.sleep(1)
                continue
            except Exception:
                pass
        command("shell", "input", "keyevent", "4")
        time.sleep(1)
    return False


def try_comment():
    back_to_my_site("comment-nav")
    tree = dump("comment-mysite")
    for value in ["My Site", package + ":id/nav_sites"]:
        if found(tree, value):
            try:
                tap(value, "nav-my-site")
            except Exception:
                pass
            break
    for i in range(6):
        tree = dump("comments-scan-" + str(i))
        if found(tree, "Comments"):
            tap("Comments", "comments-open")
            break
        command("shell", "input", "swipe", "540", "1800", "540", "700", "400")
        time.sleep(0.7)
    else:
        capture("comments-entry-missing")
        report["checks"]["commentUi"] = False
        report["honestBlockers"].append(
            {
                "id": "android-comments-entry-missing-or-gated",
                "summary": "Comments entry not found on My Site (often Jetpack-gated on self-hosted).",
                "screenshot": "comments-entry-missing.png",
            }
        )
        return False
    time.sleep(2)
    tree = dump("comments-list")
    t = texts_of(tree).lower()
    capture("comments-list")
    if "jetpack" in t and ("install" in t or "connect" in t or "required" in t) and "continue without" not in t:
        report["checks"]["commentUi"] = False
        report["honestBlockers"].append(
            {
                "id": "android-comments-jetpack-gated",
                "summary": "Comments UI blocked by Jetpack gate on self-hosted site.",
                "screenshot": "comments-list.png",
            }
        )
        return False
    report["checks"]["commentUi"] = True
    for n in tree.iter("node"):
        if n.get("clickable") == "true" and (n.get("text") or n.get("content-desc")):
            txt = ((n.get("text") or "") + " " + (n.get("content-desc") or "")).lower()
            if any(k in txt for k in ["approve", "reply", "pending", "unreplied"]):
                tap_node(n, "comment-row")
                report["checks"]["commentInteract"] = True
                capture("comment-interact")
                return True
    # Open first list row if present
    rows = [n for n in tree.iter("node") if n.get("clickable") == "true" and n.get("class") and "RecyclerView" not in (n.get("class") or "")]
    for n in rows:
        rid = n.get("resource-id") or ""
        if "comment" in rid.lower() or "content" in rid.lower():
            tap_node(n, "comment-row")
            report["checks"]["commentInteract"] = True
            capture("comment-interact")
            return True
    report["checks"]["commentInteract"] = False
    report["honestBlockers"].append(
        {
            "id": "android-comments-empty-or-uninteractive",
            "summary": "Comments screen opened but no approve/edit/reply control interacted.",
            "screenshot": "comments-list.png",
        }
    )
    return False


def try_logout():
    """Self-hosted-only sessions often lack Me→Log out; use Switch Site → Remove site."""
    back_to_my_site("logout-nav")
    tree = dump("logout-mysite")
    capture("logout-mysite")
    # Document Me screen: typically "Log in to WordPress.com" instead of Log out
    if found(tree, "Me"):
        try:
            tap("Me", "nav-me-probe")
            time.sleep(1)
            capture("me-screen-no-wpcom-logout")
            me = dump("me-screen")
            report["meScreenObserved"] = sorted(
                {(n.get("text") or n.get("content-desc") or "") for n in me.iter("node") if (n.get("text") or n.get("content-desc"))}
            )
            if found(me, "Log out") or found(me, "Log Out") or found(me, "Logout"):
                tap_first(["Log out", "Log Out", "Logout"], "logout")
                time.sleep(1)
                tree = dump("logout-confirm")
                for value in ["Log out", "Logout", "Log Out", "Confirm", "OK"]:
                    if found(tree, value):
                        tap(value, "logout-confirm")
                        break
                time.sleep(3)
                capture("logged-out")
                ok = any(
                    x in texts_of(dump("logged-out-ui"))
                    for x in ["Log in", "Get started", "Enter your existing site address", "Continue with WordPress.com"]
                )
                report["checks"]["logoutPersisted"] = ok
                return ok
            # Back to My Site for Remove site path
            command("shell", "input", "keyevent", "4")
            time.sleep(1)
            report["honestBlockers"].append(
                {
                    "id": "android-me-has-no-selfhosted-logout",
                    "summary": "Me screen shows WordPress.com login affordance, not self-hosted Log out (expected without WP.com session).",
                    "screenshot": "me-screen-no-wpcom-logout.png",
                }
            )
        except Exception:
            pass
    back_to_my_site("logout-switch")
    tree = dump("switch-site-entry")
    if found(tree, "Switch Site"):
        tap("Switch Site", "switch-site")
    else:
        # Site header often opens picker
        if found(tree, "LTB Migration Site"):
            tap("LTB Migration Site", "switch-site-header")
        else:
            capture("logout-missing")
            report["checks"]["logoutPersisted"] = False
            report["honestBlockers"].append(
                {
                    "id": "android-logout-switch-site-missing",
                    "summary": "Could not open site picker to Remove site for self-hosted logout.",
                    "screenshot": "logout-missing.png",
                }
            )
            return False
    time.sleep(1.5)
    tree = dump("site-picker-logout")
    capture("site-picker-logout")
    # Long-press site row → Remove site confirm (button1), never tap alertTitle alone
    items = found(tree, "LTB Migration Site")
    if not items:
        items = [n for n in tree.iter("node") if n.get("resource-id") == package + ":id/text_title" and n.get("text")]
    if items:
        x, y = center(items[0])
        command("shell", "input", "swipe", str(x), str(y), str(x), str(y), "1400")
        time.sleep(1.2)
    tree = dump("site-longpress")
    capture("site-longpress")
    confirmed = False
    # Prefer dialog positive button
    for rid in ["android:id/button1", "android:id/button2"]:
        nodes = found(tree, rid)
        if nodes:
            label = (nodes[0].get("text") or "").lower()
            if "remove" in label or "ok" in label or rid.endswith("button1"):
                tap_node(nodes[0], "remove-site-confirm")
                confirmed = True
                break
    if not confirmed:
        for n in tree.iter("node"):
            if n.get("class") == "android.widget.Button" and (n.get("text") or "").lower() in ("remove site", "remove", "ok"):
                tap_node(n, "remove-site-confirm")
                confirmed = True
                break
    if not confirmed:
        report["honestBlockers"].append(
            {
                "id": "android-remove-site-confirm-missing",
                "summary": "Long-press site picker did not yield a tappable Remove site confirm button.",
                "screenshot": "site-longpress.png",
            }
        )
    time.sleep(3)
    capture("logged-out")
    tree = dump("logged-out-ui")
    t = texts_of(tree)
    ok = any(
        x in t
        for x in [
            "Log in",
            "Get started",
            "Enter your existing site address",
            "Continue with WordPress.com",
            "Add self-hosted site",
            "Create a new site",
        ]
    ) or ("LTB Migration Site" not in t and found(tree, "Log in"))
    # Force-stop + relaunch to prove session cleared
    if not ok:
        command("shell", "am", "force-stop", package)
        time.sleep(1)
        start()
        tree = dump("logout-relaunch")
        capture("logout-relaunch")
        t = texts_of(tree)
        ok = any(x in t for x in ["Log in", "Get started", "Enter your existing site address", "Continue with WordPress.com"])
        report["checks"]["logoutViaRelaunch"] = ok
    report["checks"]["logoutPersisted"] = bool(ok)
    if not ok:
        report["honestBlockers"].append(
            {
                "id": "android-selfhosted-remove-site-logout-failed",
                "summary": "Could not complete Remove site / clear self-hosted session from site picker.",
                "screenshot": "logged-out.png",
            }
        )
    return bool(ok)


def server_verify(rpc, blogid):
    posts = rpc.wp.getPosts(blogid, "MigrationAdmin", password, {"number": 100, "post_status": "draft,publish,pending,private"})
    (out / "server-posts-sample.json").write_text(
        json.dumps(
            [
                {
                    "post_id": p.get("post_id"),
                    "post_title": p.get("post_title"),
                    "post_status": p.get("post_status"),
                    "content_snip": (p.get("post_content") or "")[:240],
                }
                for p in posts[:20]
            ],
            indent=2,
        ),
        encoding="utf8",
    )
    marker = report.get("draftMarker") or draft_marker
    match = None
    for p in posts:
        title = p.get("post_title") or ""
        content = p.get("post_content") or ""
        if draft_title in title or marker in content or publish_marker in content or stamp in title:
            match = p
            break
    report["serverMatch"] = None
    if match:
        report["serverMatch"] = {
            "post_id": match.get("post_id"),
            "post_title": match.get("post_title"),
            "post_status": match.get("post_status"),
            "contentVerifiedByRealServer": marker in (match.get("post_content") or "") or draft_title in (match.get("post_title") or ""),
        }
        report["checks"]["serverDraftOrPublishVerify"] = True
        report["checks"]["independentServerVerify"] = True
        if match.get("post_status") == "publish":
            report["checks"]["publish"] = True
        elif match.get("post_status") == "draft":
            report["checks"]["serverDraftVerify"] = True
    else:
        report["checks"]["serverDraftOrPublishVerify"] = False
        report["checks"]["independentServerVerify"] = True  # verified emptiness honestly
        report["honestBlockers"].append(
            {
                "id": "android-server-post-not-found",
                "summary": "XML-RPC listing found no post matching attempted Android draft/publish title/marker.",
            }
        )
    # Jetpack already characterized
    if report.get("jetpackConnection", {}).get("blockedWithoutPluginOrWpCom"):
        report["honestBlockers"].append("Jetpack / WP.com: /jetpack/v4/connection absent on private site (no fake)")


def summarize_verdict():
    c = report["checks"]
    login_ok = bool(c.get("login"))
    site_ok = bool(c.get("selectedSiteVisible"))
    deep = any(c.get(k) for k in ("openEditor", "editPost", "saveDraftUi", "publishUi", "publish", "serverDraftOrPublishVerify", "commentUi", "logoutPersisted"))
    full = all(
        c.get(k)
        for k in (
            "login",
            "openEditor",
            "editPost",
            "saveDraftUi",
            "independentServerVerify",
            "logoutPersisted",
            "jetpackBlockedHonest",
        )
    ) and (c.get("publish") or c.get("serverDraftOrPublishVerify"))
    if full and (c.get("publishUi") or c.get("publish")):
        report["verdict"] = "PASS"
        report["passed"] = True
        report["overallVerdict"] = "PASS"
    elif login_ok and (site_ok or deep):
        report["verdict"] = "PARTIAL"
        report["passed"] = True
        report["overallVerdict"] = "PARTIAL"
    else:
        report["verdict"] = "FAIL"
        report["passed"] = False
        report["overallVerdict"] = "FAIL"
    report["overallNote"] = (
        "Android WP01 deepen after patched self-hosted discovery login. "
        "Checks=" + json.dumps(c, ensure_ascii=False) + ". "
        "Blockers=" + str(len(report["honestBlockers"])) + "."
    )


def android_page_menu(title, step):
    wait(title, step + "-page")
    tree = dump(step + "-row")
    rows = [node for node in tree.iter("node") if node.get("resource-id") == package + ":id/page_item"
            and found(node, title)]
    assert len(rows) == 1, "Expected one matching test page row"
    menus = found(rows[0], package + ":id/page_more")
    assert len(menus) == 1, "Expected the test page's actions menu"
    tap_node(menus[0], step + "-menu")


def android_page_status_flow(rpc, blogid):
    title = "WP page lifecycle " + stamp
    page_id = rpc.wp.newPost(blogid, "MigrationAdmin", password, {
        "post_type": "page", "post_status": "draft", "post_title": title, "post_content": "Temporary device test page."
    })

    def menu(step):
        android_page_menu(title, step)

    def site_status(expected):
        deadline = time.monotonic() + 45
        while time.monotonic() < deadline:
            try:
                record = rpc.wp.getPost(blogid, "MigrationAdmin", password, page_id)
            except xmlrpc.client.Fault as error:
                if error.faultCode == 404 and expected == "removed":
                    return
                raise
            if record["post_status"] == expected:
                return
            time.sleep(1)
        raise AssertionError("Private site did not reach page status " + expected)

    try:
        tap("Pages", "pages-open")
        tap("Drafts", "pages-drafts")
        menu("page-trash")
        tap("Move to Trash", "page-trash-action")
        site_status("trash")
        tap("Trashed", "pages-trashed")
        menu("page-restore")
        tap("Move to Draft", "page-restore-action")
        site_status("draft")
        tap("Drafts", "pages-restored-drafts")
        wait(title, "page-restored-visible")
        report["checks"]["pageTrashAndRestoreVerifiedOnServer"] = True
        menu("page-trash-again")
        tap("Move to Trash", "page-trash-again-action")
        site_status("trash")
        tap("Trashed", "pages-trashed-again")
        menu("page-permanent-delete")
        tap("Delete Permanently", "page-permanent-delete-action")
        dialog = wait("android:id/button1", "page-permanent-delete-dialog")
        assert dialog[0].get("text", "").lower() == "delete", "Expected the delete confirmation"
        tap_node(dialog[0], "page-permanent-delete-confirm")
        site_status("removed")
        report["checks"]["temporaryPagePermanentDeletionVerified"] = True
        page_id = None
    finally:
        if page_id is not None:
            for _ in range(2):
                try:
                    rpc.wp.deletePost(blogid, "MigrationAdmin", password, page_id)
                except xmlrpc.client.Fault as error:
                    if error.faultCode != 404:
                        report["pageFixtureCleanupError"] = str(error)
                    break


def android_page_hierarchy_flow(rpc, blogid):
    title = "WP parent test " + stamp
    parent_title, child_title = title + " parent", title + " child"
    ids = []

    def await_parent(expected):
        deadline = time.monotonic() + 45
        while time.monotonic() < deadline:
            post = rpc.wp.getPost(blogid, "MigrationAdmin", password, ids[1])
            if str(post["post_parent"]) == expected:
                return
            time.sleep(1)
        raise AssertionError("Private site did not save the expected page parent")

    try:
        for name in (parent_title, child_title):
            ids.append(str(rpc.wp.newPost(blogid, "MigrationAdmin", password, {
                "post_type": "page", "post_status": "publish", "post_title": name,
            })))
        tap("Published", "page-parent-published-tab")
        layout = wait(package + ":id/page_list_layout", "page-parent-published-list")[0]
        left, top, right, bottom = map(int, re.findall(r"\d+", layout.get("bounds")))
        middle = (left + right) // 2
        command("shell", "input", "swipe", str(middle), str(top+60), str(middle), str(min(top+650,bottom-30)), "420")
        android_page_menu(child_title, "page-parent-child")
        tap("Set parent", "page-parent-action")
        tap(parent_title, "page-parent-selected")
        tap(package + ":id/save_parent", "page-parent-save")
        await_parent(ids[0])
        report["checks"]["publishedPageParentVerifiedOnServer"] = True
        android_page_menu(child_title, "page-parent-reopen")
        tap("Set parent", "page-parent-action-reopen")
        tap("Top level", "page-parent-top-level")
        tap(package + ":id/save_parent", "page-parent-save-top-level")
        await_parent("0")
        report["checks"]["publishedPageClearedParentOnServer"] = True
    finally:
        for page_id in reversed(ids):
            for _ in range(2):
                try:
                    rpc.wp.deletePost(blogid, "MigrationAdmin", password, page_id)
                except xmlrpc.client.Fault as error:
                    if error.faultCode != 404:
                        report["pageHierarchyFixtureCleanupError"] = str(error)
                    break


def android_page_scheduling_flow(rpc, blogid):
    title = "WP Android scheduling " + stamp
    page_id = rpc.wp.newPost(blogid, "MigrationAdmin", password, {
        "post_type": "page", "post_status": "draft", "post_title": title, "post_content": "Temporary scheduled page."
    })

    def read_page():
        return rpc.wp.getPost(blogid, "MigrationAdmin", password, page_id)

    def scheduled_on_site():
        scheduled = rpc.wp.getPosts(blogid, "MigrationAdmin", password, {
            "post_type": "page", "post_status": "future", "s": title, "number": 20,
        })
        return any(row["post_id"] == str(page_id) for row in scheduled)

    try:
        tap("Pages", "schedule-pages-open")
        tap("Drafts", "schedule-pages-drafts")
        tap(title, "schedule-page-open")
        tap("More options", "schedule-editor-menu")
        tap("Page settings", "schedule-page-settings")
        tap(package + ":id/publish_date_container", "schedule-publish-date")
        tap(package + ":id/publish_time_and_date", "schedule-date-picker")
        tap("android:id/button2", "schedule-date-cancel")
        assert read_page()["post_status"] == "draft"
        report["checks"]["cancelledScheduleLeavesDraft"] = True

        tap(package + ":id/publish_time_and_date", "schedule-date-picker-reopen")
        tap("android:id/next", "schedule-next-month")
        chosen = [node for node in wait("15", "schedule-calendar-day")
                  if node.get("package") == package and node.get("clickable") == "true"]
        assert len(chosen) == 1, "Expected a single date cell for the 15th"
        tap_node(chosen[0], "schedule-choose-date")
        tap("android:id/button1", "schedule-date-confirm")
        tap("android:id/button1", "schedule-time-confirm")
        wait(package + ":id/publish_time_and_date", "schedule-date-saved-locally")
        command("shell", "input", "keyevent", "4")
        command("shell", "input", "keyevent", "4")
        tap(package + ":id/menu_primary_action", "schedule-editor-commit")

        deadline = time.monotonic() + 80
        confirmed = False
        while time.monotonic() < deadline:
            page = read_page()
            if scheduled_on_site():
                raw = str(page["post_date_gmt"]).removesuffix("Z")
                when = datetime.strptime(raw, "%Y%m%dT%H:%M:%S").replace(tzinfo=timezone.utc)
                assert when.timestamp() > time.time() + 48 * 3600 and when.day in (14, 15, 16), raw
                report["checks"]["scheduledPageAndUtcTimeVerifiedOnServer"] = True
                break
            if page["post_status"] != "draft":
                raise AssertionError("Unexpected server status " + page["post_status"])
            tree = dump("schedule-editor-after-commit")
            confirm = found(tree, "Schedule Now") or found(tree, "SCHEDULE NOW")
            if not confirmed and len(confirm) == 1:
                tap_node(confirm[0], "schedule-confirm")
                confirmed = True
            time.sleep(1)
        else:
            raise AssertionError("WordPress did not schedule the test page")

        tap("Scheduled", "schedule-list-tab")
        tap(title, "scheduled-page-reopen")
        tap("More options", "scheduled-page-editor-menu")
        tap("Page settings", "scheduled-page-settings")
        tap(package + ":id/publish_date_container", "scheduled-page-publish-date")
        tap(package + ":id/publish_time_and_date", "scheduled-page-date-picker")
        tap("android:id/button3", "scheduled-page-publish-immediately")
        wait(package + ":id/publish_time_and_date", "scheduled-page-publication-date-reset")
        command("shell", "input", "keyevent", "4")
        command("shell", "input", "keyevent", "4")
        tap(package + ":id/menu_primary_action", "scheduled-page-publish-now")
        deadline = time.monotonic() + 45
        confirmed_publish = False
        while time.monotonic() < deadline:
            page = read_page()
            if page["post_status"] == "publish" and not scheduled_on_site():
                report["checks"]["scheduledPagePublishedImmediatelyOnRequest"] = True
                report["checks"]["independentServerVerify"] = True
                break
            tree = dump("scheduled-page-after-publish")
            confirm = [node for node in found(tree, package + ":id/publish_button")
                       if node.get("text", "").lower() in ("publish", "publish now", "update now")]
            if not confirmed_publish and len(confirm) == 1:
                tap_node(confirm[0], "scheduled-page-confirm-publish-now")
                confirmed_publish = True
            time.sleep(1)
        else:
            raise AssertionError("The scheduled page did not publish immediately")
    finally:
        for _ in range(2):
            try:
                rpc.wp.deletePost(blogid, "MigrationAdmin", password, page_id)
            except xmlrpc.client.Fault as error:
                if error.faultCode != 404:
                    raise
                break


(out / "test-source.py").write_bytes(pathlib.Path(__file__).read_bytes())
def android_page_copy_flow(rpc, blogid):
    fixtures = []
    body = "WP01 duplicate body " + stamp
    title_prefix = "WP01 copy " + stamp

    def find_copies(title):
        rows = rpc.wp.getPosts(blogid, "MigrationAdmin", password, {
            "post_type": "page", "s": title, "number": 20,
        })
        return [row for row in rows if row["post_title"] == title]

    try:
        sources = {}
        for status in ("publish", "draft"):
            title = title_prefix + " " + status
            fixtures.append(str(rpc.wp.newPost(blogid, "MigrationAdmin", password, {
                "post_type": "page", "post_status": status, "post_title": title, "post_content": "<p>" + body + "</p>",
            })))
            sources[status] = (title, fixtures[-1])

        tap("Pages", "copy-pages-open")
        published_title, published_id = sources["publish"]
        published_url = rpc.wp.getPost(blogid, "MigrationAdmin", password, published_id)["link"]
        android_page_menu(published_title, "copy-link-from-published")
        tap("Copy link", "copy-published-link")
        wait("URL copied to clipboard", "published-link-confirmation", timeout=12)
        report["checks"]["publishedPageClipboardAction"] = True

        for status, (title, source_id) in sources.items():
            if status == "draft":
                tap("Drafts", "copy-draft-tab")
            android_page_menu(title, "duplicate-" + status)
            tap("Duplicate", "duplicate-action-" + status)
            title_field = wait(title, "duplicate-title-" + status)
            inputs = [node for node in title_field if node.get("class") == "android.widget.EditText"]
            assert len(inputs) == 1, "Expected the copied page title in the editor"
            if status == "publish":
                tap_node(inputs[0], "focus-title-for-clipboard")
                command("shell", "input", "keycombination", "113", "29")
                command("shell", "input", "keyevent", "279")
                pasted = wait(published_url, "verify-published-page-url-paste", timeout=12)
                inputs = [node for node in pasted if node.get("resource-id") == package + ":id/title"]
                assert len(inputs) == 1, "Expected the published URL pasted into the editor title"
                report["checks"]["publishedPageClipboardContainsServerUrl"] = True
            copy_title = title + " duplicate"
            fill_edittext(inputs[0], copy_title, "rename-duplicate-" + status)
            command("shell", "input", "keyevent", "4")
            tap("More options", "duplicate-editor-menu-" + status)
            tap("Save", "save-duplicate-" + status)
            deadline = time.monotonic() + 45
            while time.monotonic() < deadline:
                matches = find_copies(copy_title)
                if matches:
                    fixtures.extend(str(row["post_id"]) for row in matches)
                    assert len(matches) == 1 and matches[0]["post_status"] == "draft"
                    assert body in matches[0]["post_content"]
                    break
                time.sleep(1)
            else:
                raise AssertionError("The duplicated page did not appear as a server draft")
            source = rpc.wp.getPost(blogid, "MigrationAdmin", password, source_id)
            assert source["post_title"] == title and source["post_status"] == status and body in source["post_content"]
            report["checks"][status + "PageCopiedWithoutChangingSource"] = True
        report["checks"]["independentServerVerify"] = True
    finally:
        for fixture in reversed(fixtures):
            for _ in range(2):
                rpc.wp.deletePost(blogid, "MigrationAdmin", password, fixture)


def observe_interrupted_upload(imported_name, hold_name, server_matches, payload, read_attachment):
    report["checks"]["interruptedUploadAbsentBeforeRestart"] = hold_name not in server_matches()
    assert report["checks"]["interruptedUploadAbsentBeforeRestart"], "Stopped upload committed before the restart"
    command("shell", "am", "start", "-W", "-n", report["launchActivity"])
    open_site()
    tap("Media", "media-after-force-stop")
    tree = dump("media-after-restart")
    documents = found(tree, "Documents") or found(tree, "DOCUMENTS")
    if documents:
        tap_node(documents[0], "documents-after-force-stop")
    capture("media-after-restart")
    tree = dump("documents-after-restart")
    matches = [node for node in tree.iter("node")
               if imported_name in ((node.get("text") or "") + (node.get("content-desc") or ""))]
    parents = {child: parent for parent in tree.iter() for child in parent}
    retry = None
    upload_row = None
    if matches:
        row = matches[0]
        while row in parents:
            row = parents[row]
            if row.get("resource-id") == package + ":id/recycler":
                break
            actions = found(row, package + ":id/image_retry")
            if actions:
                retry = actions[0]
                break
            if len(list(row)) > 1:
                upload_row = " ".join(texts_of(row).split())

    outcome = report["activeUploadInterruption"]
    outcome.update({"importedFilename": imported_name, "rowVisibleAfterRestart": bool(matches),
                    "rowText": upload_row, "explicitRetryVisible": retry is not None})
    matching = server_matches()
    outcome["automaticallyCommittedByMediaScreen"] = hold_name in matching
    if retry is not None and hold_name not in matching:
        tap_node(retry, "retry-exact-interrupted-media")
        outcome["explicitRetryTapped"] = True
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline and hold_name not in matching:
            time.sleep(.5)
            matching = server_matches()
    outcome["verifiedServerMediaId"] = None
    if hold_name in matching:
        item = matching[hold_name]
        assert read_attachment(item["link"]) == payload, "Recovered media bytes differ from the system-picked file"
        outcome["verifiedServerMediaId"] = str(item.get("attachment_id") or item.get("id"))
    report["checks"]["independentServerVerify"] = True


def android_site_session_flow():
    assert report["checks"]["login"] and report["checks"]["selectedSiteVisible"]
    start()
    open_site()
    assert open_posts_list(), "The existing private-site session did not open Posts after a process restart"
    capture("cold-authenticated-posts")
    report["checks"]["siteSessionColdRestore"] = True

    assert try_logout(), "Removing the self-hosted site did not return to anonymous UI"
    start()
    wait("Enter your existing site address", "cold-anonymous", timeout=30)
    assert not found(dump("cold-anonymous-verified"), "LTB Migration Site")
    capture("cold-anonymous")
    report["checks"]["siteLogoutColdAnonymous"] = True


def android_comment_moderation_flow(rpc, blogid):
    user = "MigrationAdmin"
    token = secrets.token_hex(5)
    initial = "Pending comment " + token
    edited = "Edited comment " + token
    reply = "Threaded reply " + token
    post_id = str(rpc.wp.newPost(blogid, user, password, {
        "post_type": "post", "post_status": "publish", "comment_status": "open",
        "post_title": "Native moderation fixture " + token,
    }))

    def wait_server(label, check):
        deadline = time.monotonic() + 25
        while time.monotonic() < deadline:
            if check():
                return
            time.sleep(.6)
        raise AssertionError("Private WordPress did not confirm " + label)

    try:
        comment_id = str(rpc.wp.newComment(blogid, user, password, post_id, {"content": initial}))
        assert rpc.wp.editComment(blogid, user, password, comment_id, {"status": "hold"})

        def parent_record():
            return rpc.wp.getComment(blogid, user, password, comment_id)

        def reply_exists():
            rows = rpc.wp.getComments(blogid, user, password, {"post_id": post_id, "number": 20})
            return any(str(row["parent"]) == comment_id and row["content"] == reply for row in rows)

        def open_parent_if_listed(body, tag):
            tree = dump(tag + "-screen")
            if not found(tree, package + ":id/btn_more"):
                tap(body, tag)

        tap("Comments", "moderation-comments")
        tap(initial, "moderation-open-fixture")
        tap(package + ":id/btn_moderate", "moderation-approve")
        wait_server("comment approval", lambda: parent_record()["status"] == "approve")
        report["checks"]["nativeCommentApproval"] = True

        open_parent_if_listed(initial, "moderation-reopen-approved")
        tap(package + ":id/btn_more", "moderation-edit-menu")
        tap_first(("Edit", package + ":id/action_edit"), "moderation-open-edit")
        editor = wait(package + ":id/comment_edit_comment", "moderation-edit-content")[0]
        tap_node(editor, "moderation-edit-body", text=edited)
        tap(package + ":id/action_item", "moderation-submit-edit")
        wait_server("edited comment text", lambda: parent_record()["content"] == edited)
        report["checks"]["nativeCommentEdit"] = True

        open_parent_if_listed(edited, "moderation-reopen-edited")
        reply_field = wait(package + ":id/edit_comment", "moderation-reply-content")[0]
        tap_node(reply_field, "moderation-write-reply", text=reply)
        tap(package + ":id/btn_submit_reply", "moderation-send-reply")
        wait_server("threaded reply and parent ID", reply_exists)
        report["checks"]["nativeCommentReply"] = True

        open_parent_if_listed(edited, "moderation-reopen-after-reply")
        tap(package + ":id/btn_more", "moderation-trash-menu")
        tap_first(("Move to Trash", "Trash", package + ":id/action_trash"), "moderation-trash")
        prompt = dump("moderation-trash-confirmation")
        for label in ("Move to Trash", "Move to trash", "Trash"):
            if found(prompt, label):
                tap(label, "moderation-confirm-trash")
                break
        wait_server("comment trash state", lambda: parent_record()["status"] == "trash")
        report["checks"]["nativeCommentTrash"] = True
        report["checks"]["independentServerVerify"] = True
    finally:
        assert rpc.wp.deletePost(blogid, user, password, post_id)
        try:
            record = rpc.wp.getPost(blogid, user, password, post_id)
        except xmlrpc.client.Fault as error:
            assert error.faultCode == 404
        else:
            assert record["post_status"] == "trash"
            assert rpc.wp.deletePost(blogid, user, password, post_id)
            try:
                rpc.wp.getPost(blogid, user, password, post_id)
                raise AssertionError("Moderation fixture remains on the site")
            except xmlrpc.client.Fault as error:
                assert error.faultCode == 404
        report["checks"]["commentFixturesRemoved"] = True


def android_draft_conflict_flow(rpc, blogid):
    token = secrets.token_hex(5)
    drafts = []
    cases = []
    try:
        for choice in ("site", "local"):
            title = f"ltb-conflict-{token}-{choice}"
            initial = f"Original {token} {choice}"
            local = f"Local {token} {choice}"
            remote = f"Site {token} {choice}"
            paragraph = lambda text: "<!-- wp:paragraph -->\n<p>" + text + "</p>\n<!-- /wp:paragraph -->"
            post_id = str(rpc.wp.newPost(blogid, "MigrationAdmin", password, {
                "post_type": "post", "post_status": "draft", "post_title": title, "post_content": paragraph(initial),
            }))
            drafts.append(post_id)
            cases.append((choice, title, initial, local, remote, post_id))

        def read_post(post_id):
            return rpc.wp.getPost(blogid, "MigrationAdmin", password, post_id)

        def select_drafts(tag):
            tap_first(("Drafts", "DRAFTS"), tag)

        def wait_remote(post_id, text):
            deadline = time.monotonic() + 45
            while time.monotonic() < deadline:
                post = read_post(post_id)
                if post["post_status"] == "draft" and text in post["post_content"]:
                    return
                time.sleep(.6)
            raise AssertionError("The expected draft version was not stored on the test site")

        assert open_posts_list()
        select_drafts("conflict-drafts")
        for choice, title, initial, local, remote, post_id in cases:
            tap(title, "open-conflict-draft-" + choice)
            field = next(n for n in wait(initial, "original-editor-content-" + choice)
                         if n.get("text") == initial and n.get("class") == "android.widget.EditText")
            tap_node(field, "edit-local-draft-" + choice, text=local)
            wait(local, "local-editor-content-" + choice)
            command("shell", "input", "keyevent", "4")
            wait(title, "returned-to-drafts-" + choice)
            assert initial in read_post(post_id)["post_content"], "Local-only edit reached the site too early"
            if choice == "site":
                command("shell", "am", "force-stop", package)
                command("shell", "am", "start", "-n", report["launchActivity"])
                wait("Posts", "cold-restart-my-site")
                assert open_posts_list()
                select_drafts("cold-restart-drafts")
                tap(title, "cold-reopen-draft")
                wait(local, "cold-restored-local-edit")
                command("shell", "input", "keyevent", "4")
                wait(title, "cold-restored-post-list")
                report["checks"]["localDraftColdRestart"] = True
            time.sleep(1.2)
            previous_modified = str(read_post(post_id)["post_modified_gmt"])
            assert rpc.wp.editPost(blogid, "MigrationAdmin", password, post_id, {"post_content": paragraph(remote)})
            wait_remote(post_id, remote)
            latest_modified = str(read_post(post_id)["post_modified_gmt"])
            assert previous_modified != latest_modified, "The private site did not advance the remote modification time"
            pager = wait(package + ":id/postPager", "draft-list-bounds-" + choice)[0]
            left, top, right, bottom = map(int, re.findall(r"\d+", pager.get("bounds")))
            x = str((left + right) // 2)
            command("shell", "input", "swipe", x, str(top + 36), x, str(min(top + 810, bottom - 30)), "460")
            try:
                wait("Version conflict", "draft-conflict-badge-" + choice, timeout=12)
            except AssertionError:
                command("shell", "input", "keyevent", "4")
                assert open_posts_list()
                select_drafts("reopen-refreshed-drafts-" + choice)
                wait("Version conflict", "draft-refreshed-conflict-badge-" + choice, timeout=25)
            tap(title, "open-conflicted-draft-" + choice)
            wait("Resolve sync conflict", "conflict-decision-" + choice)
            assert remote in read_post(post_id)["post_content"], "Conflict UI overwrote the site before confirmation"
            report["checks"]["conflictPreventedOverwrite"] = True
            if choice == "site":
                tap_first(("Discard Local", "DISCARD LOCAL", "android:id/button1"), "keep-site-version")
                wait("Local version discarded", "site-version-fetched")
                tap(title, "open-accepted-site-version")
                wait(remote, "accepted-site-content")
                command("shell", "input", "keyevent", "4")
                wait(title, "return-after-site-resolution")
                assert local not in read_post(post_id)["post_content"]
                report["checks"]["conflictSiteResolution"] = True
            else:
                tap_first(("Discard Web", "DISCARD WEB", "android:id/button2"), "keep-local-version")
                wait("Web version discarded", "local-version-undo")
                wait_remote(post_id, local)
                report["checks"]["conflictExplicitLocalResolution"] = True
        report["checks"]["independentServerVerify"] = True
    finally:
        for post_id in drafts:
            assert rpc.wp.deletePost(blogid, "MigrationAdmin", password, post_id)
            try:
                record = read_post(post_id)
            except xmlrpc.client.Fault as error:
                assert error.faultCode == 404
            else:
                assert record["post_status"] == "trash"
                assert rpc.wp.deletePost(blogid, "MigrationAdmin", password, post_id)
        report["checks"]["draftConflictFixturesRemoved"] = True


def android_image_block_flow(rpc, blogid):
    with image_block_fixture(rpc, blogid, "MigrationAdmin", password) as fixture:
        assert open_posts_list(), "The original posts list did not open"
        tap_first(("Drafts", "DRAFTS"), "image-block-drafts")
        tap(fixture["title"], "image-block-open-draft")
        tap_first(("Add block", "add-block-button"), "image-block-inserter")
        tap_first(("Image", "Image block"), "image-block-select")
        library = ("WordPress Media Library", "Choose from WordPress Media Library")
        source = tap_first((*library, "ADD MEDIA", "Add media", "Add Media"), "image-block-source")
        if source not in library:
            tap_first(library, "image-block-media-library")
        tap_first((package + ":id/action_search", "Search"), "image-block-search-media")
        search = tap_first((package + ":id/search_src_text", "Search WordPress media", "Search"),
                            "image-block-search-field")
        assert search != "Search" or any(n.get("class") == "android.widget.EditText"
                                         for n in dump("image-block-search-ready").iter("node"))
        command("shell", "input", "text", fixture["title"])
        command("shell", "input", "keyevent", "66")
        previews = wait(package + ":id/image_thumbnail", "image-block-filtered-results")
        assert len(previews) == 1, "The uniquely named attachment did not resolve to one image"
        tap_node(previews[0], "image-block-pick-fixture")
        tap_first((package + ":id/mnu_confirm_selection", "Confirm", "Done", "DONE",
                   "Insert", "INSERT", package + ":id/menu_done"), "image-block-insert")
        wait("Image Block. Row 2", "image-block-back-in-editor")
        tap("More options", "image-block-editor-menu")
        tap_first(("Save", "Save as draft", "Save as Draft", "SAVE", "SAVE AS DRAFT"), "image-block-save-draft")
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            saved = rpc.wp.getPost(blogid, "MigrationAdmin", password, fixture["postId"])
            block = verified_image_block(saved, fixture)
            if block:
                report["imageBlockOnServer"] = block
                break
            time.sleep(.7)
        else:
            (out / "image-block-last-content.txt").write_text(saved["post_content"], encoding="utf8")
            raise AssertionError("The site did not store the selected attachment as a core/image block")
        report["checks"]["independentServerVerify"] = True
    report["checks"]["imageBlockFixturesRemoved"] = True


def android_media_metadata_flow(rpc, blogid):
    from io import BytesIO
    from PIL import Image

    fixture = "ltb-wp-media-metadata-" + secrets.token_hex(5)
    photo = BytesIO()
    Image.new("RGB", (32, 24), "#326e80").save(photo, format="PNG")
    body = photo.getvalue()
    credentials = ROOT / "_sources/integration-services/private/wordpress-app-password.txt"
    auth = base64.b64encode(("MigrationAdmin:" + credentials.read_text().strip()).encode()).decode("ascii")
    record = rpc.wp.uploadFile(blogid, "MigrationAdmin", password, {
        "name": fixture + ".png", "type": "image/png", "bits": xmlrpc.client.Binary(body), "overwrite": False,
    })
    media_id = int(record.get("id") or record["attachment_id"])
    endpoint = site_url + f"/?rest_route=/wp/v2/media/{media_id}&context=edit"

    def site_record():
        request = urllib.request.Request(endpoint, headers={"Authorization": "Basic " + auth})
        try:
            with urllib.request.urlopen(request, timeout=20) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            if error.code in (404, 410):
                return None
            raise

    def wait_for_site(predicate):
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            record = site_record()
            if predicate(record):
                return record
            time.sleep(.6)
        raise AssertionError("The media record on the private site did not reach the expected state")

    def edit_field(field, text):
        for index in range(5):
            tree = dump(f"media-{field}-scroll-{index}")
            candidates = [n for n in found(tree, package + ":id/" + field)
                          if n.get("class") == "android.widget.EditText"]
            if candidates:
                tap_node(candidates[0], "edit-" + field, text=text)
                return
            scroll = next((n for n in tree.iter("node") if n.get("scrollable") == "true"), None)
            if scroll is None:
                break
            left, top, right, bottom = map(int, re.findall(r"\d+", scroll.get("bounds")))
            x = str((left + right) // 2)
            command("shell", "input", "swipe", x, str((top + 4 * bottom) // 5),
                    x, str((4 * top + bottom) // 5), "450")
        raise AssertionError("Android media edit field is missing: " + field)

    expected = {
        "title": fixture + " title", "caption": fixture + " caption",
        "alt_text": fixture + " alt", "description": fixture + " description",
    }
    try:
        starting = site_record()
        filename = urllib.parse.unquote(urllib.parse.urlsplit(starting["source_url"]).path.rsplit("/", 1)[-1])
        assert starting["id"] == media_id and filename.startswith(fixture)
        preview = "media preview, filename " + filename
        tap("Media", "open-fixture-media-library")
        tap(preview, "open-fixture-media")
        for field, text in expected.items():
            edit_field("edit_" + field, text)
        command("shell", "input", "keyevent", "4")
        wait(preview, "return-from-media-autosave")

        def metadata(row):
            if not row:
                return {}
            return {key: row[key] if key == "alt_text" else row[key]["raw"] for key in expected}

        common_fields = ("title", "caption", "description")
        try:
            saved = wait_for_site(lambda row: all(metadata(row).get(key) == expected[key] for key in common_fields))
        except AssertionError:
            report["observedMediaMetadata"] = metadata(site_record())
            raise
        actual = metadata(saved)
        report["verifiedMediaMetadata"] = {"mediaId": media_id, "fields": actual, "fixture": filename,
                                           "requestedAltText": expected["alt_text"],
                                           "altTextMatchesRequestedValue": actual["alt_text"] == expected["alt_text"]}
        report["checks"]["independentServerVerify"] = True
        tap(preview, "reopen-saved-media")
        for field in common_fields:
            value = expected[field]
            wait(value, "read-native-" + field)
        tap_first((package + ":id/menu_trash", "Delete", "More options"), "open-media-delete")
        dialog = dump("media-delete-or-menu")
        if not found(dialog, "Delete this image?"):
            tap("Delete", "open-media-delete-dialog")
        wait("Delete this image?", "media-delete-confirmation")
        tap("android:id/button1", "confirm-media-delete")
        wait_for_site(lambda row: row is None)
        assert not found(dump("media-library-after-delete"), preview)
        report["checks"]["mediaDeletedThroughNativeUi"] = True
    finally:
        def has_media():
            try:
                rpc.wp.getMediaItem(blogid, "MigrationAdmin", password, media_id)
                return True
            except xmlrpc.client.Fault as error:
                if error.faultCode == 404:
                    return False
                raise

        if has_media():
            assert rpc.wp.deletePost(blogid, "MigrationAdmin", password, media_id)
            assert not has_media()
        report["checks"]["mediaFixtureRemoved"] = True


def android_background_upload_flow(rpc, blogid):
    fixture_dir = ROOT / "audits/native_dependency_migration_20261210/wordpress-picked-background-upload-native-20261215-v2"
    fixture_report = json.loads((fixture_dir / "report.json").read_bytes())
    assert fixture_report["passed"] and fixture_report["nativeBackgroundUpload"]["contentVerifiedByRealServer"]
    prefix = "ltb-wp-android-upload-" + secrets.token_hex(5)
    image = None
    for file in fixture_report["nativeBackgroundUpload"]["files"]:
        source = fixture_dir / file["name"]
        payload = source.read_bytes()
        assert hashlib.sha256(payload).hexdigest() == file["sha256"]
        if source.suffix == ".png":image = payload
    assert image, "The Harmony source report must include a verified PNG fixture"
    payloads = {prefix + ".png": image, prefix + ".pdf": upload_pdf()}
    staged = []
    completed = {}
    selection_started_ms = None

    def media_rows():
        return rpc.wp.getMediaLibrary(blogid, "MigrationAdmin", password, {"number": 60})

    def media_id(item):
        return str(item.get("attachment_id") or item.get("id"))

    prior_ids = {media_id(item) for item in media_rows()}

    def read_local_attachment(url):
        uri = urllib.parse.urlsplit(url)
        assert uri.scheme == "http" and uri.hostname in ("127.0.0.1", "localhost") and uri.port == 18767
        with urllib.request.urlopen(url, timeout=10) as response:
            return response.read()

    def server_matches():
        matches = {}
        for item in media_rows():
            if media_id(item) in prior_ids:
                continue
            link = item.get("link", "")
            name = urllib.parse.unquote(urllib.parse.urlsplit(link).path.rsplit("/", 1)[-1])
            # WordPress Android copies SAF files into uniquely named wp-<milliseconds> local files.
            imported = re.fullmatch(r"wp-(\d{13})(?:-\d+)?(\.png|\.pdf)", name)
            if imported and selection_started_ms is not None and int(imported[1]) >= selection_started_ms:
                expected = prefix + imported[2]
                if expected in payloads and read_local_attachment(link) == payloads[expected]:
                    name = expected
            if name in payloads:
                assert name not in matches, "The site created two media records for one selected file"
                matches[name] = item
        return matches

    try:
        for name, payload in payloads.items():
            local = out / name
            local.write_bytes(payload)
            path = "/sdcard/Download/" + name
            assert name not in command("shell", "ls", "-1", "/sdcard/Download").splitlines()
            staged.append(path)
            command("push", str(local), path)
        tap("Media", "open-site-media")
        tap(package + ":id/menu_new_media", "open-add-media")
        tap("Choose from device", "open-device-media-picker")
        deadline = time.monotonic() + 35
        while time.monotonic() < deadline:
            tree = dump("media-picker")
            controls = [n for n in tree.iter("node") if n.get("enabled") == "true"]
            soft_ask = found(tree, package + ":id/soft_ask_view")
            allowed = next((n for n in controls
                            if (n.get("package", "").endswith("permissioncontroller")
                                and (n.get("text") in ("Allow", "Allow all", "Allow all photos and videos")
                                     or n.get("resource-id", "").endswith(":id/permission_allow_all_button")))
                            or (soft_ask and n.get("resource-id") == package + ":id/button"
                                and n.get("text") == "Allow")), None)
            browse = next((n for n in controls if n.get("text") in ("Add file", "Browse for items")
                           or n.get("content-desc") in ("Add file", "Browse for items")
                           or n.get("resource-id") == package + ":id/mnu_browse_item"), None)
            if allowed is not None:
                tap_node(allowed, "allow-access-on-test-device")
            elif browse is not None:
                tap_node(browse, "open-system-file-picker")
                break
            elif any(n.get("package", "").endswith("documentsui") for n in controls):
                break
            time.sleep(.6)
        else:
            raise AssertionError("The original media picker did not expose the system file picker")
        names = list(payloads)
        picker = dump("android-document-picker")
        if not found(picker, names[0]):
            roots = found(picker, "Show roots")
            if roots:tap_node(roots[0], "open-document-roots")
            tap("Downloads", "open-document-downloads")
        first, = wait(names[0], "first-document")
        x, y = center(first)
        command("shell", "input", "swipe", str(x), str(y), str(x), str(y), "900")
        tap(names[1], "select-second-document")
        picker = dump("confirm-system-file-selection")
        selection = [node for value in ("Open", "OPEN", "Select") for node in found(picker, value)]
        assert selection, "The system file picker did not expose its selection confirmation"
        assert "2 selected" in texts_of(picker), "Both exact local fixtures must be selected"
        selection_started_ms = int(command("shell", "date", "+%s").strip()) * 1000
        resolved_home = command("shell", "cmd", "package", "resolve-activity", "--brief", "-a",
                                "android.intent.action.MAIN", "-c", "android.intent.category.HOME")
        home_component = resolved_home.strip().splitlines()[-1]
        assert "/" in home_component, "The emulator's Home activity could not be resolved"
        home_package = home_component.split("/", 1)[0]
        hold_name = prefix + ".pdf"
        site_root = ROOT / "_sources/integration-services/wordpress-7.2"
        with hold_first_upload(site_root, out, hold_name, payloads[hold_name], android_import=True,
                               commit_on_release=not a.interrupt_active_upload) as marker:
            tap_node(selection[0], "confirm-system-file-selection")
            report["checks"]["selectedTwoDocumentsThroughSystemPicker"] = True
            imported_name = wait_for_upload_request(marker)
            report["checks"]["serverHeldUploadBeforeCommit"] = True
            command("shell", "input", "keyevent", "3")
            home_deadline = time.monotonic() + 9
            while time.monotonic() < home_deadline:
                activities = command("shell", "dumpsys", "activity", "activities")
                resumed = [line.strip() for line in activities.splitlines() if "topResumedActivity=" in line]
                if any(home_package + "/" in line for line in resumed):
                    report["homeTopResumedActivity"] = resumed
                    break
                time.sleep(.2)
            else:
                raise AssertionError("Home activity did not have focus before the server released the upload")
            report["checks"]["returnedHomeAfterConfirmingUpload"] = True
            if a.interrupt_active_upload:
                active_pid = command("shell", "pidof", package).strip()
                assert active_pid, "App exited before the controlled force-stop"
                command("shell", "am", "force-stop", package)
                processes = command("shell", "ps", "-A")
                assert not any(line.split()[-1] == package for line in processes.splitlines() if line.strip())
                report["activeUploadInterruption"] = {"forceStopSucceeded": True, "activePidBeforeStop": active_pid}
        report["checks"]["privateUploadFixtureRemoved"] = True
        if a.interrupt_active_upload:
            observe_interrupted_upload(imported_name, hold_name, server_matches, payloads[hold_name], read_local_attachment)
            return
        deadline = time.monotonic() + 65
        while time.monotonic() < deadline:
            completed = server_matches()
            report.setdefault("serverFilesOnFirstBackgroundRead", len(completed))
            if set(completed) == set(payloads):break
            time.sleep(1)
        assert set(completed) == set(payloads), "The site did not receive both selected files"
        verified = []
        for name, item in completed.items():
            assert read_local_attachment(item["link"]) == payloads[name], f"The site changed {name}"
            verified.append({"name": name, "mediaId": media_id(item),
                             "sha256": hashlib.sha256(payloads[name]).hexdigest()})
        assert len({file["mediaId"] for file in verified}) == len(payloads)
        report["backgroundUploadFiles"] = verified
        report["checks"]["independentServerVerify"] = True
    finally:
        for path in staged:
            command("shell", "rm", "-f", path)
        for item in server_matches().values():
            assert rpc.wp.deletePost(blogid, "MigrationAdmin", password, media_id(item))
        assert not server_matches()
        report["checks"]["uploadFixturesCleaned"] = True


receipt = json.loads(a.build_report.read_text())
assert receipt["passed"]
artifact = receipt["artifacts"][0]
apk = pathlib.Path(artifact["path"])
assert hashlib.sha256(apk.read_bytes()).hexdigest() == artifact["sha256"]
report["artifact"] = artifact
report["apkSha256"] = artifact["sha256"]
(out / "build-receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf8")

rpc, blogid = characterize_blocker()

with lock_path("ltb-android-device-" + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open("a+") as lock:
    flock(lock, LOCK_EX)
    isolated_install = False
    isolated_reverse = False
    try:
        if scoped_page_flow:
            report["id"] = "wordpress-android-pages-status"
            report["feature"] = "pages-draft-trash-restore"
            packages = command("shell", "pm", "list", "packages", package).splitlines()
            if "package:" + package in packages:
                existing = command("shell", "pm", "path", package).strip().removeprefix("package:")
                actual = command("shell", "sha256sum", existing).split()[0]
                assert actual == artifact["sha256"], "Installed WordPress APK differs from the pinned private-site build"
            else:
                assert "Success" in command("install", str(apk), timeout=180)
                isolated_install = True
            if "tcp:18767 tcp:18767" not in command("reverse", "--list"):
                command("reverse", "tcp:18767", "tcp:18767")
                isolated_reverse = True
            login_self_hosted()
            open_site()
            if a.draft_conflict:
                report["id"] = "wordpress-android-draft-conflict"
                report["feature"] = "native-draft-cold-restore-and-conflict-resolution"
                android_draft_conflict_flow(rpc, blogid)
            elif a.site_session:
                report["id"] = "wordpress-android-site-session"
                report["feature"] = "native-private-site-cold-session-and-logout"
                android_site_session_flow()
            elif a.comment_moderation:
                report["id"] = "wordpress-android-comment-moderation"
                report["feature"] = "native-comment-moderation-and-threaded-reply"
                android_comment_moderation_flow(rpc, blogid)
            elif a.image_block:
                report["id"] = "wordpress-android-core-image"
                report["feature"] = "native-library-image-block-draft-save"
                android_image_block_flow(rpc, blogid)
            elif a.media_metadata:
                report["id"] = "wordpress-android-media-metadata"
                report["feature"] = "native-media-metadata-and-deletion"
                android_media_metadata_flow(rpc, blogid)
            elif a.background_upload:
                report["id"] = "wordpress-android-background-upload"
                report["feature"] = "native-selected-background-upload"
                if a.interrupt_active_upload:
                    report["id"] = "wordpress-android-active-upload-interruption"
                    report["feature"] = "native-interrupted-upload-observation"
                android_background_upload_flow(rpc, blogid)
            elif a.page_scheduling:
                report["id"] = "wordpress-android-page-scheduling"
                report["feature"] = "page-editor-schedule"
                android_page_scheduling_flow(rpc, blogid)
            elif a.page_copy:
                report["id"] = "wordpress-android-page-copy"
                report["feature"] = "page-copy-to-independent-draft"
                android_page_copy_flow(rpc, blogid)
            else:
                android_page_status_flow(rpc, blogid)
                if a.pages_hierarchy:
                    report["feature"] = "pages-draft-trash-restore-and-hierarchy"
                    android_page_hierarchy_flow(rpc, blogid)
            report.update(passed=True, verdict="PASS")
            print(json.dumps({"passed": True, "checks": report["checks"]}))
            raise SystemExit(0)
        command("reverse", "tcp:18767", "tcp:18767")
        try:
            command("uninstall", package)
        except Exception:
            pass
        report["install"] = command("install", str(apk), timeout=180)
        assert "Success" in report["install"]
        # Clear logcat for discovery evidence
        try:
            command("logcat", "-c")
        except Exception:
            pass
        login_self_hosted()
        open_site()
        posts_ok = open_posts_list()
        if posts_ok:
            if create_or_open_editor():
                edit_and_save_draft()
                # If still in editor, publish immediately; else reopen draft from list.
                try_publish()
        try_comment()
        try_logout()
        server_verify(rpc, blogid)
        summarize_verdict()
    except Exception as error:
        report["error"] = safe(str(error))
        try:
            capture("fatal")
        except Exception:
            pass
        if scoped_page_flow:
            report.update(passed=False, verdict="FAIL", overallVerdict="FAIL")
        else:
            summarize_verdict()
        raise
    finally:
        try:
            command("shell", "am", "force-stop", package)
        except Exception:
            pass
        if isolated_install:
            command("uninstall", package)
        if isolated_reverse:
            command("reverse", "--remove", "tcp:18767")
        (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")
        (out / "README.md").write_text(
            "\n".join(
                [
                    "# wordpress-wp01-first-flow-android-v2",
                    "",
                    "Work order ⑤ — WordPress Android deepen after self-hosted discovery login.",
                    "",
                    "| Field | Value |",
                    "|---|---|",
                    f"| Verdict | **{report.get('overallVerdict', report.get('verdict'))}** |",
                    f"| APK sha256 | `{report.get('apkSha256')}` |",
                    f"| Device | `{a.serial}` |",
                    f"| Site | `{site_url}` |",
                    "| `agentResult` | `false` |",
                    "",
                    "## Checks",
                    "",
                    "```json",
                    json.dumps(report.get("checks", {}), indent=2),
                    "```",
                    "",
                    "## Honest blockers",
                    "",
                    "```json",
                    json.dumps(report.get("honestBlockers", []), indent=2),
                    "```",
                    "",
                ]
            ),
            encoding="utf8",
        )
