#!/usr/bin/env python3
"""Loopback Wikibase/Commons structured-description mock for Wikipedia clients.

Binds 127.0.0.1:18774 by default. Implements enough MediaWiki action API surface for:
  - CSRF tokens (meta=tokens)
  - siteinfo extensions (Wikibase present)
  - wbsetdescription (Wikidata non-English descriptions) write + wbgetentities readback
  - wbsetlabel (Commons File captions) write + wbgetentities readback
  - cheap badtoken / missingparam rejection paths

Explicit mock harness (mock_pass), not a real Wikibase install and not dual_pass /
fullClientParity. agentResult=false.
"""
from __future__ import annotations

import argparse
import json
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, unquote_plus, urlparse

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18774
API_PATHS = ("/w/api.php", "/api.php")
MOCK_CSRF = "wikibase-mock-csrf-token"
IMPLEMENTS = [
    "mediawiki-action-api",
    "wbsetdescription",
    "wbsetlabel",
    "wbgetentities",
]


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _http_date(dt: datetime | None = None) -> str:
    return (dt or _utcnow()).strftime("%a, %d %b %Y %H:%M:%S GMT")


def _first(params: dict[str, list[str]], key: str, default: str = "") -> str:
    values = params.get(key) or []
    return unquote_plus(values[0]) if values else default


def _api_error(code: str, info: str) -> dict[str, Any]:
    return {
        "error": {
            "code": code,
            "info": info,
            "*": "See http://127.0.0.1:18774/w/api.php for API usage.",
        }
    }


class WikibaseStore:
    """In-memory Wikidata descriptions + Commons labels for one mock process."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.next_revid = 100
            self.next_qid = 1000
            self.next_mid = 1000
            # site|title → entity id (Wikidata items)
            self.site_titles: dict[str, str] = {
                "dewiki|Erde": "Q2",
                "frwiki|Terre": "Q2",
                "enwiki|Earth": "Q2",
            }
            # entity id → {descriptions: {lang: value}, labels: {lang: value}, lastrevid}
            self.entities: dict[str, dict[str, Any]] = {
                "Q2": {
                    "type": "item",
                    "descriptions": {
                        "de": "Planet",
                        "en": "third planet from the Sun",
                        "fr": "troisième planète du Système solaire",
                    },
                    "labels": {
                        "en": "Earth",
                        "de": "Erde",
                        "fr": "Terre",
                    },
                    "lastrevid": 50,
                },
                "M1": {
                    "type": "mediainfo",
                    "descriptions": {},
                    "labels": {
                        "en": "Portrait of Lisa Gherardini",
                    },
                    "lastrevid": 20,
                    "title": "File:Mona Lisa.jpg",
                },
            }
            self.title_to_mediainfo: dict[str, str] = {
                "File:Mona Lisa.jpg": "M1",
                "File:Mona_Lisa.jpg": "M1",
            }

    def _bump(self) -> int:
        self.next_revid += 1
        return self.next_revid

    def ensure_item(self, site: str, title: str) -> str:
        key = f"{site}|{title}"
        entity_id = self.site_titles.get(key)
        if entity_id:
            return entity_id
        entity_id = f"Q{self.next_qid}"
        self.next_qid += 1
        self.site_titles[key] = entity_id
        self.entities[entity_id] = {
            "type": "item",
            "descriptions": {},
            "labels": {},
            "lastrevid": self._bump(),
        }
        return entity_id

    def ensure_mediainfo(self, title: str) -> str:
        normalized = title.replace("_", " ")
        entity_id = self.title_to_mediainfo.get(title) or self.title_to_mediainfo.get(normalized)
        if entity_id:
            return entity_id
        entity_id = f"M{self.next_mid}"
        self.next_mid += 1
        self.title_to_mediainfo[title] = entity_id
        self.title_to_mediainfo[normalized] = entity_id
        self.entities[entity_id] = {
            "type": "mediainfo",
            "descriptions": {},
            "labels": {},
            "lastrevid": self._bump(),
            "title": title if title.startswith("File:") else f"File:{title}",
        }
        return entity_id

    def set_description(
        self, site: str, title: str, language: str, value: str
    ) -> tuple[dict[str, Any] | None, dict[str, Any] | None]:
        with self.lock:
            if not site or not title or not language:
                return None, _api_error(
                    "missingparam",
                    "One of the parameters site, title, language is required",
                )
            entity_id = self.ensure_item(site, title)
            entity = self.entities[entity_id]
            entity["descriptions"][language] = value
            entity["lastrevid"] = self._bump()
            return {
                "success": 1,
                "entity": {
                    "id": entity_id,
                    "lastrevid": entity["lastrevid"],
                    "descriptions": {
                        language: {"language": language, "value": value},
                    },
                },
            }, None

    def set_label(
        self, site: str, title: str, language: str, value: str
    ) -> tuple[dict[str, Any] | None, dict[str, Any] | None]:
        with self.lock:
            if not title or not language:
                return None, _api_error(
                    "missingparam",
                    "One of the parameters title, language is required",
                )
            if not title.lower().startswith("file:"):
                return None, _api_error(
                    "invalid-entity-id",
                    "Commons captions require a File page title",
                )
            # Commons structured data uses mediainfo entities; site defaults to commonswiki.
            _ = site or "commonswiki"
            entity_id = self.ensure_mediainfo(title)
            entity = self.entities[entity_id]
            entity["labels"][language] = value
            entity["lastrevid"] = self._bump()
            return {
                "success": 1,
                "entity": {
                    "id": entity_id,
                    "lastrevid": entity["lastrevid"],
                    "labels": {
                        language: {"language": language, "value": value},
                    },
                },
            }, None

    def get_entities(self, params: dict[str, list[str]]) -> dict[str, Any]:
        with self.lock:
            ids_raw = _first(params, "ids")
            sites = _first(params, "sites")
            titles = _first(params, "titles")
            props = {_p.strip() for _p in _first(params, "props", "descriptions|labels|info").split("|") if _p.strip()}
            entity_ids: list[str] = []
            if ids_raw:
                entity_ids.extend([part.strip() for part in ids_raw.split("|") if part.strip()])
            if sites and titles:
                site_list = [s.strip() for s in sites.split("|") if s.strip()]
                title_list = [t.strip() for t in titles.split("|") if t.strip()]
                for site in site_list:
                    for title in title_list:
                        if site == "commonswiki" or title.lower().startswith("file:"):
                            entity_ids.append(self.ensure_mediainfo(title))
                        else:
                            entity_ids.append(self.ensure_item(site, title))
            # Deduplicate while preserving order.
            seen: set[str] = set()
            ordered: list[str] = []
            for eid in entity_ids:
                if eid not in seen:
                    seen.add(eid)
                    ordered.append(eid)
            entities: dict[str, Any] = {}
            for eid in ordered:
                stored = self.entities.get(eid)
                if not stored:
                    entities[eid] = {"id": eid, "missing": ""}
                    continue
                payload: dict[str, Any] = {"id": eid, "type": stored["type"]}
                if "info" in props or not props:
                    payload["lastrevid"] = stored["lastrevid"]
                if "descriptions" in props or not props:
                    payload["descriptions"] = {
                        lang: {"language": lang, "value": val}
                        for lang, val in stored["descriptions"].items()
                    }
                if "labels" in props or not props:
                    payload["labels"] = {
                        lang: {"language": lang, "value": val}
                        for lang, val in stored["labels"].items()
                    }
                if stored.get("title"):
                    payload["title"] = stored["title"]
                entities[eid] = payload
            return {"entities": entities, "success": 1}


STORE = WikibaseStore()


def _parse_body(raw: bytes, content_type: str) -> dict[str, list[str]]:
    if not raw.strip():
        return {}
    text = raw.decode("utf-8", "replace")
    if "application/json" in (content_type or "").lower():
        try:
            data = json.loads(text)
        except json.JSONDecodeError:
            return {"__invalid__": ["1"]}
        if not isinstance(data, dict):
            return {"__invalid__": ["1"]}
        out: dict[str, list[str]] = {}
        for key, value in data.items():
            out[str(key)] = ["" if value is None else str(value)]
        return out
    return parse_qs(text, keep_blank_values=True)


def dispatch(params: dict[str, list[str]]) -> dict[str, Any]:
    action = _first(params, "action")
    if not action:
        return _api_error("noaction", "The action parameter must be set")

    if action == "query":
        meta = _first(params, "meta")
        if "tokens" in meta.split("|"):
            return {"query": {"tokens": {"csrftoken": MOCK_CSRF}}}
        if "siteinfo" in meta.split("|"):
            siprop = _first(params, "siprop", "general|extensions")
            query: dict[str, Any] = {}
            if "general" in siprop.split("|"):
                query["general"] = {
                    "wikiid": "wikibase-mock",
                    "lang": "en",
                    "sitename": "Wikibase Descriptions Mock",
                }
            if "extensions" in siprop.split("|"):
                query["extensions"] = [
                    {"name": "WikibaseRepository", "descriptionmsg": "wikibase-desc"},
                    {"name": "WikibaseClient", "descriptionmsg": "wikibaseclient-desc"},
                    {"name": "WikibaseMediaInfo", "descriptionmsg": "wikibasemediainfo-desc"},
                    {"name": "CommonsMetadata", "descriptionmsg": "commonsmetadata-desc"},
                ]
            return {"query": query}
        return {"query": {}}

    if action == "wbsetdescription":
        token = _first(params, "token")
        if not token or token == "+\\":
            return _api_error("notoken", "The token parameter must be set")
        if token != MOCK_CSRF:
            return _api_error("badtoken", "Invalid CSRF token")
        value = _first(params, "value")
        if value == "" and "value" not in params:
            return _api_error("missingparam", "The value parameter must be set")
        ok, err = STORE.set_description(
            _first(params, "site"),
            _first(params, "title"),
            _first(params, "language") or _first(params, "uselang"),
            value,
        )
        return err if err else (ok or {})

    if action == "wbsetlabel":
        token = _first(params, "token")
        if not token or token == "+\\":
            return _api_error("notoken", "The token parameter must be set")
        if token != MOCK_CSRF:
            return _api_error("badtoken", "Invalid CSRF token")
        value = _first(params, "value")
        if value == "" and "value" not in params:
            return _api_error("missingparam", "The value parameter must be set")
        ok, err = STORE.set_label(
            _first(params, "site") or "commonswiki",
            _first(params, "title"),
            _first(params, "language") or _first(params, "uselang"),
            value,
        )
        return err if err else (ok or {})

    if action == "wbgetentities":
        return STORE.get_entities(params)

    return _api_error("badvalue", f'Unrecognized value for parameter "action": {action}.')


def make_handler(store: WikibaseStore | None = None):
    active = store or STORE

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt: str, *args: Any) -> None:
            return

        def _send(self, status: int, payload: dict[str, Any]) -> None:
            body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Date", _http_date())
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Wikibase-Descriptions-Mock", "v1")
            self.end_headers()
            self.wfile.write(body)

        def _handle(self, method: str) -> None:
            parsed = urlparse(self.path)
            if parsed.path in ("/", "/health", "/healthz"):
                self._send(
                    200,
                    {
                        "ok": True,
                        "service": "wikibase-descriptions-mock",
                        "implements": IMPLEMENTS,
                        "endpoint": f"http://{DEFAULT_HOST}:{DEFAULT_PORT}",
                    },
                )
                return
            if parsed.path == "/_reset" and method == "POST":
                active.reset()
                self._send(200, {"reset": True})
                return
            if parsed.path not in API_PATHS:
                self._send(404, _api_error("notfound", f"No handler for {parsed.path}"))
                return

            query = parse_qs(parsed.query, keep_blank_values=True)
            body: dict[str, list[str]] = {}
            if method == "POST":
                length = int(self.headers.get("Content-Length") or 0)
                raw = self.rfile.read(length) if length > 0 else b""
                body = _parse_body(raw, self.headers.get("Content-Type") or "")
                if body.get("__invalid__"):
                    self._send(400, _api_error("badrequest", "Invalid JSON body"))
                    return
            # Body params override query (MediaWiki POST convention).
            params = {**query, **body}

            global STORE
            previous = STORE
            STORE = active
            try:
                payload = dispatch(params)
            finally:
                STORE = previous
            # MediaWiki returns HTTP 200 even for API-level errors.
            self._send(200, payload)

        def do_GET(self) -> None:  # noqa: N802
            self._handle("GET")

        def do_POST(self) -> None:  # noqa: N802
            self._handle("POST")

    return Handler


def start_server(
    host: str = DEFAULT_HOST,
    port: int = DEFAULT_PORT,
    store: WikibaseStore | None = None,
) -> tuple[ThreadingHTTPServer, threading.Thread, WikibaseStore]:
    active = store or WikibaseStore()
    server = ThreadingHTTPServer((host, port), make_handler(active))
    thread = threading.Thread(
        target=server.serve_forever, name="wikibase-descriptions-mock", daemon=True
    )
    thread.start()
    time.sleep(0.05)
    return server, thread, active


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Wikibase/Commons structured-description loopback mock"
    )
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    STORE.reset()
    server, _thread, _store = start_server(args.host, args.port, STORE)
    print(
        json.dumps(
            {
                "service": "wikibase-descriptions-mock",
                "kind": "http-mock",
                "endpoint": f"http://{args.host}:{args.port}",
                "implements": IMPLEMENTS,
                "apiPaths": list(API_PATHS),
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
