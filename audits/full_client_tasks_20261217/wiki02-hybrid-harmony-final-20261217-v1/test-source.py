"""Real-emulator Harmony final leg runner for wikipedia-android / 02_hybrid_search.

Runs against the full Wikipedia Harmony HAP built with product profile `later_ref`
(hybrid_search unlocked, matching r/50574-r-2026-03-20 / 2c086856).

Strict cleanup: never copies subject.hap into evidence, keeps only key layout/PNG
artifacts, deletes remote screenshots, and uninstalls bundle on exit.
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
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin


def _start_mock_server(host: str = "127.0.0.1", port: int = 18765) -> tuple[http.server.ThreadingHTTPServer, list[str]]:
    seen_paths: list[str] = []

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, format: str, *args) -> None:  # noqa: A002
            return

        def do_GET(self) -> None:  # noqa: N802
            seen_paths.append(self.path)
            parsed = urllib.parse.urlparse(self.path)
            if parsed.path.endswith("/feed/configuration"):
                body = {"androidv1": {"hybridSearchEnabled": True, "disableReadingListSync": False}}
            elif "/feed/featured/" in parsed.path:
                body = {"tfa": None, "mostread": None, "news": [], "image": None, "onthisday": []}
            elif parsed.path.endswith("/w/api.php"):
                qs = urllib.parse.parse_qs(parsed.query)
                if qs.get("generator") in (["search"], ["prefixsearch"]) or qs.get("list") == ["search"]:
                    body = {
                        "batchcomplete": "",
                        "query": {
                            "pages": [
                                {"pageid": 101, "ns": 0, "title": "Paris", "index": 1, "description": "Capitale de la France"},
                                {"pageid": 102, "ns": 0, "title": "Étoile", "index": 2, "description": "Objet céleste"},
                                {"pageid": 103, "ns": 0, "title": "Scintillation (étoile)", "index": 3, "description": "Phénomène optique"},
                            ]
                        },
                    }
                else:
                    body = {"batchcomplete": "", "query": {}}
            else:
                body = {}
            raw = json.dumps(body).encode("utf8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

    server = http.server.ThreadingHTTPServer((host, port), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, seen_paths


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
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

    binary = str(hdc_bin())
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()

    report: dict = {
        "schemaVersion": 1,
        "kind": "full-client-real-ui-regression",
        "platform": "harmony",
        "projectId": "wikipedia-android",
        "taskId": "02_hybrid_search",
        "role": "final",
        "fullApplication": True,
        "productIntegration": True,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "androidRef": "r/50574-r-2026-03-20",
        "androidCommit": "2c086856d4840f854fb9fb456ae3b4db055f1183",
        "productProfile": "later_ref",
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
            capture_output=True,
            text=True,
            encoding="utf8",
            errors="replace",
            timeout=timeout,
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
                launch_out = soft("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility")
                report.setdefault("launchRetries", []).append(launch_out.strip())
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
        for _ in range(12):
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

    def configure_french(tag: str) -> None:
        tap("nav-more", f"{tag}-more")
        wait_for("settings", timeout=30)
        tap("settings", f"{tag}-settings")
        wait_for("save-settings", timeout=30)
        assert reveal("settings-add-language", up=False), "settings-add-language not reachable"
        tap("settings-add-language", f"{tag}-add-fr", action_type="inputText", text_value="fr", replace_text=True, hide_keyboard=True)
        assert reveal("language-add", up=False), "language-add not reachable"
        tap("language-add", f"{tag}-confirm-fr")
        wait_for("language-remove-fr", timeout=20)
        assert reveal("settings-language", up=True) or reveal("settings-language", up=False), "settings-language not reachable"
        tap("settings-language", f"{tag}-set-fr", action_type="inputText", text_value="fr", replace_text=True, hide_keyboard=True)
        assert reveal("save-settings", up=True) or reveal("save-settings", up=False), "save-settings not reachable"
        tap("save-settings", f"{tag}-save")
        time.sleep(1.5)
        tap("nav-search", f"{tag}-search")
        wait_for("search-input", timeout=30)

    def select_language(label: str, name: str) -> None:
        payload_now = dump(None)
        if label in payload_now and "search-hybrid" in payload_now:
            return
        tap("search-language", f"{name}-open")
        time.sleep(0.4)
        rows = attributes(dump(None))
        matches = [r for r in rows if r.get("text") == label and r.get("visible") == "true"]
        assert matches, f"Language option missing: {label}"
        x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", matches[0]["bounds"]))
        command("shell", "uitest", "uiInput", "click", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({"step": f"{name}-pick", "text": label, "bounds": matches[0]["bounds"], "performed": True})
        time.sleep(0.8)

    def screenshot(local_name: str) -> None:
        remote = f"/data/local/tmp/ltb-wiki02-hm-{os.getpid()}.png"
        command("shell", "uitest", "screenCap", "-p", remote)
        command("file", "recv", remote, str(out / f"{local_name}.png"))
        soft("shell", "rm", "-f", remote)

    server, mock_paths = _start_mock_server("127.0.0.1", args.mock_port)
    lock_f = lock_path("ltb-arkts-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            (out / "failure.json").unlink(missing_ok=True)
            (out / "failure.png").unlink(missing_ok=True)
            (out / "failure-hilog.txt").unlink(missing_ok=True)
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
            rport_out = command("rport", f"tcp:{args.mock_port}", f"tcp:{args.mock_port}")
            report["rportOutput"] = rport_out.strip()

            command("shell", "aa", "force-stop", args.bundle)
            report["launchOutput"] = command("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility").strip()
            wait_for("home-search", timeout=120, save_name="harmony-explore-ready")

            configure_french("init")

            for attempt in range(3):
                select_language("French (fr)", f"fr-lang-{attempt}")
                payload = dump(None)
                if "search-hybrid" in payload:
                    break
                # Reset app storage if random A/B test assigned control group
                command("shell", "bm", "clean", "-n", args.bundle, "-d")
                command("shell", "aa", "force-stop", args.bundle)
                command("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility")
                wait_for("home-search", timeout=120)
                configure_french(f"retry-{attempt}")

            wait_for("search-hybrid", timeout=30, save_name="harmony-hybrid-toggle")
            tap("search-hybrid", "enable-hybrid-toggle")
            time.sleep(0.5)
            tap("search-input", "query-paris", action_type="inputText", text_value="Paris", replace_text=True, hide_keyboard=True)
            wait_for("search-hybrid-start", timeout=20)
            tap("search-hybrid-start", "start-hybrid-search")

            deadline = time.monotonic() + 90
            final_payload = ""
            while time.monotonic() < deadline:
                final_payload = dump(None)
                if "search-hybrid-status" in final_payload or "search-hybrid-section-lexical" in final_payload or "search-hybrid-lex-0" in final_payload:
                    break
                if "search-hybrid-retry" in final_payload and "Hybrid error" in final_payload:
                    break
                time.sleep(1.5)

            (out / "harmony-hybrid-final.json").write_text(final_payload, encoding="utf8")
            screenshot("harmony-hybrid-final")

            has_toggle = "search-hybrid" in final_payload
            has_status = "search-hybrid-status" in final_payload
            has_lexical = "search-hybrid-section-lexical" in final_payload or "search-hybrid-lex-0" in final_payload
            has_optout = "search-hybrid-optout" in final_payload
            assert has_toggle and (has_status or has_lexical), "Hybrid search UI did not activate on Harmony final"

            # Exercise opt-out button cleanly if visible
            optout_worked = False
            if has_optout:
                reveal("search-hybrid-optout", up=False)
                tap("search-hybrid-optout", "tap-optout")
                time.sleep(1.0)
                after_optout = dump("harmony-after-optout")
                optout_worked = "search-hybrid-status" not in after_optout

            report["checks"] = {
                "hybridTogglePresent": has_toggle,
                "hybridStatusPresent": has_status,
                "hybridLexicalOrResultsPresent": has_lexical,
                "hybridOptOutWorked": optout_worked,
            }
            report["passed"] = True

        except Exception as err:
            report["error"] = f"{type(err).__name__}: {err}"
            try:
                dump("failure")
                screenshot("failure")
                hilog_raw = soft("shell", "hilog", "-x", timeout=20)
                lines = [ln for ln in hilog_raw.splitlines() if re.search(r"wikipedia|EntryAbility|JsError|cppcrash|ArkRuntime|Hybrid", ln, re.I)]
                (out / "failure-hilog.txt").write_text("\n".join(lines[-120:]), encoding="utf8")
            except Exception:
                pass
            raise
        finally:
            report["mockRequestsCount"] = len(mock_paths)
            report["mockRequestSample"] = mock_paths[:20]
            soft("rport", "remove", f"tcp:{args.mock_port}", f"tcp:{args.mock_port}")
            server.shutdown()
            server.server_close()
            soft("shell", "aa", "force-stop", args.bundle)
            soft("uninstall", args.bundle)
            report["uninstalled"] = True
            assert not list(out.glob("*.hap")), "No HAP files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
