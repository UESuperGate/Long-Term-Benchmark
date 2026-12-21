#!/usr/bin/env python3
"""Controlled deterministic local Telegram MTProto/HTTP gateway for Phase 2 & 3 verification."""

from __future__ import annotations

import argparse
import json
import threading
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parents[1]


def initial_state() -> dict[str, Any]:
    return {
        "topics": [
            {"topicId": 1, "title": "General", "pinned": False, "closed": False, "unreadCount": 2},
            {"topicId": 2, "title": "Announcements", "pinned": True, "closed": False, "unreadCount": 0},
        ],
        "autoDeleteDays": 0,
        "translateEnabled": True,
        "folders": [{"slug": "work", "title": "Work", "chatIds": ["c1", "c2"]}],
        "channelBoosts": {"ch_main": 3},
        "unconfirmedAuths": [{"hash": "h1", "device": "Pixel 8", "location": "Berlin"}],
        "savedTags": {"work": 2, "travel": 1},
        "businessLinks": [],
        "starsBalance": 250,
        "giftsCatalog": [{"id": "g_star", "priceStars": 50, "limitedRemaining": 10}],
        "reports": [],
    }


class GatewayState:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.data = initial_state()

    def reset(self) -> dict[str, Any]:
        with self.lock:
            self.data = initial_state()
            return {"ok": True, "reset": True}

    def handle_rpc(self, method: str, payload: dict[str, Any], force_fail: bool = False) -> tuple[int, dict[str, Any]]:
        if force_fail:
            return 503, {"ok": False, "error": "INJECTED_TRANSIENT_FAILURE", "method": method}
        with self.lock:
            if method == "channels.getForumTopics":
                return 200, {"ok": True, "topics": self.data["topics"]}
            if method == "messages.setDefaultHistoryTTL":
                days = int(payload.get("days", 0))
                if days < 0 or days > 365:
                    return 400, {"ok": False, "error": "TTL_OUT_OF_RANGE"}
                self.data["autoDeleteDays"] = days
                return 200, {"ok": True, "autoDeleteDays": days}
            if method == "messages.translateText":
                texts = payload.get("texts", [])
                return 200, {"ok": True, "translated": [f"[en] {t}" for t in texts]}
            if method == "chatlists.checkChatlistInvite":
                return 200, {"ok": True, "folders": self.data["folders"]}
            if method == "premium.applyBoost":
                cid = str(payload.get("channelId", "ch_main"))
                self.data["channelBoosts"][cid] = self.data["channelBoosts"].get(cid, 0) + 1
                return 200, {"ok": True, "channelId": cid, "boosts": self.data["channelBoosts"][cid]}
            if method == "account.confirmPasswordAuth":
                h = str(payload.get("hash", ""))
                self.data["unconfirmedAuths"] = [a for a in self.data["unconfirmedAuths"] if a["hash"] != h]
                return 200, {"ok": True, "remaining": len(self.data["unconfirmedAuths"])}
            if method == "messages.getSavedDialogs":
                return 200, {"ok": True, "tags": self.data["savedTags"]}
            if method == "account.createBusinessChatLink":
                slug = str(payload.get("slug", "")).strip()
                if not slug:
                    return 400, {"ok": False, "error": "EMPTY_SLUG"}
                self.data["businessLinks"].append({"slug": slug, "prefill": payload.get("prefill", "")})
                return 200, {"ok": True, "links": self.data["businessLinks"]}
            if method == "payments.getStarsStatus":
                return 200, {"ok": True, "balance": self.data["starsBalance"]}
            if method == "payments.sendStarGift":
                gid = str(payload.get("giftId", "g_star"))
                for g in self.data["giftsCatalog"]:
                    if g["id"] == gid and g["limitedRemaining"] > 0 and self.data["starsBalance"] >= g["priceStars"]:
                        g["limitedRemaining"] -= 1
                        self.data["starsBalance"] -= g["priceStars"]
                        return 200, {"ok": True, "balance": self.data["starsBalance"], "remaining": g["limitedRemaining"]}
                return 400, {"ok": False, "error": "GIFT_UNAVAILABLE_OR_INSUFFICIENT_STARS"}
            if method == "messages.report":
                self.data["reports"].append({"target": payload.get("target"), "reason": payload.get("reason")})
                return 200, {"ok": True, "reportCount": len(self.data["reports"])}
            return 404, {"ok": False, "error": "UNKNOWN_METHOD", "method": method}


def make_handler(gw: GatewayState) -> type[BaseHTTPRequestHandler]:
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, _fmt: str, *_args: Any) -> None:
            return

        def _send_json(self, code: int, obj: dict[str, Any]) -> None:
            raw = json.dumps(obj, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self) -> None:
            parsed = urlparse(self.path)
            if parsed.path == "/health":
                self._send_json(200, {"ok": True, "service": "telegram-local-gateway"})
                return
            self._send_json(404, {"ok": False, "error": "NOT_FOUND"})

        def do_POST(self) -> None:
            parsed = urlparse(self.path)
            qs = parse_qs(parsed.query)
            length = int(self.headers.get("Content-Length", "0"))
            body = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
            payload = json.loads(body) if body.strip() else {}
            if parsed.path == "/reset":
                self._send_json(200, gw.reset())
                return
            if parsed.path.startswith("/mtproto/"):
                method = parsed.path[len("/mtproto/"):]
                force_fail = qs.get("fail", ["0"])[0] == "1"
                code, resp = gw.handle_rpc(method, payload, force_fail=force_fail)
                self._send_json(code, resp)
                return
            self._send_json(404, {"ok": False, "error": "NOT_FOUND"})

    return Handler


def run_smoke_test(output_path: Path | None) -> dict[str, Any]:
    gw = GatewayState()
    server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(gw))
    port = server.server_address[1]
    t = threading.Thread(target=server.serve_forever, daemon=True)
    t.start()

    def call(method: str, path: str, payload: dict[str, Any] | None = None) -> tuple[int, dict[str, Any]]:
        data = json.dumps(payload).encode("utf-8") if payload is not None else None
        req = urllib.request.Request(
            f"http://127.0.0.1:{port}{path}",
            data=data,
            method=method,
            headers={"Content-Type": "application/json"} if data is not None else {},
        )
        try:
            with urllib.request.urlopen(req, timeout=5) as resp:
                return resp.status, json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as err:
            return err.code, json.loads(err.read().decode("utf-8"))

    checks: list[dict[str, Any]] = []
    try:
        st, r = call("GET", "/health")
        checks.append({"name": "health", "passed": st == 200 and r.get("ok") is True, "resp": r})
        for name, path, payload, exp_code in [
            ("tg01_topics", "/mtproto/channels.getForumTopics", {}, 200),
            ("tg01_autodelete", "/mtproto/messages.setDefaultHistoryTTL", {"days": 7}, 200),
            ("tg02_translate", "/mtproto/messages.translateText", {"texts": ["hola"]}, 200),
            ("tg03_folders", "/mtproto/chatlists.checkChatlistInvite", {}, 200),
            ("tg04_boost", "/mtproto/premium.applyBoost", {"channelId": "ch_main"}, 200),
            ("tg04_unconfirmed_auth", "/mtproto/account.confirmPasswordAuth", {"hash": "h1"}, 200),
            ("tg05_saved_tags", "/mtproto/messages.getSavedDialogs", {}, 200),
            ("tg06_business_link", "/mtproto/account.createBusinessChatLink", {"slug": "support", "prefill": "Hi"}, 200),
            ("tg07_stars_balance", "/mtproto/payments.getStarsStatus", {}, 200),
            ("tg08_send_gift", "/mtproto/payments.sendStarGift", {"giftId": "g_star"}, 200),
            ("tg08_report", "/mtproto/messages.report", {"target": "story_9", "reason": "spam"}, 200),
            ("fault_injection", "/mtproto/messages.translateText?fail=1", {"texts": ["hola"]}, 503),
        ]:
            code, resp = call("POST", path, payload)
            checks.append({"name": name, "passed": code == exp_code, "status": code, "resp": resp})
    finally:
        server.shutdown()
        server.server_close()

    report = {
        "schemaVersion": 1,
        "service": "telegram-local-gateway",
        "totalChecks": len(checks),
        "passedChecks": sum(1 for c in checks if c["passed"]),
        "allPassed": all(c["passed"] for c in checks),
        "checks": checks,
    }
    if output_path is not None:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--serve", action="store_true")
    parser.add_argument("--port", type=int, default=18099)
    parser.add_argument("--smoke-test", action="store_true")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    if args.smoke_test:
        res = run_smoke_test(args.output)
        print(json.dumps({"totalChecks": res["totalChecks"], "passedChecks": res["passedChecks"], "allPassed": res["allPassed"]}, indent=2))
        return 0 if res["allPassed"] else 2

    gw = GatewayState()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(gw))
    print(f"Telegram local gateway listening on http://127.0.0.1:{args.port}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
