"""WP-01 first complete flow (Harmony primary) against the private WordPress site.

docs/full-migration-status-20261214.md §3 ⑤ / §4 WordPress「第一条回归」
Login → site switch if multi → edit post/page → insert image → background/save →
force-stop reopen → conflict → publish → comment → logout. Independent XML-RPC verify.
Jetpack/WP.com recorded as honest blocked (no fake).
"""
from __future__ import annotations

import argparse
import base64
from datetime import datetime, timezone
import hashlib
import json
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
import xmlrpc.client

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path  # noqa: E402
from ltb_paths import hdc_bin  # noqa: E402

p = argparse.ArgumentParser()
p.add_argument("--project", type=pathlib.Path, required=True)
p.add_argument("--evidence", type=pathlib.Path, required=True)
p.add_argument("--serial", default="127.0.0.1:15555")
p.add_argument("--pages-status-only", action="store_true")
p.add_argument("--pages-hierarchy", action="store_true")
p.add_argument("--page-scheduling", action="store_true")
p.add_argument("--page-copy", action="store_true")
a = p.parse_args()

out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
project = a.project.resolve()
bundle = "org.wordpress.harmony.baseline"
binary = str(hdc_bin())
password = (ROOT / "_sources/integration-services/private/wordpress-admin-password.txt").read_text().strip()
redactions = [password]
site_url = "http://127.0.0.1:18767/blog"
rpc = xmlrpc.client.ServerProxy(site_url + "/xmlrpc.php")

report = {
    "id": "wordpress-wp01-first-flow-v1",
    "schemaVersion": 1,
    "passed": False,
    "verdict": "FAIL",
    "agentResult": False,
    "fullClientParity": False,
    "taskBindingsChanged": False,
    "platform": "harmony",
    "feature": "wp01-first-complete-flow",
    "serial": a.serial,
    "plan": "docs/full-migration-status-20261214.md §3 ⑤ / §4 WordPress first regression",
    "androidRef": "23.6",
    "androidCommit": "08547658c58afeb4f0db8da183c8ef9928ed6b41",
    "variant": "wordpressVanillaDebug",
    "site": site_url,
    "steps": [],
    "checks": {},
    "honestBlockers": [],
    "notClaimed": [],
}


def safe(text: str) -> str:
    for secret in redactions:
        text = text.replace(secret, "[redacted]")
    return text


def command(*values):
    args = [binary, "-t", a.serial, *values] if values[0] != "shell" else [binary, "-t", a.serial, "shell", shlex.join(values[1:])]
    r = subprocess.run(args, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=90)
    if r.returncode or "[Fail]" in r.stdout:
        raise RuntimeError(safe(r.stdout + r.stderr))
    return r.stdout


def rows(node):
    yield node.get("attributes", {})
    for child in node.get("children", []):
        yield from rows(child)


def dump(name, attempts=5):
    for _ in range(attempts):
        result = command("shell", "uitest", "dumpLayout")
        remote = re.search(r"/data/\S+\.json", result)
        if remote:
            break
        time.sleep(1)
    assert remote, "No UI hierarchy"
    raw = command("shell", "cat", remote.group())
    (out / (name + ".json")).write_text(safe(raw), encoding="utf8")
    return list(rows(json.loads(raw)))


def wait(value, name, timeout=60):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        found = [
            r
            for r in tree
            if (r.get("id") == value or r.get("text") == value) and r.get("visible") == "true" and r.get("enabled") != "false"
        ]
        if found:
            return found
        target = next((r for r in tree if r.get("id") == value or r.get("text") == value), None)
        scroll = next((r for r in tree if r.get("type") == "Scroll" and r.get("visible") == "true"), None)
        if target and scroll:
            bounds = list(map(int, re.findall(r"-?\d+", scroll.get("bounds", ""))))
            original = list(map(int, re.findall(r"-?\d+", target.get("origBounds", ""))))
            if len(bounds) == 4 and len(original) == 4:
                x1, y1, x2, y2 = bounds
                up = original[1] >= y1
                command(
                    "shell",
                    "uitest",
                    "uiInput",
                    "swipe",
                    str(x1 + 12),
                    str(y2 - 120 if up else y1 + 120),
                    str(x1 + 12),
                    str(y1 + 120 if up else y2 - 120),
                    "600",
                )
        elif scroll and not target and (
            value.startswith(("comment-", "media-", "edit-post-", "page-trash-", "page-restore-", "page-parent-",
                              "publish-schedule-", "page-copy-", "edit-local-page-", "delete-local-page-"))
            or value in ["save-draft", "publish", "post-publish-time", "insert-media", "Pages", "New page"]
        ):
            bounds = list(map(int, re.findall(r"-?\d+", scroll.get("bounds", ""))))
            if len(bounds) == 4:
                x1, y1, x2, y2 = bounds
                command("shell", "uitest", "uiInput", "swipe", str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), "600")
        time.sleep(0.7)
    raise AssertionError("Timed out: " + value)


def tap(value, name, text=None):
    found = wait(value, name + "-before")
    if len(found) > 1:

        def dialogs(node):
            if node.get("attributes", {}).get("type") == "AlertDialog":
                yield node
            for child in node.get("children", []):
                yield from dialogs(child)

        dialog = list(dialogs(json.loads((out / (name + "-before.json")).read_text(encoding="utf8"))))
        if len(dialog) == 1:
            found = [r for r in rows(dialog[0]) if (r.get("text") == value or r.get("id") == value) and r.get("visible") == "true"]
        if len(found) > 1:
            # Gutenberg can expose the same paragraph text on nested nodes; prefer largest hit target.
            def area(r):
                b = list(map(int, re.findall(r"-?\d+", r.get("bounds", ""))))
                return (b[2] - b[0]) * (b[3] - b[1]) if len(b) == 4 else 0

            found = [max(found, key=area)]
    assert len(found) == 1, (value, len(found))
    r = found[0]
    x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", r["bounds"]))
    assert x2 > x1 and y2 > y1
    command("shell", "uitest", "uiInput", "click", str((x1 + x2) // 2), str((y1 + y2) // 2))
    if text is not None:
        command("shell", "uitest", "uiInput", "keyEvent", "2072", "2017")
        command("shell", "uitest", "uiInput", "keyEvent", "2055")
        for chunk in re.split(r"([<>])", text) if ("<" in text or ">" in text) else [text]:
            if chunk in ["<", ">"]:
                command("shell", "uitest", "uiInput", "keyEvent", "2047", "2043" if chunk == "<" else "2044")
            elif chunk:
                command("shell", "uitest", "uiInput", "text", chunk)
            time.sleep(0.12)
        time.sleep(0.5)
        keyboard = dump(name + "-keyboard")
        if any(item.get("id") == "KeyboardCanvas" and item.get("visible") == "true" for item in keyboard):
            command("shell", "uitest", "uiInput", "keyEvent", "2")
            time.sleep(0.5)
            keyboard = []
        for item in keyboard:
            if item.get("type") == "Scroll":
                bounds = list(map(int, re.findall(r"-?\d+", item.get("bounds", ""))))
                original = list(map(int, re.findall(r"-?\d+", item.get("origBounds", ""))))
                if len(bounds) == 4 and len(original) == 4 and original[3] - bounds[3] > 300:
                    command("shell", "uitest", "uiInput", "keyEvent", "2")
                    break
    report["steps"].append({"name": name, "id": value, "bounds": r["bounds"], "realUi": True, "input": text is not None})
    time.sleep(0.5)


def capture(name):
    command("shell", "uitest", "screenCap", "-p", "/data/local/tmp/wordpress-wp01.png")
    command("file", "recv", "/data/local/tmp/wordpress-wp01.png", str(out / (name + ".png")))


def start():
    command("shell", "aa", "force-stop", bundle)
    command("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        time.sleep(1)
        tree = dump("startup-ready", attempts=20)
        if not any(r.get("type") in ["Progress", "LoadingProgress"] and r.get("visible") == "true" for r in tree) and any(
            r.get("id") in ["posts", "login"] and r.get("enabled") != "false" for r in tree
        ):
            return
    raise AssertionError("Client startup did not settle")


def probe_jetpack():
    try:
        urllib.request.urlopen(site_url + "/index.php?rest_route=/jetpack/v4/connection", timeout=15)
        report["jetpackConnection"] = {"status": "present"}
    except urllib.error.HTTPError as error:
        report["jetpackConnection"] = {"status": error.code, "blockedWithoutPluginOrWpCom": error.code in (404, 401, 403)}
    except Exception as error:
        report["jetpackConnection"] = {"error": safe(str(error)), "blockedWithoutPluginOrWpCom": True}


def page_status_flow(site, page_id):
    status_id = "post-status-" + page_id
    trash_id = "page-trash-" + page_id

    def page_status(expected, name):
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            tree = dump(name)
            if any(row.get("id") == status_id and row.get("text") == expected and row.get("visible") == "true"
                   for row in tree):
                return
            error = next((row.get("text") for row in tree if row.get("id") == "error"), None)
            if error:
                raise AssertionError(error)
            time.sleep(1)
        raise AssertionError("Timed out waiting for the page to appear as " + expected)

    tap(trash_id, "draft-trash-open")
    tap("Cancel", "draft-trash-cancel")
    assert rpc.wp.getPost(site, "MigrationAdmin", password, page_id)["post_status"] == "draft"
    tap(trash_id, "draft-trash-reopen")
    tap("Move to Trash", "draft-trash-confirm")
    tap("page-status-filter", "page-status-trash-open")
    tap("Trash", "page-status-trash-select")
    page_status("trash", "trashed-page-visible")
    assert rpc.wp.getPost(site, "MigrationAdmin", password, page_id)["post_status"] == "trash"
    report["checks"]["pageTrashConfirmedAndServerVerified"] = True
    tap("page-restore-" + page_id, "page-move-to-draft")
    page_status("draft", "restored-page-visible")
    assert rpc.wp.getPost(site, "MigrationAdmin", password, page_id)["post_status"] == "draft"
    report["checks"]["pageRestoredToDraftAndServerVerified"] = True
    tap(trash_id, "restored-page-trash-open")
    tap("Move to Trash", "restored-page-trash-confirm")
    tap("page-status-filter", "restored-page-status-trash-open")
    tap("Trash", "restored-page-status-trash-select")
    page_status("trash", "restored-page-trashed")
    tap(trash_id, "temporary-page-delete-open")
    tap("Delete permanently", "temporary-page-delete-confirm")
    deadline = time.monotonic() + 45
    while time.monotonic() < deadline:
        try:
            rpc.wp.getPost(site, "MigrationAdmin", password, page_id)
        except xmlrpc.client.Fault as error:
            assert error.faultCode == 404, error
            report["checks"]["temporaryPagePermanentDeletionVerified"] = True
            return
        time.sleep(1)
    raise AssertionError("Temporary test page still exists after confirmed removal")


def page_hierarchy_flow(site):
    prefix = "WP hierarchy " + str(time.time_ns())
    ids = []
    try:
        for name in ("parent", "child"):
            ids.append(str(rpc.wp.newPost(site, "MigrationAdmin", password, {
                "post_type": "page", "post_status": "publish", "post_title": prefix + " " + name,
            })))
        parent, child = ids
        tap("page-status-filter", "page-hierarchy-published-open")
        tap("Published", "page-hierarchy-published-select")
        tap("page-parent-" + child, "page-hierarchy-open-child")
        tap("page-parent-search", "page-hierarchy-search-parent", prefix)
        tap("page-parent-search-submit", "page-hierarchy-search-submit")
        tap("page-parent-choice-" + parent, "page-hierarchy-select-parent")
        tap("page-parent-save", "page-hierarchy-save")
        wait("page-status-filter", "page-hierarchy-list-restored")
        tree = dump("page-hierarchy-nested-list")
        ordered = [row.get("id") for row in tree]
        assert ordered.index("post-title-" + parent) < ordered.index("post-title-" + child)
        assert str(rpc.wp.getPost(site, "MigrationAdmin", password, child)["post_parent"]) == parent
        report["checks"]["publishedPageParentAndListOrderVerified"] = True
        tap("page-parent-" + parent, "page-hierarchy-open-parent")
        assert not any(row.get("id") == "page-parent-choice-" + child for row in dump("page-hierarchy-child-excluded"))
        report["checks"]["publishedPageChildExcludedFromParentChoices"] = True
        tap("page-back", "page-hierarchy-back-to-list")
        tap("page-parent-" + child, "page-hierarchy-open-existing")
        tap("page-parent-choice-0", "page-hierarchy-select-top-level")
        tap("page-parent-save", "page-hierarchy-save-top-level")
        wait("page-status-filter", "page-hierarchy-top-level-list")
        assert str(rpc.wp.getPost(site, "MigrationAdmin", password, child)["post_parent"]) == "0"
        report["checks"]["publishedPageClearedParentOnServer"] = True
    finally:
        for page_id in reversed(ids):
            for _ in range(2):
                try:
                    rpc.wp.deletePost(site, "MigrationAdmin", password, page_id)
                except xmlrpc.client.Fault as error:
                    if error.faultCode != 404:
                        report["pageHierarchyFixtureCleanupError"] = str(error)
                    break


def page_scheduling_flow(site, page_id):
    def read_page():
        return rpc.wp.getPost(site, "MigrationAdmin", password, page_id)

    def scheduled_on_site():
        target = read_page()
        rows = rpc.wp.getPosts(site, "MigrationAdmin", password, {
            "post_type": "page", "post_status": "future", "s": target["post_title"], "number": 20,
        })
        return any(row["post_id"] == page_id for row in rows)

    tap("edit-post-" + page_id, "schedule-open-draft")
    tap("publish-schedule-open", "schedule-cancel-open")
    wait("publish-schedule-selection", "schedule-cancel-date-visible")
    tap("page-back", "schedule-cancel-return")
    wait("post-title", "schedule-cancel-editor-restored")
    assert read_page()["post_status"] == "draft"
    report["checks"]["cancelledScheduleLeavesDraft"] = True

    earliest = time.time()
    tap("publish-schedule-open", "schedule-open")
    wait("publish-schedule-selection", "schedule-date-visible")
    tap("publish-schedule-confirm", "schedule-confirm")
    wait("post-status-" + page_id, "scheduled-page-visible")
    scheduled = read_page()
    assert scheduled_on_site(), "The page was missing from the server's scheduled list"
    raw = str(scheduled["post_date_gmt"]).removesuffix("Z")
    when = datetime.strptime(raw, "%Y%m%dT%H:%M:%S").replace(tzinfo=timezone.utc).timestamp()
    assert earliest + 60 <= when <= time.time() + 6 * 60, raw
    assert wait("post-status-" + page_id, "scheduled-status")[0]["text"] == "future"
    report["checks"]["scheduledPageAndUtcTimeVerifiedOnServer"] = True

    tap("edit-post-" + page_id, "scheduled-page-open")
    wait("post-publish-time", "scheduled-time-restored")
    tap("publish", "scheduled-publish-now-open")
    tap("Publish", "scheduled-publish-now-confirm")
    wait("post-status-" + page_id, "scheduled-now-published")
    assert read_page()["post_status"] == "publish" and not scheduled_on_site()
    report["checks"]["scheduledPagePublishedImmediatelyOnRequest"] = True

    for _ in range(2):
        rpc.wp.deletePost(site, "MigrationAdmin", password, page_id)
    try:
        read_page()
    except xmlrpc.client.Fault as error:
        assert error.faultCode == 404, error
    else:
        raise AssertionError("Temporary scheduled page was not deleted")
    report["checks"]["temporarySchedulingPageRemoved"] = True


def page_copy_flow(site, source_id, source_title, source_body, temporary):
    draft_titles = [source_title + " copy one", source_title + " copy two"]
    tap("page-copy-link-" + source_id, "copy-published-page-link")
    assert wait("notice", "page-link-copied")[0]["text"] == "Page link copied"
    report["checks"]["publishedPageClipboardAction"] = True
    published_url = rpc.wp.getPost(site, "MigrationAdmin", password, source_id)["link"]
    draft_source_title = source_title + " source draft"
    draft_source_id = str(rpc.wp.newPost(site, "MigrationAdmin", password, {
        "post_type": "page", "post_status": "draft", "post_title": draft_source_title, "post_content": source_body,
    }))
    temporary.append(("page", draft_source_id))
    for index, draft_title in enumerate(draft_titles):
        if index == 1:
            tap("page-status-filter", "copy-source-draft-filter")
            tap("Drafts", "copy-source-draft-list")
            tap("edit-post-" + draft_source_id, "edit-source-draft-before-copy")
            tap("post-title", "rename-source-draft-locally", draft_source_title + " local edit")
            tap("page-back", "leave-uncommitted-source-draft")
            tap("Save and leave", "keep-source-edit-local")
        tap("page-copy-" + (draft_source_id if index else source_id), f"copy-page-{index}")
        if index == 1:
            tap("Edit local draft", "copy-conflict-edit-local-source")
            assert wait("post-title", "source-local-edit-preserved")[0]["text"] == draft_source_title + " local edit"
            tap("page-back", "leave-source-edit-after-conflict")
            tap("Save and leave", "keep-source-edit-after-conflict")
            tap("page-copy-" + draft_source_id, "copy-source-with-uncommitted-edit")
            tap("Copy saved page", "copy-conflict-use-site-source")
        assert wait("post-title", f"copy-title-{index}")[0]["text"] == (draft_source_title if index else source_title)
        assert source_body in wait("post-content", f"copy-body-{index}")[0]["text"]
        if index == 0:
            tap("post-title", "focus-title-for-clipboard")
            command("shell", "uitest", "uiInput", "keyEvent", "2072", "2017")  # Ctrl+A
            command("shell", "uitest", "uiInput", "keyEvent", "2072", "2038")  # Ctrl+V
            pasted = wait(published_url, "verify-published-page-url-paste", timeout=15)
            assert any(row.get("id") == "post-title" and row.get("text") == published_url for row in pasted)
            report["checks"]["publishedPageClipboardContainsServerUrl"] = True
        tap("post-title", f"rename-copy-{index}", draft_title)
        tap("page-back", f"leave-copy-{index}")
        tap("Save and leave", f"keep-local-copy-{index}")
        wait("page-status-filter", f"copy-source-list-{index}")

    start()
    tap("Pages", "copies-reopen-pages")
    tap("page-status-filter", "copies-draft-filter")
    tap("Drafts", "copies-draft-list")
    local_ids = [wait(title, f"local-copy-{index}-visible")[0]["id"].removeprefix("local-page-title-")
                 for index, title in enumerate(draft_titles)]
    assert all(local_ids) and len(set(local_ids)) == 2
    report["checks"]["twoLocalPageCopiesRestoredAfterColdRestart"] = True

    tap("edit-local-page-" + local_ids[0], "open-first-local-copy")
    tap("save-draft", "commit-first-local-copy")
    wait("page-status-filter", "first-copy-returned-to-list")
    rows = rpc.wp.getPosts(site, "MigrationAdmin", password, {
        "post_type": "page", "post_status": "draft", "s": draft_titles[0], "number": 20,
    })
    matches = [page for page in rows if page["post_title"] == draft_titles[0]]
    assert len(matches) == 1 and source_body in matches[0]["post_content"]
    temporary.append(("page", str(matches[0]["post_id"])))
    original = rpc.wp.getPost(site, "MigrationAdmin", password, source_id)
    assert original["post_title"] == source_title and original["post_content"] == source_body and original["post_status"] == "publish"
    report["checks"]["firstCopySavedWithoutChangingSource"] = True

    tap("delete-local-page-" + local_ids[1], "discard-second-local-copy")
    tap("Delete draft", "confirm-staged-copy-discard")
    wait("page-status-filter", "draft-list-after-discard")
    assert not any(row.get("id") == "local-page-title-" + local_ids[1] for row in dump("second-local-copy-removed"))
    draft_source = rpc.wp.getPost(site, "MigrationAdmin", password, draft_source_id)
    assert draft_source["post_title"] == draft_source_title and draft_source["post_content"] == source_body
    assert draft_source["post_status"] == "draft"
    report["checks"]["draftPageCopiedWithoutChangingLocalOrSiteSource"] = True
    report["checks"]["secondCopyRemovedWithoutAffectingFirst"] = True


(out / "test-source.py").write_bytes(pathlib.Path(__file__).read_bytes())
probe_jetpack()
if report.get("jetpackConnection", {}).get("blockedWithoutPluginOrWpCom"):
    report["honestBlockers"].append("Jetpack / WP.com: /jetpack/v4/connection absent on private site (no fake)")
    report["checks"]["jetpackBlockedHonest"] = True

with lock_path("long-term-benchmark-full-build.lock").open("a+") as lock:
    flock(lock, LOCK_EX)
    shutil.copyfile(project / "entry/build/default/outputs/default/entry-default-unsigned.hap", out / "subject.hap")
    shutil.copyfile(project / ".benchmark-build-receipt.json", out / "build-receipt.json")
    digest = hashlib.sha256((out / "subject.hap").read_bytes()).hexdigest()
    assert any(x["sha256"] == digest for x in json.loads((out / "build-receipt.json").read_text())["artifacts"])
    report["artifactSha256"] = digest
    (out / "hap.sha256.txt").write_text(digest + "\n", encoding="utf8")

cleanup_ids: list[tuple[str, str]] = []  # (kind, id) kind in post|page|media|comment

with lock_path("ltb-arkts-device-" + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open("a+") as lock:
    flock(lock, LOCK_EX)
    try:
        mappings = command("fport", "ls")
        report["portMapping"] = (
            mappings if a.serial + "    tcp:18767 tcp:18767    [Reverse]" in mappings else command("rport", "tcp:18767", "tcp:18767")
        )
        report["install"] = command("install", "-r", str(out / "subject.hap"))
        blogs = rpc.wp.getUsersBlogs("MigrationAdmin", password)
        report["siteInventory"] = [{"blogid": b["blogid"], "blogName": b["blogName"]} for b in blogs]
        report["checks"]["siteCount"] = len(blogs)
        if len(blogs) == 1:
            report["checks"]["siteSwitch"] = "skipped-single-site"
            report["notClaimed"].append("Multi-site switch UI (private fixture exposes one site only)")
        else:
            report["checks"]["siteSwitch"] = "required-multi"

        start()
        tree = dump("launch")
        if any(r.get("id") == "logout" for r in tree):
            tap("logout", "initial-logout")
        tap("site-address", "site-address", site_url)
        tap("username", "username", "MigrationAdmin")
        tap("password", "wrong-password", "wrong-private-password")
        tap("login", "reject")
        wait("error", "rejected")
        capture("rejected")
        report["checks"]["loginReject"] = True
        tap("password", "password", password)
        tap("login", "login-submit")
        wait("posts", "dashboard", timeout=90)
        capture("dashboard")
        report["checks"]["login"] = True
        site_name = blogs[0]["blogName"]
        wait(site_name, "site-button-visible")
        report["checks"]["selectedSiteVisible"] = True

        start()
        wait("posts", "restored", timeout=90)
        report["checks"]["coldRestartSession"] = True

        # --- Page edit (seed via XML-RPC; avoid typing raw <> into TextArea which can append junk) ---
        site = blogs[0]["blogid"]
        page_title = "WP01 page " + str(int(time.time()))
        page_body = "<p>WP01 page body.</p>"
        page_id = str(
            rpc.wp.newPost(
                site,
                "MigrationAdmin",
                password,
                {"post_type": "page", "post_status": "publish" if a.page_copy else "draft", "post_title": page_title, "post_content": page_body},
            )
        )
        cleanup_ids.append(("page", page_id))
        page_edit = "WP01 page body edited."
        tap("Pages", "pages")
        if a.page_copy:
            report["id"] = "wordpress-harmony-page-copy"
            report["feature"] = "published-page-copy-to-independent-local-draft"
            page_copy_flow(site, page_id, page_title, page_body, cleanup_ids)
            while cleanup_ids:
                _, fixture = cleanup_ids[0]
                for _ in range(2):
                    rpc.wp.deletePost(site, "MigrationAdmin", password, fixture)
                cleanup_ids.pop(0)
            report["passed"] = True
            report["verdict"] = "PASS"
            print(json.dumps({"verdict": report["verdict"], "checks": report["checks"]}))
            raise SystemExit(0)
        tap("page-status-filter", "page-status-open")
        tap("Drafts", "page-status-draft-select")
        if a.page_scheduling:
            report["id"] = "wordpress-harmony-page-scheduling"
            report["feature"] = "page-editor-schedule-and-publish-now"
            page_scheduling_flow(site, page_id)
            cleanup_ids.remove(("page", page_id))
            report["passed"] = True
            report["verdict"] = "PASS"
            print(json.dumps({"verdict": report["verdict"], "checks": report["checks"]}))
            raise SystemExit(0)
        wait("edit-post-" + page_id, "page-list")
        tap("edit-post-" + page_id, "page-open")
        if any(r.get("text") == "Restore your local draft?" for r in dump("page-draft-prompt")):
            tap("Use site version", "page-discard-stale")
        assert wait("post-title", "page-title-check")[0]["text"] == page_title
        tap("post-content", "page-content", page_edit)
        tap("save-draft", "page-save")
        wait(page_title, "page-saved", timeout=90)
        page = rpc.wp.getPost(site, "MigrationAdmin", password, page_id)
        assert page_edit in page["post_content"], repr(page["post_content"])
        report["nativePage"] = {"id": page_id, "contentVerifiedByRealServer": True, "content": page["post_content"]}
        report["checks"]["editPage"] = True
        capture("page-saved")
        if a.pages_status_only:
            report["id"] = "wordpress-harmony-pages-status"
            report["feature"] = "pages-draft-trash-restore"
            page_status_flow(site, page_id)
            cleanup_ids.remove(("page", page_id))
            if a.pages_hierarchy:
                report["feature"] = "pages-draft-trash-restore-and-hierarchy"
                page_hierarchy_flow(site)
            report["passed"] = True
            report["verdict"] = "PASS"
            print(json.dumps({"verdict": report["verdict"], "checks": report["checks"]}))
            raise SystemExit(0)
        tap("Back", "page-dashboard")

        # --- Post edit + Gutenberg + background autosave + force-stop reopen ---
        title = "WP01 post " + str(int(time.time()))
        initial = "WP01 Gutenberg paragraph."
        edited = "WP01 Gutenberg changed paragraph."
        body = "<!-- wp:paragraph -->\n<p>" + initial + "</p>\n<!-- /wp:paragraph -->"
        seeded = str(
            rpc.wp.newPost(
                site,
                "MigrationAdmin",
                password,
                {"post_type": "post", "post_status": "draft", "post_title": title, "post_content": body},
            )
        )
        cleanup_ids.append(("post", seeded))
        report["postFixture"] = {"id": seeded, "realServerSeeded": True}

        tap("posts", "posts")
        wait("edit-post-" + seeded, "post-list")
        tap("edit-post-" + seeded, "post-open")
        if any(r.get("text") == "Restore your local draft?" for r in dump("post-draft-prompt")):
            tap("Restore draft", "recover-previous-private-draft")
        assert wait("post-title", "entered-title")[0]["text"] == title
        tap("open-block-editor", "open-block-editor")
        wait(initial, "block-ready", timeout=90)
        capture("block-ready")
        tap(initial, "block-edit", edited)
        wait(edited, "block-edited")
        capture("block-edited")
        report["checks"]["editPost"] = True
        report["checks"]["gutenbergEdit"] = True

        # Background: HOME while editor dirty, then force-stop reopen
        tap(edited, "background-final-focus")
        bg_text = edited + " Background."
        command("shell", "uitest", "uiInput", "keyEvent", "2072", "2017")
        command("shell", "uitest", "uiInput", "keyEvent", "2055")
        command("shell", "uitest", "uiInput", "text", bg_text)
        command("shell", "uitest", "uiInput", "keyEvent", "1")  # HOME / background
        report["checks"]["backgrounded"] = True
        deadline = time.monotonic() + 20
        draft = None
        while time.monotonic() < deadline:
            state = json.loads(command("shell", "cat", "/data/app/el2/100/base/" + bundle + "/haps/entry/files/drafts.json"))
            draft = next((item for item in state["drafts"] if item["post"]["id"] == seeded), None)
            if draft and bg_text in draft["post"]["content"]:
                break
            time.sleep(0.2)
        assert draft and bg_text in draft["post"]["content"], "Background editor changes were not durable"
        (out / "background-draft.json").write_text(safe(json.dumps(draft, indent=2)), encoding="utf8")
        report["checks"]["backgroundDraftDurable"] = True

        start()  # force-stop reopen
        wait("posts", "background-restart")
        tap("posts", "background-posts")
        tap("edit-post-" + seeded, "background-reopen")
        wait("Restore your local draft?", "background-restore-prompt")
        tap("Restore draft", "background-restore")
        restored = wait("post-content", "background-content")[0]["text"]
        assert bg_text in restored, restored
        report["checks"]["forceStopReopen"] = True
        capture("background-restored")
        tap("open-block-editor", "background-block-reopen")
        wait(bg_text, "background-block-ready", timeout=90)
        tap("block-editor-done", "block-done")
        body = wait("post-content", "block-serialized")[0]["text"]
        assert bg_text in body and initial not in body, body
        tap("save-draft", "save-draft")
        wait(title, "saved", timeout=90)
        post = rpc.wp.getPost(site, "MigrationAdmin", password, seeded)
        assert post["post_content"] == body
        report["nativeDraft"] = {"id": seeded, "status": post["post_status"], "contentVerifiedByRealServer": True}
        report["checks"]["serverDraftVerify"] = True
        capture("saved")

        # --- Conflict ---
        tap("edit-post-" + seeded, "conflict-open")
        wait("post-content", "conflict-editor")
        time.sleep(1.1)
        remote_body = "WP01 newer server content for conflict."
        local_body = "WP01 local content kept after conflict."
        assert rpc.wp.editPost(site, "MigrationAdmin", password, seeded, {"post_content": remote_body})
        tap("post-content", "conflict-local-edit", local_body)
        tap("save-draft", "conflict-save")
        wait("post-conflict", "conflict-detected")
        assert wait("conflict-site-content", "conflict-server-version")[0]["text"] == remote_body
        assert wait("conflict-local-content", "conflict-local-version")[0]["text"] == local_body
        assert rpc.wp.getPost(site, "MigrationAdmin", password, seeded)["post_content"] == remote_body
        capture("conflict")
        report["checks"]["conflictPreventedOverwrite"] = True
        tap("conflict-keep-local", "conflict-resolve")
        tap("Replace site version", "conflict-confirm")
        wait(title, "conflict-saved")
        assert rpc.wp.getPost(site, "MigrationAdmin", password, seeded)["post_content"] == local_body
        report["checks"]["conflictKeepLocal"] = True
        body = local_body

        # --- Insert image ---
        name = "wp01-media-" + str(int(time.time())) + ".png"
        uploaded = rpc.wp.uploadFile(
            site,
            "MigrationAdmin",
            password,
            {
                "name": name,
                "type": "image/png",
                "bits": xmlrpc.client.Binary(
                    base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jwioAAAAASUVORK5CYII=")
                ),
                "overwrite": False,
            },
        )
        media_id = str(uploaded["id"])
        cleanup_ids.append(("media", media_id))
        caption = "WP01 media caption"
        assert rpc.wp.editPost(site, "MigrationAdmin", password, media_id, {"post_title": name, "post_excerpt": caption})
        # After conflict resolution we are on the posts list
        tap("edit-post-" + seeded, "media-post-edit")
        tap("insert-media", "media-picker-open")
        tap("media-insert-" + media_id, "media-picker-insert")
        wait("block-editor-done", "media-block-ready", timeout=90)
        # Prefer caption text when Gutenberg surfaces it; otherwise Done after short settle
        try:
            wait(caption, "media-block-caption", timeout=20)
        except AssertionError:
            time.sleep(2)
        tap("block-editor-done", "media-block-done")
        tap("save-draft", "media-post-save")
        wait(title, "media-post-saved", timeout=90)
        stored = rpc.wp.getPost(site, "MigrationAdmin", password, seeded)["post_content"]
        (out / "media-post-after-save.txt").write_text(safe(stored), encoding="utf8")
        if "wp-image-" + media_id in stored or "<!-- wp:image" in stored:
            report["checks"]["insertImage"] = True
            report["nativeMediaCoreBlockSave"] = True
            body = stored
        else:
            report["checks"]["insertImage"] = False
            report["checks"]["insertImageUiTapped"] = True
            report["insertImageNote"] = "UI insert tapped; server content missing image block after save"
        capture("after-media")

        # --- Publish via native UI ---
        if not any(r.get("id") == "publish" for r in dump("pre-publish")):
            tap("edit-post-" + seeded, "publish-reopen")
        tap("publish", "publish-open")
        tap("Publish", "publish-confirm")
        wait(title, "published-list", timeout=90)
        published = rpc.wp.getPost(site, "MigrationAdmin", password, seeded)
        assert published["post_status"] == "publish", published["post_status"]
        report["checks"]["publish"] = True
        report["publishedPost"] = {"id": seeded, "status": "publish", "contentVerifiedByRealServer": True}
        capture("published")

        # --- Comments ---
        assert rpc.wp.editPost(site, "MigrationAdmin", password, seeded, {"comment_status": "open"})
        comment = str(
            rpc.wp.newComment(
                site, "MigrationAdmin", password, seeded, {"content": "WP01 comment fixture.", "author": "MigrationAdmin"}
            )
        )
        cleanup_ids.append(("comment", comment))
        assert rpc.wp.editComment(site, "MigrationAdmin", password, comment, {"status": "hold"})
        tap("Back", "comment-dashboard")
        tap("comments", "comments")
        wait("comment-status-" + comment, "comment-row")
        tap("comment-approve-" + comment, "approve-comment")
        wait("approve", "approved-comment")
        assert rpc.wp.getComment(site, "MigrationAdmin", password, comment)["status"] == "approve"
        report["checks"]["commentApprove"] = True
        tap("comment-edit-" + comment, "edit-comment")
        tap("comment-text", "comment-new-text", "WP01 edited comment.")
        tap("comment-submit", "save-comment")
        wait("WP01 edited comment.", "comment-saved")
        assert rpc.wp.getComment(site, "MigrationAdmin", password, comment)["content"] == "WP01 edited comment."
        report["checks"]["commentEdit"] = True
        capture("comments")

        # --- Logout ---
        tap("Back", "dashboard-back")
        tap("logout", "logout")
        wait("login", "logged-out")
        start()
        wait("login", "logout-restart")
        report["checks"]["logoutPersisted"] = True
        capture("logged-out")

        # Independent server-side verify of published content still present
        final = rpc.wp.getPost(site, "MigrationAdmin", password, seeded)
        assert final["post_status"] == "publish"
        assert final["post_title"] == title
        report["checks"]["independentServerVerify"] = True
        (out / "server-final-post.json").write_text(
            safe(json.dumps({"id": seeded, "status": final["post_status"], "title": final["post_title"], "content": final["post_content"]}, indent=2)),
            encoding="utf8",
        )

        # Cleanup fixtures
        for kind, item_id in list(cleanup_ids):
            try:
                if kind == "comment":
                    rpc.wp.deleteComment(site, "MigrationAdmin", password, item_id)
                else:
                    rpc.wp.deletePost(site, "MigrationAdmin", password, item_id)
            except Exception as err:
                report.setdefault("cleanupErrors", []).append({"kind": kind, "id": item_id, "error": safe(str(err))[:200]})
        report["privateFixtureRemoved"] = True

        required = [
            "loginReject",
            "login",
            "coldRestartSession",
            "editPage",
            "editPost",
            "gutenbergEdit",
            "backgroundDraftDurable",
            "forceStopReopen",
            "serverDraftVerify",
            "conflictPreventedOverwrite",
            "conflictKeepLocal",
            "publish",
            "commentApprove",
            "commentEdit",
            "logoutPersisted",
            "independentServerVerify",
            "jetpackBlockedHonest",
        ]
        missing = [k for k in required if not report["checks"].get(k)]
        report["requiredChecks"] = required
        report["missingChecks"] = missing
        if missing:
            report["verdict"] = "PARTIAL"
            report["passed"] = False
            report["error"] = "Missing required checks: " + ", ".join(missing)
        elif not report["checks"].get("insertImage"):
            report["verdict"] = "PARTIAL"
            report["passed"] = False
            report["error"] = report.get("insertImageNote") or "Image insert not verified on server"
            report["notClaimed"].append("Image insert server serialization (UI path attempted)")
        else:
            report["verdict"] = "PASS"
            report["passed"] = True
        report["notClaimed"].extend(
            [
                "Jetpack / WordPress.com OAuth / Reader / Stats / cloud notifications",
                "Unpatched Android wordpressVanillaDebug full edit flow (discovery APK only to site picker historically)",
                "fullClientParity / VER-01 / BENCH-01 / agent_result",
            ]
        )
    except Exception as error:
        report["error"] = safe(str(error))
        report["verdict"] = "FAIL"
        report["passed"] = False
        try:
            dump("failure")
            capture("failure")
        except Exception:
            pass
        for kind, item_id in list(cleanup_ids):
            try:
                if kind == "comment":
                    rpc.wp.deleteComment(blogs[0]["blogid"], "MigrationAdmin", password, item_id)
                else:
                    rpc.wp.deletePost(blogs[0]["blogid"], "MigrationAdmin", password, item_id)
            except Exception:
                pass
        raise
    finally:
        try:
            command("shell", "aa", "force-stop", bundle)
        except Exception:
            pass
        (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")
        try:
            (out / "device-product.txt").write_text(command("shell", "param", "get", "const.product.model"), encoding="utf8")
        except Exception:
            (out / "device-product.txt").write_text(a.serial + "\n", encoding="utf8")

print(json.dumps({"verdict": report["verdict"], "passed": report["passed"], "artifactSha256": report.get("artifactSha256"), "checks": report.get("checks")}, indent=2))
