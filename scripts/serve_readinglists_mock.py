#!/usr/bin/env python3
"""Loopback ReadingLists API mock for Wikipedia client sync scenarios.

Binds 127.0.0.1:18772 by default. Implements enough of readinglists/v1 (Wikipedia
REST `/api/rest_v1/data/lists/…`) for create list, add/remove entry, list entries,
setup/teardown, changes-since, and cheap 409 conflict paths (duplicate-list /
duplicate-page). Also accepts MediaWiki-style `/w/rest.php/readinglists/v1/…`.

This is an explicit mock harness (mock_pass), not a real MediaWiki ReadingLists
extension and not dual_pass / fullClientParity.
"""
from __future__ import annotations

import argparse
import json
import re
import threading
import time
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, unquote, urlparse

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18772
REST_PREFIXES = (
    "/api/rest_v1/data/lists",
    "/w/rest.php/readinglists/v1",
)


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _iso(dt: datetime | None = None) -> str:
    return (dt or _utcnow()).strftime("%Y-%m-%dT%H:%M:%SZ")


def _http_date(dt: datetime | None = None) -> str:
    return (dt or _utcnow()).strftime("%a, %d %b %Y %H:%M:%S GMT")


class ReadingListsStore:
    """In-memory reading-list state for one mock process."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.setup = False
            self.next_list_id = 1
            self.next_entry_id = 1
            self.lists: dict[int, dict[str, Any]] = {}
            self.entries: dict[int, dict[str, Any]] = {}
            self.events: list[dict[str, Any]] = []
            self.created_at = _utcnow()

    def _touch(self, kind: str, payload: dict[str, Any]) -> None:
        event = {"at": _utcnow(), "kind": kind, **payload}
        self.events.append(event)

    def ensure_setup(self) -> tuple[int, dict[str, Any]] | None:
        if not self.setup:
            return 404, {
                "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not-set-up",
                "title": "not-set-up",
                "detail": "Reading lists are not set up for this account",
                "key": "not-set-up",
            }
        return None

    def do_setup(self) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if self.setup:
                return 409, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/already-set-up",
                    "title": "already-set-up",
                    "detail": "Reading lists already set up",
                    "key": "already-set-up",
                }
            self.setup = True
            default_id = self.next_list_id
            self.next_list_id += 1
            self.lists[default_id] = {
                "id": default_id,
                "name": "default",
                "description": "",
                "default": True,
                "deleted": False,
                "updated": _utcnow(),
            }
            self._touch("setup", {"listId": default_id})
            return 200, {"id": default_id}

    def do_teardown(self) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not self.setup:
                return 404, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not-set-up",
                    "title": "not-set-up",
                    "detail": "Reading lists are not set up",
                    "key": "not-set-up",
                }
            self.reset()
            return 200, {}

    def list_lists(self) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            lists = [
                {
                    "id": item["id"],
                    "name": item["name"],
                    "description": item["description"],
                    "default": bool(item.get("default")),
                }
                for item in self.lists.values()
                if not item.get("deleted")
            ]
            return 200, {"lists": lists}

    def create_list(self, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            name = str(body.get("name") or "").strip()
            description = str(body.get("description") or "")
            if not name:
                return 400, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/bad_request",
                    "title": "bad-request",
                    "detail": "name is required",
                    "key": "bad-request",
                }
            for item in self.lists.values():
                if not item.get("deleted") and item["name"].casefold() == name.casefold():
                    return 409, {
                        "type": "https://mediawiki.org/wiki/HyperSwitch/errors/duplicate-list",
                        "title": "Conflict",
                        "detail": f"List already exists: {name}",
                        "key": "duplicate-list",
                    }
            list_id = self.next_list_id
            self.next_list_id += 1
            self.lists[list_id] = {
                "id": list_id,
                "name": name,
                "description": description,
                "default": False,
                "deleted": False,
                "updated": _utcnow(),
            }
            self._touch("list", {"list": {"id": list_id, "name": name, "description": description}})
            return 200, {"id": list_id}

    def update_list(self, list_id: int, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            item = self.lists.get(list_id)
            if not item or item.get("deleted"):
                return 404, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not-found",
                    "title": "not-found",
                    "detail": f"List {list_id} not found",
                    "key": "not-found",
                }
            name = str(body.get("name") or item["name"]).strip()
            description = str(body.get("description") if "description" in body else item["description"])
            for other in self.lists.values():
                if (
                    other["id"] != list_id
                    and not other.get("deleted")
                    and other["name"].casefold() == name.casefold()
                ):
                    return 409, {
                        "type": "https://mediawiki.org/wiki/HyperSwitch/errors/duplicate-list",
                        "title": "Conflict",
                        "detail": f"List already exists: {name}",
                        "key": "duplicate-list",
                    }
            item["name"] = name
            item["description"] = description
            item["updated"] = _utcnow()
            self._touch("list", {"list": {"id": list_id, "name": name, "description": description}})
            return 200, {}

    def delete_list(self, list_id: int) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            item = self.lists.get(list_id)
            if not item or item.get("deleted"):
                return 404, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not-found",
                    "title": "not-found",
                    "detail": f"List {list_id} not found",
                    "key": "not-found",
                }
            if item.get("default"):
                return 400, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/bad_request",
                    "title": "bad-request",
                    "detail": "Cannot delete default list",
                    "key": "bad-request",
                }
            item["deleted"] = True
            item["updated"] = _utcnow()
            for entry in self.entries.values():
                if entry["listId"] == list_id and not entry.get("deleted"):
                    entry["deleted"] = True
                    entry["updated"] = _utcnow()
            self._touch("list", {"list": {"id": list_id, "deleted": True}})
            return 200, {}

    def list_entries(self, list_id: int) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            item = self.lists.get(list_id)
            if not item or item.get("deleted"):
                return 404, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not-found",
                    "title": "not-found",
                    "detail": f"List {list_id} not found",
                    "key": "not-found",
                }
            entries = [
                {
                    "id": entry["id"],
                    "listId": entry["listId"],
                    "project": entry["project"],
                    "title": entry["title"],
                }
                for entry in self.entries.values()
                if entry["listId"] == list_id and not entry.get("deleted")
            ]
            return 200, {"entries": entries}

    def _add_one(self, list_id: int, project: str, title: str) -> tuple[int, dict[str, Any]]:
        item = self.lists.get(list_id)
        if not item or item.get("deleted"):
            return 404, {
                "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not-found",
                "title": "not-found",
                "detail": f"List {list_id} not found",
                "key": "not-found",
            }
        project = str(project or "").rstrip("/")
        title = str(title or "").strip()
        if not project or not title:
            return 400, {
                "type": "https://mediawiki.org/wiki/HyperSwitch/errors/bad_request",
                "title": "bad-request",
                "detail": "project and title are required",
                "key": "bad-request",
            }
        for entry in self.entries.values():
            if (
                entry["listId"] == list_id
                and not entry.get("deleted")
                and entry["project"].rstrip("/").casefold() == project.casefold()
                and entry["title"].casefold() == title.casefold()
            ):
                return 409, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/duplicate-page",
                    "title": "Conflict",
                    "detail": f"Page already in list: {title}",
                    "key": "duplicate-page",
                }
        entry_id = self.next_entry_id
        self.next_entry_id += 1
        entry = {
            "id": entry_id,
            "listId": list_id,
            "project": project,
            "title": title,
            "deleted": False,
            "updated": _utcnow(),
        }
        self.entries[entry_id] = entry
        self._touch(
            "entry",
            {"entry": {"id": entry_id, "listId": list_id, "project": project, "title": title}},
        )
        return 200, {"id": entry_id}

    def add_entry(self, list_id: int, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            return self._add_one(list_id, body.get("project", ""), body.get("title", ""))

    def add_batch(self, list_id: int, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            batch = body.get("batch")
            if not isinstance(batch, list) or not batch:
                return 400, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/bad_request",
                    "title": "bad-request",
                    "detail": "batch must be a non-empty array",
                    "key": "bad-request",
                }
            ids: list[dict[str, int]] = []
            for item in batch:
                status, payload = self._add_one(
                    list_id, (item or {}).get("project", ""), (item or {}).get("title", "")
                )
                if status >= 300:
                    return status, payload
                ids.append({"id": int(payload["id"])})
            return 200, {"batch": ids}

    def delete_entry(self, list_id: int, entry_id: int) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            entry = self.entries.get(entry_id)
            if not entry or entry.get("deleted") or entry["listId"] != list_id:
                return 404, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not-found",
                    "title": "not-found",
                    "detail": f"Entry {entry_id} not found in list {list_id}",
                    "key": "not-found",
                }
            entry["deleted"] = True
            entry["updated"] = _utcnow()
            self._touch(
                "entry",
                {
                    "entry": {
                        "id": entry_id,
                        "listId": list_id,
                        "project": entry["project"],
                        "title": entry["title"],
                        "deleted": True,
                    }
                },
            )
            return 200, {}

    def changes_since(self, since_raw: str) -> tuple[int, dict[str, Any]]:
        with self.lock:
            err = self.ensure_setup()
            if err:
                return err
            try:
                since = datetime.fromisoformat(unquote(since_raw).replace("Z", "+00:00"))
            except ValueError:
                return 400, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/bad_request",
                    "title": "bad-request",
                    "detail": "Invalid since timestamp",
                    "key": "bad-request",
                }
            # Cheap retention window: cursor older than 30d before process start → too-old.
            if since < self.created_at.replace(tzinfo=timezone.utc) - timedelta(days=30):
                return 404, {
                    "type": "https://mediawiki.org/wiki/HyperSwitch/errors/too-old",
                    "title": "too-old",
                    "detail": "Sync cursor is too old; full resync required",
                    "key": "too-old",
                }
            lists: list[dict[str, Any]] = []
            entries: list[dict[str, Any]] = []
            for event in self.events:
                if event["at"] <= since:
                    continue
                if event["kind"] == "list" and "list" in event:
                    lists.append(dict(event["list"]))
                if event["kind"] == "entry" and "entry" in event:
                    entries.append(dict(event["entry"]))
            return 200, {"lists": lists, "entries": entries}


STORE = ReadingListsStore()


def _strip_prefix(path: str) -> str | None:
    for prefix in REST_PREFIXES:
        if path == prefix or path.startswith(prefix + "/"):
            return path[len(prefix) :].lstrip("/")
        if path == prefix + "/" or path.startswith(prefix + "/"):
            return path[len(prefix) :].lstrip("/")
    return None


def dispatch(store: ReadingListsStore, method: str, path: str, query: dict[str, list[str]], body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
    rel = _strip_prefix(path)
    if rel is None:
        if path in ("/", "/health", "/healthz"):
            return 200, {
                "ok": True,
                "service": "readinglists-mock",
                "implements": ["readinglists/v1"],
                "endpoint": f"http://{DEFAULT_HOST}:{DEFAULT_PORT}",
            }
        if path == "/_reset" and method == "POST":
            store.reset()
            return 200, {"reset": True}
        return 404, {
            "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not_found",
            "title": "Not found",
            "detail": path,
            "key": "not-found",
        }

    if method == "POST" and rel == "setup":
        return store.do_setup()
    if method == "POST" and rel == "teardown":
        return store.do_teardown()
    if method == "GET" and rel == "":
        return store.list_lists()
    if method == "POST" and rel == "":
        return store.create_list(body)
    if method == "PUT" and re.fullmatch(r"\d+", rel or ""):
        return store.update_list(int(rel), body)
    if method == "DELETE" and re.fullmatch(r"\d+", rel or ""):
        return store.delete_list(int(rel))

    m_entries = re.fullmatch(r"(\d+)/entries/?", rel or "")
    if m_entries and method == "GET":
        return store.list_entries(int(m_entries.group(1)))
    if m_entries and method == "POST":
        return store.add_entry(int(m_entries.group(1)), body)

    m_batch = re.fullmatch(r"(\d+)/entries/batch/?", rel or "")
    if m_batch and method == "POST":
        return store.add_batch(int(m_batch.group(1)), body)

    m_entry = re.fullmatch(r"(\d+)/entries/(\d+)/?", rel or "")
    if m_entry and method == "DELETE":
        return store.delete_entry(int(m_entry.group(1)), int(m_entry.group(2)))

    m_changes = re.fullmatch(r"changes/since/(.+)", rel or "")
    if m_changes and method == "GET":
        return store.changes_since(m_changes.group(1))

    return 404, {
        "type": "https://mediawiki.org/wiki/HyperSwitch/errors/not_found",
        "title": "Not found",
        "detail": f"{method} {path}",
        "key": "not-found",
    }


def make_handler(store: ReadingListsStore | None = None):
    active = store or STORE

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt: str, *args: Any) -> None:
            return

        def _read_json(self) -> dict[str, Any]:
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0:
                return {}
            raw = self.rfile.read(length)
            if not raw.strip():
                return {}
            try:
                data = json.loads(raw.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                return {"__invalid__": True}
            return data if isinstance(data, dict) else {"__invalid__": True}

        def _send(self, status: int, payload: dict[str, Any]) -> None:
            body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Date", _http_date())
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-ReadingLists-Mock", "v1")
            self.end_headers()
            self.wfile.write(body)

        def _handle(self, method: str) -> None:
            parsed = urlparse(self.path)
            query = parse_qs(parsed.query)
            body = self._read_json() if method in ("POST", "PUT", "PATCH") else {}
            if body.get("__invalid__"):
                self._send(
                    400,
                    {
                        "type": "https://mediawiki.org/wiki/HyperSwitch/errors/bad_request",
                        "title": "bad-request",
                        "detail": "Invalid JSON body",
                        "key": "bad-request",
                    },
                )
                return
            # CSRF: require token for mutating list operations (setup/teardown/create/etc).
            rel = _strip_prefix(parsed.path)
            if method in ("POST", "PUT", "DELETE") and rel is not None:
                token = (query.get("csrf_token") or [""])[0]
                if not token:
                    self._send(
                        400,
                        {
                            "type": "https://mediawiki.org/wiki/HyperSwitch/errors/bad_request",
                            "title": "bad-request",
                            "detail": "csrf_token required",
                            "key": "bad-request",
                        },
                    )
                    return
            status, payload = dispatch(active, method, parsed.path, query, body)
            self._send(status, payload)

        def do_GET(self) -> None:  # noqa: N802
            self._handle("GET")

        def do_POST(self) -> None:  # noqa: N802
            self._handle("POST")

        def do_PUT(self) -> None:  # noqa: N802
            self._handle("PUT")

        def do_DELETE(self) -> None:  # noqa: N802
            self._handle("DELETE")

    return Handler


def start_server(
    host: str = DEFAULT_HOST,
    port: int = DEFAULT_PORT,
    store: ReadingListsStore | None = None,
) -> tuple[ThreadingHTTPServer, threading.Thread, ReadingListsStore]:
    active = store or ReadingListsStore()
    server = ThreadingHTTPServer((host, port), make_handler(active))
    thread = threading.Thread(target=server.serve_forever, name="readinglists-mock", daemon=True)
    thread.start()
    # Brief settle for Windows bind.
    time.sleep(0.05)
    return server, thread, active


def main() -> int:
    parser = argparse.ArgumentParser(description="ReadingLists loopback mock (readinglists/v1)")
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    STORE.reset()
    server, _thread, _store = start_server(args.host, args.port, STORE)
    print(
        json.dumps(
            {
                "service": "readinglists-mock",
                "kind": "http-mock",
                "endpoint": f"http://{args.host}:{args.port}",
                "implements": ["readinglists/v1"],
                "prefixes": list(REST_PREFIXES),
                "agentResult": False,
                "fullClientParity": False,
            },
            indent=2,
        ),
        flush=True,
    )
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        server.shutdown()
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
