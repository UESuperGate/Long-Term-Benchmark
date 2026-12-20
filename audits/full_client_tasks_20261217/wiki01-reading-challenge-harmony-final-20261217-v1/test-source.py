"""Real-emulator 4-way Harmony leg runner for wikipedia-android / 01_reading_challenge.

Runs either:
  --role base  (r/50579-r-2026-04-14 / b74f202c): built with `first_version` profile; verifies Reading Challenge entry is absent.
  --role final (r/50585-r-2026-05-06 / f730d597): built with `later_ref` profile; opens Reading Challenge and verifies state/streak/widget controls.
"""
from __future__ import annotations

import argparse
import hashlib
import http.server
import json
import os
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

ROLE_META = {
    "base": {
        "androidRef": "r/50579-r-2026-04-14",
        "androidCommit": "b74f202c37c50d9136a6bc9b632b47336ad21645",
        "productProfile": "first_version",
    },
    "final": {
        "androidRef": "r/50585-r-2026-05-06",
        "androidCommit": "f730d59705224aca1c8d96a6dfec3cf46264abde",
        "productProfile": "later_ref",
    },
}


def _start_mock_server(host: str = "127.0.0.1", port: int = 18765) -> http.server.ThreadingHTTPServer:
    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, format: str, *args) -> None:  # noqa: A002
            return

        def do_GET(self) -> None:  # noqa: N802
            if self.path.endswith("/feed/configuration"):
                body = {"androidv1": {"hybridSearchEnabled": False, "disableReadingListSync": False}}
            elif "/feed/featured/" in self.path:
                body = {"tfa": None, "mostread": None, "news": [], "image": None, "onthisday": []}
            else:
                body = {"batchcomplete": "", "query": {}}
            raw = json.dumps(body).encode("utf8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

    server = http.server.ThreadingHTTPServer((host, port), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--role", choices=["base", "final"], required=True)
    parser.add_argument("--hap", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="127.0.0.1:15555")
    parser.add_argument("--bundle", default="org.wikipedia.harmony.integration")
    parser.add_argument("--mock-port", type=int, default=18765)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    hap = args.hap.resolve()
    assert hap.is_file(), f"HAP not found: {hap}"

    meta = ROLE_META[args.role]
    binary = str(hdc_bin())
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()

    report: dict = {
        "schemaVersion": 1,
        "kind": "full-client-real-ui-regression",
        "platform": "harmony",
        "projectId": "wikipedia-android",
        "taskId": "01_reading_challenge",
        "role": args.role,
        "fullApplication": True,
        "productIntegration": True,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "androidRef": meta["androidRef"],
        "androidCommit": meta["androidCommit"],
        "productProfile": meta["productProfile"],
        "serial": args.serial,
        "passed": False,
        "artifact": {
            "sha256": digest,
            "bytes": hap.stat().st_size,
            "path": str(hap.relative_to(ROOT)).replace("\\", "/") if hap.is_relative_to(ROOT) else str(hap),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    def command(*values: str, timeout: int = 90) -> str:
        result = subprocess.run(
            [binary, "-t", args.serial, *values],
            capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout,
        )
        if result.returncode or "[Fail]" in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def soft(*values: str, timeout: int = 45) -> str:
        try:
            return command(*values, timeout=timeout)
        except Exception as err:
            return str(err)

    def dump(save_name: str | None = None) -> str:
        remote = None
        for _ in range(5):
            response = command("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", response)
            if m:
                remote = m.group()
                break
            time.sleep(1.0)
        assert remote, "No UI hierarchy from uitest dumpLayout"
        payload = command("shell", "cat", remote)
        if save_name:
            (out / f"{save_name}.json").write_text(payload, encoding="utf8")
        return payload

    def attributes(payload: str) -> list[dict]:
        def walk(node: dict):
            yield node.get("attributes", {})
            for child in node.get("children", []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def tap(control: str, name: str, **kwargs) -> None:
        tmp_json = out / f"_tmp_{name}.json"
        res = tap_control(binary, args.serial, control, name, tmp_json, **kwargs)
        tmp_json.unlink(missing_ok=True)
        report["steps"].append(res)
        assert res["performed"], res
        time.sleep(0.5)

    def wait_for(control: str, timeout: int = 90, save_name: str | None = None) -> str:
        deadline = time.monotonic() + timeout
        desktop_retries = 0
        while time.monotonic() < deadline:
            payload = dump(None)
            if "ScreenLockRootComponent" in payload:
                soft("shell", "power-shell", "wakeup")
                soft("shell", "uitest", "uiInput", "swipe", "540", "1900", "540", "500", "500")
                time.sleep(2.5)
                continue
            if "SCBDesktop" in payload and desktop_retries < 3:
                desktop_retries += 1
                soft("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility")
                time.sleep(2.0)
                continue
            if control in payload:
                if save_name:
                    (out / f"{save_name}.json").write_text(payload, encoding="utf8")
                return payload
            if "onboarding-skip" in payload:
                tap("onboarding-skip", "skip-onboarding")
            time.sleep(1.0)
        raise AssertionError(f"Timed out waiting for {control}")

    def reveal(control: str, up: bool = False) -> bool:
        for _ in range(14):
            rows = attributes(dump(None))
            if any(r.get("id") == control and r.get("visible") == "true" for r in rows):
                return True
            scrolls = [r for r in rows if r.get("type") == "Scroll" and r.get("visible") == "true"]
            if not scrolls:
                return False
            x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", scrolls[0]["bounds"]))
            cx = (x1 + x2) // 2
            if up:
                command("shell", "uitest", "uiInput", "swipe", str(cx), str(y1 + 140), str(cx), str(y2 - 140), "500")
            else:
                command("shell", "uitest", "uiInput", "swipe", str(cx), str(y2 - 140), str(cx), str(y1 + 140), "500")
            time.sleep(0.4)
        return False

    def screenshot(local_name: str) -> None:
        remote = f"/data/local/tmp/ltb-wiki01-hm-{os.getpid()}.png"
        command("shell", "uitest", "screenCap", "-p", remote)
        command("file", "recv", remote, str(out / f"{local_name}.png"))
        soft("shell", "rm", "-f", remote)

    server = _start_mock_server("127.0.0.1", args.mock_port)
    lock_f = lock_path("ltb-arkts-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            (out / "failure.json").unlink(missing_ok=True)
            (out / "failure.png").unlink(missing_ok=True)
            soft("shell", "power-shell", "wakeup")
            soft("shell", "power-shell", "set-mode", "602")
            for _ in range(2):
                if "ScreenLockRootComponent" not in dump(None):
                    break
                soft("shell", "uitest", "uiInput", "swipe", "540", "1900", "540", "500", "500")
                time.sleep(2.5)
            soft("uninstall", args.bundle)
            install_out = command("install", "-r", str(hap), timeout=180)
            report["installOutput"] = install_out.strip()
            soft("fport", "rm", f"tcp:{args.mock_port}", f"tcp:{args.mock_port}")
            rport_out = soft("rport", f"tcp:{args.mock_port}", f"tcp:{args.mock_port}")
            if "[Fail]" in rport_out and f"tcp:{args.mock_port}" not in soft("fport", "ls"):
                raise RuntimeError(rport_out)
            command("shell", "aa", "force-stop", args.bundle)
            command("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility")
            wait_for("home-search", timeout=120, save_name="harmony-explore-ready")

            tap("nav-more", "open-more")
            wait_for("settings", timeout=30)

            if args.role == "base":
                found_challenge = reveal("reading-challenge", up=False)
                menu_payload = dump("harmony-base-more-menu")
                screenshot("harmony-base-more-menu")
                assert not found_challenge and "reading-challenge" not in menu_payload, (
                    "reading-challenge must be gated off in base first_version profile"
                )
                report["checks"] = {
                    "moreMenuReachable": True,
                    "readingChallengeEntryAbsent": True,
                }
                report["passed"] = True
            else:
                assert reveal("reading-challenge", up=False), "reading-challenge entry missing in later_ref More menu"
                tap("reading-challenge", "open-reading-challenge")
                wait_for("challenge-label", timeout=40, save_name="harmony-reading-challenge")
                screen_payload = dump("harmony-reading-challenge-final")
                screenshot("harmony-reading-challenge-final")
                assert "challenge-state" in screen_payload
                assert "challenge-streak" in screen_payload
                assert "challenge-widget" in screen_payload
                report["checks"] = {
                    "readingChallengeEntryPresent": True,
                    "challengeLabelPresent": True,
                    "challengeStateAndStreakPresent": True,
                    "challengeWidgetPresent": True,
                }
                report["passed"] = True
        except Exception as err:
            report["error"] = f"{type(err).__name__}: {err}"
            try:
                dump("failure")
                screenshot("failure")
            except Exception:
                pass
            raise
        finally:
            soft("fport", "rm", f"tcp:{args.mock_port}", f"tcp:{args.mock_port}")
            server.shutdown()
            server.server_close()
            soft("shell", "aa", "force-stop", args.bundle)
            soft("uninstall", args.bundle)
            report["uninstalled"] = True
            assert not list(out.glob("*.hap")), "No HAP files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
