#!/usr/bin/env python3
"""Path-routing reverse proxy: MediaWiki + ReadingLists mock on one loopback port.

Android integration APK binds WikiSite to http://localhost and uses
adb reverse tcp:80 -> <hostPort>. Stock MW on :18765 lacks ReadingLists;
this router keeps MW/API traffic on :18765 while forwarding
/api/rest_v1/data/lists* (and /w/rest.php/readinglists/*) to the
readinglists mock on :18772.

Host harness only — does not invent dual_pass. Clients still talk to
localhost; evidence remains mock_pass when RL traffic hits the mock.
"""
from __future__ import annotations

import argparse
import http.client
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Iterable

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18776
MW_HOST = "127.0.0.1"
MW_PORT = 18765
RL_HOST = "127.0.0.1"
RL_PORT = 18772
RL_PREFIXES = (
    "/api/rest_v1/data/lists",
    "/w/rest.php/readinglists/",
)


def _is_readinglists(path: str) -> bool:
    path_only = path.split("?", 1)[0]
    for prefix in RL_PREFIXES:
        if path_only == prefix.rstrip("/") or path_only.startswith(prefix):
            return True
    return False


def _hop_by_hop() -> set[str]:
    return {
        "connection",
        "keep-alive",
        "proxy-authenticate",
        "proxy-authorization",
        "te",
        "trailers",
        "transfer-encoding",
        "upgrade",
        "host",
        "content-length",
    }


class Router(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    mw_host = MW_HOST
    mw_port = MW_PORT
    rl_host = RL_HOST
    rl_port = RL_PORT

    def log_message(self, fmt: str, *args) -> None:  # noqa: ANN002
        sys.stderr.write("[mw-rl-router] " + (fmt % args) + "\n")

    def _proxy(self, method: str) -> None:
        target_host = self.rl_host if _is_readinglists(self.path) else self.mw_host
        target_port = self.rl_port if _is_readinglists(self.path) else self.mw_port
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length > 0 else None
        conn = http.client.HTTPConnection(target_host, target_port, timeout=60)
        headers = {k: v for k, v in self.headers.items() if k.lower() not in _hop_by_hop()}
        headers["Host"] = f"{target_host}:{target_port}"
        try:
            conn.request(method, self.path, body=body, headers=headers)
            resp = conn.getresponse()
            payload = resp.read()
            self.send_response(resp.status, resp.reason)
            skip = _hop_by_hop() | {"date"}
            for key, value in resp.getheaders():
                if key.lower() in skip:
                    continue
                self.send_header(key, value)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("X-LTB-Router-Upstream", f"{target_host}:{target_port}")
            self.end_headers()
            if method != "HEAD":
                self.wfile.write(payload)
        finally:
            conn.close()

    def do_GET(self) -> None:  # noqa: N802
        if self.path in ("/", "/health", "/healthz"):
            body = (
                b'{"ok":true,"service":"mw-readinglists-router",'
                b'"mw":"http://127.0.0.1:18765","readinglists":"http://127.0.0.1:18772"}'
            )
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        self._proxy("GET")

    def do_POST(self) -> None:  # noqa: N802
        self._proxy("POST")

    def do_PUT(self) -> None:  # noqa: N802
        self._proxy("PUT")

    def do_DELETE(self) -> None:  # noqa: N802
        self._proxy("DELETE")

    def do_HEAD(self) -> None:  # noqa: N802
        self._proxy("HEAD")

    def do_OPTIONS(self) -> None:  # noqa: N802
        self._proxy("OPTIONS")


def main(argv: Iterable[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="MW + ReadingLists path router")
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--mw-host", default=MW_HOST)
    parser.add_argument("--mw-port", type=int, default=MW_PORT)
    parser.add_argument("--rl-host", default=RL_HOST)
    parser.add_argument("--rl-port", type=int, default=RL_PORT)
    args = parser.parse_args(list(argv) if argv is not None else None)
    Router.mw_host = args.mw_host
    Router.mw_port = args.mw_port
    Router.rl_host = args.rl_host
    Router.rl_port = args.rl_port
    server = ThreadingHTTPServer((args.host, args.port), Router)
    print(
        f"mw-readinglists-router on http://{args.host}:{args.port} "
        f"(mw={args.mw_host}:{args.mw_port} rl={args.rl_host}:{args.rl_port})",
        flush=True,
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
