#!/usr/bin/env python3
"""Loopback EventGate + MediaWiki streamconfigs mock for Wikipedia analytics.

Binds 127.0.0.1:18780 by default. Implements enough surface for:
  - action=streamconfigs (destination_event_service=eventgate-analytics-external)
  - POST /v1/events and /v1/events?hasty=true (EventGate intake)
  - instrument / product_metrics submit shapes (Test Kitchen app/base)
  - app_session + app_interaction MobileAppsEvent subset
  - consent opt-out suppress vs intake assert
  - batch multi-event intake

Refuses thin bare POST (empty body / missing $schema+meta.stream / unknown stream).
Not dual_pass / not fullClientParity / not real intake-analytics.wikimedia.org.
Prior adjacency: harmony-eventplatform-heartbeat-blocked-v1 (blocked, thin probe refused).
agentResult=false.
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
DEFAULT_PORT = 18780

SCHEMA_APP_SESSION = "/analytics/mobile_apps/app_session/1.1.0"
SCHEMA_APP_INTERACTION = "/analytics/mobile_apps/app_interaction/1.1.0"
SCHEMA_PRODUCT_METRICS_BASE = "/analytics/product_metrics/app/base/1.6.0"

# Curated first_version subset — real Android stream names / schema titles.
STREAM_CONFIGS: dict[str, dict[str, Any]] = {
    "app_session": {
        "stream": "app_session",
        "schema_title": "analytics/mobile_apps/app_session",
        "destination_event_service": "eventgate-analytics-external",
        "topic_prefixes": ["eqiad.", "codfw."],
        "topics": ["eqiad.app_session", "codfw.app_session"],
        "canary_events_enabled": True,
        "sample": {"unit": "device", "rate": 1.0},
    },
    "app_places_interaction": {
        "stream": "app_places_interaction",
        "schema_title": "analytics/mobile_apps/app_interaction",
        "destination_event_service": "eventgate-analytics-external",
        "topic_prefixes": ["eqiad.", "codfw."],
        "topics": ["eqiad.app_places_interaction", "codfw.app_places_interaction"],
        "canary_events_enabled": True,
        "sample": {"unit": "device", "rate": 1.0},
    },
    "app_donor_experience": {
        "stream": "app_donor_experience",
        "schema_title": "analytics/mobile_apps/app_interaction",
        "destination_event_service": "eventgate-analytics-external",
        "topic_prefixes": ["eqiad.", "codfw."],
        "topics": ["eqiad.app_donor_experience", "codfw.app_donor_experience"],
        "canary_events_enabled": True,
        "sample": {"unit": "device", "rate": 1.0},
    },
    "android.product_metrics.article_link_preview_interaction": {
        "stream": "android.product_metrics.article_link_preview_interaction",
        "schema_title": "analytics/product_metrics/app/base",
        "destination_event_service": "eventgate-analytics-external",
        "topic_prefixes": ["eqiad.", "codfw."],
        "topics": [
            "eqiad.android.product_metrics.article_link_preview_interaction",
            "codfw.android.product_metrics.article_link_preview_interaction",
        ],
        "canary_events_enabled": True,
        "sample": {"unit": "device", "rate": 1.0},
        "producers": {
            "metrics_platform_client": {
                "events": ["linkclick", "navigate", "cancel", "disabled"],
                "provide_values": [
                    "agent_app_install_id",
                    "agent_client_platform_family",
                    "performer_session_id",
                    "mediawiki_database",
                ],
            }
        },
    },
    # Later-ref heartbeat adjacency (Reading Challenge / Test Kitchen instrument).
    # Included so instrument submit contract is explicit — not a bare EventGate POST.
    "apps-widgetchallenge": {
        "stream": "apps-widgetchallenge",
        "schema_title": "analytics/product_metrics/app/base",
        "destination_event_service": "eventgate-analytics-external",
        "topic_prefixes": ["eqiad.", "codfw."],
        "topics": ["eqiad.apps-widgetchallenge", "codfw.apps-widgetchallenge"],
        "canary_events_enabled": True,
        "sample": {"unit": "device", "rate": 1.0},
        "producers": {
            "metrics_platform_client": {
                "events": ["heartbeat"],
                "provide_values": [
                    "agent_app_install_id",
                    "agent_client_platform_family",
                    "performer_session_id",
                ],
            }
        },
    },
}

SCHEMA_BY_STREAM = {
    "app_session": SCHEMA_APP_SESSION,
    "app_places_interaction": SCHEMA_APP_INTERACTION,
    "app_donor_experience": SCHEMA_APP_INTERACTION,
    "android.product_metrics.article_link_preview_interaction": SCHEMA_PRODUCT_METRICS_BASE,
    "apps-widgetchallenge": SCHEMA_PRODUCT_METRICS_BASE,
}

MOBILE_APPS_STREAMS = {"app_session", "app_places_interaction", "app_donor_experience"}
INSTRUMENT_STREAMS = {
    "android.product_metrics.article_link_preview_interaction",
    "apps-widgetchallenge",
}

IMPLEMENTS = [
    "mediawiki-streamconfigs",
    "eventgate-v1-events",
    "eventgate-v1-events-hasty",
    "mobile-apps-app-session",
    "mobile-apps-app-interaction",
    "product-metrics-app-base-instrument",
    "consent-opt-out-suppress",
]


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _http_date(dt: datetime | None = None) -> str:
    return (dt or _utcnow()).strftime("%a, %d %b %Y %H:%M:%S GMT")


def _first(params: dict[str, list[str]], key: str, default: str = "") -> str:
    values = params.get(key) or []
    return unquote_plus(values[0]) if values else default


class EventGateStore:
    """In-memory intake + consent state for one mock process."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.accepted: list[dict[str, Any]] = []
            self.rejected: list[dict[str, Any]] = []
            self.suppressed: list[dict[str, Any]] = []
            self.consent_opt_in = True
            self.request_log: list[dict[str, Any]] = []

    def set_consent(self, opt_in: bool) -> None:
        with self.lock:
            self.consent_opt_in = bool(opt_in)

    def record_request(self, entry: dict[str, Any]) -> None:
        with self.lock:
            self.request_log.append(entry)

    def snapshot(self) -> dict[str, Any]:
        with self.lock:
            return {
                "consent_opt_in": self.consent_opt_in,
                "accepted_count": len(self.accepted),
                "rejected_count": len(self.rejected),
                "suppressed_count": len(self.suppressed),
                "accepted": list(self.accepted),
                "rejected": list(self.rejected),
                "suppressed": list(self.suppressed),
                "request_log": list(self.request_log),
            }


def _schema_of(event: dict[str, Any]) -> str:
    return str(event.get("$schema") or event.get("schema") or "")


def _stream_of(event: dict[str, Any]) -> str:
    meta = event.get("meta")
    if isinstance(meta, dict):
        return str(meta.get("stream") or "")
    return ""


def validate_event(event: Any) -> tuple[bool, str, str]:
    """Return (ok, reason, stream)."""
    if not isinstance(event, dict):
        return False, "event_not_object", ""
    schema = _schema_of(event)
    stream = _stream_of(event)
    if not schema or not stream:
        return False, "missing_schema_or_meta_stream", stream
    if stream not in STREAM_CONFIGS:
        return False, "unknown_stream_not_in_streamconfigs", stream
    expected = SCHEMA_BY_STREAM.get(stream, "")
    # Allow matching schema_title family (version suffix flexible for product_metrics).
    if stream in MOBILE_APPS_STREAMS:
        if schema != expected:
            return False, "schema_mismatch_for_stream", stream
        for required in ("dt", "app_session_id", "app_install_id"):
            if required not in event:
                return False, f"missing_mobile_apps_field:{required}", stream
        if "is_anon" not in event:
            return False, "missing_mobile_apps_field:is_anon", stream
        if stream == "app_session":
            if "length_ms" not in event and "session_data" not in event:
                return False, "app_session_missing_length_or_session_data", stream
        else:
            for required in ("action", "active_interface", "primary_language", "wiki_id", "platform"):
                if required not in event:
                    return False, f"missing_interaction_field:{required}", stream
    elif stream in INSTRUMENT_STREAMS:
        if not schema.startswith("/analytics/product_metrics/app/base/"):
            return False, "instrument_schema_not_product_metrics_app_base", stream
        if "dt" not in event:
            return False, "missing_dt", stream
        if "action" not in event:
            return False, "missing_instrument_action", stream
        # Heartbeat instrument adjacency requires action_source for widget challenge.
        if stream == "apps-widgetchallenge":
            if event.get("action") != "heartbeat":
                return False, "widgetchallenge_action_must_be_heartbeat", stream
            if event.get("action_source") != "widget_challenge":
                return False, "widgetchallenge_missing_action_source", stream
    else:
        return False, "stream_not_in_session_interaction_instrument_subset", stream
    return True, "ok", stream


def intake_events(
    store: EventGateStore, body: Any, *, hasty: bool
) -> tuple[int, dict[str, Any] | None]:
    """Validate + store. Refuses thin bare POST with 400."""
    if body is None or body == "" or body == {} or body == []:
        return 400, {
            "error": "thin_bare_post_refused",
            "info": "EventGate mock requires a non-empty JSON array of events with $schema + meta.stream; stream must exist in streamconfigs.",
        }
    if not isinstance(body, list):
        return 400, {
            "error": "events_must_be_array",
            "info": "POST /v1/events body must be a JSON array of event objects.",
        }
    if len(body) == 0:
        return 400, {
            "error": "thin_bare_post_refused",
            "info": "Empty events array refused (not a valid batch).",
        }

    with store.lock:
        if not store.consent_opt_in:
            for ev in body:
                store.suppressed.append(
                    {
                        "at": _utcnow().isoformat(),
                        "reason": "consent_opt_out",
                        "event": ev if isinstance(ev, dict) else {"raw": ev},
                    }
                )
            # Opt-out: no intake persistence; empty success-shaped response.
            return (202 if hasty else 204), None

        invalid: list[Any] = []
        error: list[Any] = []
        accepted_now: list[dict[str, Any]] = []
        for ev in body:
            ok, reason, stream = validate_event(ev)
            if not ok:
                store.rejected.append({"at": _utcnow().isoformat(), "reason": reason, "event": ev})
                invalid.append(ev if isinstance(ev, dict) else {"raw": ev, "reason": reason})
                continue
            assert isinstance(ev, dict)
            record = {
                "at": _utcnow().isoformat(),
                "stream": stream,
                "schema": _schema_of(ev),
                "hasty": hasty,
                "event": ev,
            }
            store.accepted.append(record)
            accepted_now.append(record)

        if not accepted_now and invalid:
            # Total failure — do not pretend success from thin/invalid posts.
            if hasty:
                return 400, {
                    "error": "all_events_invalid",
                    "invalid": invalid,
                    "info": "Hasty mode still refuses total-invalid / thin posts on this mock.",
                }
            return 400, {"invalid": invalid, "error": error}

        if hasty:
            # Real EventGate hasty: 202 + empty body regardless of partial invalid.
            return 202, None
        if invalid:
            # Partial failure body (non-hasty).
            return 207, {"invalid": invalid, "error": error}
        return 201, None


class EventGateMockHandler(BaseHTTPRequestHandler):
    store: EventGateStore

    def log_message(self, fmt: str, *args: Any) -> None:  # noqa: A003
        return

    def _send(self, status: int, payload: Any = None, *, content_type: str = "application/json") -> None:
        raw = b""
        if payload is not None:
            if isinstance(payload, (dict, list)):
                raw = (json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8")
            elif isinstance(payload, (bytes, bytearray)):
                raw = bytes(payload)
            else:
                raw = str(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Date", _http_date())
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-EventGate-Mock", "analytics-eventgate-mock-v1")
        if raw:
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(raw)))
        else:
            self.send_header("Content-Length", "0")
        self.end_headers()
        if raw:
            self.wfile.write(raw)

    def _read_json(self) -> Any:
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0:
            return None
        raw = self.rfile.read(length)
        if not raw:
            return None
        try:
            return json.loads(raw.decode("utf-8"))
        except json.JSONDecodeError:
            return {"__json_error__": True, "raw": raw.decode("utf-8", errors="replace")}

    def do_GET(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/") or "/"
        qs = parse_qs(parsed.query)

        if path in ("/health", "/"):
            self._send(
                200,
                {
                    "ok": True,
                    "service": "analytics-eventgate-mock-v1",
                    "port": DEFAULT_PORT,
                    "implements": IMPLEMENTS,
                    "streams": sorted(STREAM_CONFIGS.keys()),
                    "consent_opt_in": self.store.consent_opt_in,
                },
            )
            return

        if path == "/mock/intake":
            self._send(200, self.store.snapshot())
            return

        if path == "/mock/consent":
            self._send(200, {"consent_opt_in": self.store.consent_opt_in})
            return

        if path in ("/w/api.php", "/api.php"):
            action = _first(qs, "action")
            if action == "streamconfigs":
                # Mirror Service.kt constraints filter; mock only serves analytics-external subset.
                constraints = _first(qs, "constraints")
                streams = dict(STREAM_CONFIGS)
                if constraints and "eventgate-analytics-external" not in constraints:
                    streams = {
                        k: v
                        for k, v in streams.items()
                        if v.get("destination_event_service") == constraints.split("=", 1)[-1]
                    }
                self._send(200, {"streams": streams})
                return
            self._send(
                400,
                {
                    "error": {
                        "code": "badvalue",
                        "info": f"Unrecognized action={action or '(missing)'} on EventGate mock (streamconfigs only).",
                    }
                },
            )
            return

        self._send(404, {"error": "not_found", "path": path})

    def do_PUT(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/") or "/"
        if path == "/mock/consent":
            body = self._read_json()
            if not isinstance(body, dict) or "consent_opt_in" not in body:
                self._send(400, {"error": "expected_json_object_with_consent_opt_in"})
                return
            self.store.set_consent(bool(body["consent_opt_in"]))
            self._send(200, {"consent_opt_in": self.store.consent_opt_in})
            return
        self._send(404, {"error": "not_found", "path": path})

    def do_POST(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/") or "/"
        qs = parse_qs(parsed.query)

        if path == "/mock/reset":
            self.store.reset()
            self._send(200, {"reset": True, "consent_opt_in": self.store.consent_opt_in})
            return

        if path == "/mock/consent":
            body = self._read_json()
            if not isinstance(body, dict) or "consent_opt_in" not in body:
                self._send(400, {"error": "expected_json_object_with_consent_opt_in"})
                return
            self.store.set_consent(bool(body["consent_opt_in"]))
            self._send(200, {"consent_opt_in": self.store.consent_opt_in})
            return

        if path == "/v1/events":
            hasty = _first(qs, "hasty", "").lower() in ("1", "true", "yes")
            body = self._read_json()
            self.store.record_request(
                {
                    "at": _utcnow().isoformat(),
                    "path": self.path,
                    "hasty": hasty,
                    "consent_opt_in": self.store.consent_opt_in,
                    "body_type": type(body).__name__,
                    "count": len(body) if isinstance(body, list) else None,
                }
            )
            if isinstance(body, dict) and body.get("__json_error__"):
                self._send(
                    400,
                    {
                        "error": "invalid_json",
                        "info": "thin/invalid JSON body refused",
                    },
                )
                return
            status, payload = intake_events(self.store, body, hasty=hasty)
            self._send(status, payload)
            return

        self._send(404, {"error": "not_found", "path": path})


def start_server(
    host: str = DEFAULT_HOST, port: int = DEFAULT_PORT, store: EventGateStore | None = None
) -> tuple[ThreadingHTTPServer, threading.Thread, EventGateStore]:
    store = store or EventGateStore()

    class BoundHandler(EventGateMockHandler):
        pass

    BoundHandler.store = store
    server = ThreadingHTTPServer((host, port), BoundHandler)
    thread = threading.Thread(target=server.serve_forever, name="eventgate-mock", daemon=True)
    thread.start()
    # Brief settle for bind.
    time.sleep(0.05)
    return server, thread, store


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    server, _thread, _store = start_server(args.host, args.port)
    bound = server.server_address[1]
    print(
        json.dumps(
            {
                "service": "analytics-eventgate-mock-v1",
                "endpoint": f"http://{args.host}:{bound}",
                "implements": IMPLEMENTS,
                "streams": sorted(STREAM_CONFIGS.keys()),
                "agentResult": False,
                "fullClientParity": False,
                "dualNativePass": False,
            },
            ensure_ascii=False,
        ),
        flush=True,
    )
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        pass
    finally:
        server.shutdown()
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
