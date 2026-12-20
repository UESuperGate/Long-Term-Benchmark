"""WordPress HarmonyOS P0 failure & recovery verification (`WordPress.application_root.failure.recovery`).

Installs HAP (never copying HAP binary into audits/), launches WordPress, submits unreachable
loopback URL `http://127.0.0.1:19999` + credentials to verify explicit `#error` surfaces without
crash, then starts a loopback XML-RPC discovery/site server on 127.0.0.1:18787 with `hdc rport`,
replaces `site-address` with `http://127.0.0.1:18787`, clicks `login`, verifies dashboard recovery
(`posts`, `comments`, `media`), then force-stops and uninstalls cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

PORT = 18787
REQUIRED_METHODS = [
    "wp.getProfile", "wp.getUsersBlogs", "wp.getPage", "wp.getCommentStatusList",
    "wp.newComment", "wp.editComment", "wp.deleteComment", "wp.getComments",
    "wp.getComment", "wp.getOptions", "wp.uploadFile", "wp.newCategory",
    "wp.getTags", "wp.getCategories", "wp.editPage", "wp.deletePage",
    "wp.newPage", "wp.getPages",
]


class XmlRpcHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        return

    def do_POST(self) -> None:  # noqa: N802
        length = int(self.headers.get("Content-Length", "0") or "0")
        raw = self.rfile.read(length).decode("utf-8", errors="replace")
        tree = ET.fromstring(raw)
        method = tree.findtext("methodName") or ""
        if method == "system.listMethods":
            values = "".join(f"<value><string>{m}</string></value>" for m in REQUIRED_METHODS)
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value><array><data>{values}</data></array></value></param></params></methodResponse>'
        elif method == "wp.getUsersBlogs":
            xml = (
                '<?xml version="1.0"?><methodResponse><params><param><value><array><data>'
                "<value><struct>"
                "<member><name>blogid</name><value><string>1</string></value></member>"
                "<member><name>blogName</name><value><string>LTB Loopback Site</string></value></member>"
                f"<member><name>url</name><value><string>http://127.0.0.1:{PORT}</string></value></member>"
                f"<member><name>xmlrpc</name><value><string>http://127.0.0.1:{PORT}/xmlrpc.php</string></value></member>"
                "<member><name>isAdmin</name><value><boolean>1</boolean></value></member>"
                "</struct></value>"
                "</data></array></value></param></params></methodResponse>"
            )
        else:
            xml = '<?xml version="1.0"?><methodResponse><params><param><value><boolean>1</boolean></value></param></params></methodResponse>'
        data = xml.encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/xml; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--serial", default="127.0.0.1:5555")
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())

    binary = str(hdc_bin())
    bundle = "org.wordpress.harmony.baseline"
    hap = ROOT / "clients/wordpress-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap"
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()

    report: dict[str, object] = {
        "schemaVersion": 1,
        "kind": "shared-client-real-ui-regression",
        "platform": "harmony",
        "feature": "wordpress-application-root-failure-recovery",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "wordpress-android-failure-recovery-20261217-v1",
        "behaviors": {
            "failureSurfaced": False,
            "recoveryVerified": False,
        },
        "steps": [],
        "passed": False,
        "verdict": "FAIL",
        "artifact": {
            "sha256": digest,
            "bytes": hap.stat().st_size,
            "rebuildPath": str(hap.relative_to(ROOT)).replace("\\", "/"),
            "copiedToEvidence": False,
        },
    }

    def command(*values: str, timeout: int = 90) -> str:
        res = subprocess.run(
            [binary, "-t", args.serial, *values],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
        if res.returncode or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> str:
        for _ in range(5):
            resp = command("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", resp)
            if m:
                payload = command("shell", "cat", m.group())
                command("shell", "rm", "-f", m.group())
                (out / f"{name}.json").write_text(payload, encoding="utf-8")
                return payload
            time.sleep(1)
        raise RuntimeError(f"dumpLayout failed: {name}")

    def attributes(payload: str) -> list[dict[str, str]]:
        def walk(node: dict[str, object]):
            yield node.get("attributes", {})  # type: ignore[misc]
            for child in node.get("children", []):  # type: ignore[attr-defined]
                yield from walk(child)

        return list(walk(json.loads(payload)))  # type: ignore[arg-type]

    def wait_for(control_id: str, name: str, timeout: int = 45) -> str:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if any(a.get("id") == control_id and a.get("visible") != "false" for a in attributes(payload)):
                return payload
            time.sleep(1)
        raise AssertionError(f"Timed out waiting for control id={control_id}")

    server = ThreadingHTTPServer(("127.0.0.1", PORT), XmlRpcHandler)
    srv_thread = threading.Thread(target=server.serve_forever, daemon=True)
    srv_thread.start()

    lease = lock_path("ltb-harmony-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open("a+") as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command("uninstall", bundle)
            except Exception:
                pass
            command("install", str(hap))
            command("rport", f"tcp:{PORT}", f"tcp:{PORT}")
            command("shell", "aa", "force-stop", bundle)
            command("shell", "aa", "start", "-a", "EntryAbility", "-b", bundle)

            wait_for("login", "01-launch")
            report["steps"].append(tap_control(binary, args.serial, "site-address", "enter-bad-site", out / "02-site.json", action_type="inputText", text_value="http://127.0.0.1:19999", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "username", "enter-user", out / "03-user.json", action_type="inputText", text_value="tester", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "password", "enter-pass", out / "04-pass.json", action_type="inputText", text_value="pass123", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "login", "submit-bad-site", out / "05-login-fail.json"))

            err_payload = wait_for("error", "06-error-surfaced", timeout=35)
            err_nodes = [a for a in attributes(err_payload) if a.get("id") == "error"]
            report["errorObserved"] = err_nodes[0].get("text", "")
            assert report["errorObserved"], "Error text was empty"
            report["behaviors"]["failureSurfaced"] = True

            # Recover by entering working loopback WordPress XML-RPC mock address
            report["steps"].append(tap_control(binary, args.serial, "site-address", "enter-valid-site", out / "07-recover-site.json", action_type="inputText", text_value=f"http://127.0.0.1:{PORT}", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "password", "reenter-pass", out / "08-reenter-pass.json", action_type="inputText", text_value="pass123", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "login", "submit-valid-site", out / "09-login-recover.json"))

            dash_payload = wait_for("posts", "10-dashboard-recovered", timeout=35)
            dash_ids = {a.get("id") for a in attributes(dash_payload)}
            assert {"posts", "comments", "media"}.issubset(dash_ids), dash_ids
            report["behaviors"]["recoveryVerified"] = True

            report["passed"] = True
            report["verdict"] = "PASS"
        except Exception as exc:
            report["error"] = str(exc)
            try:
                dump("failure")
            except Exception:
                pass
            raise
        finally:
            try:
                command("rport", "remove", f"tcp:{PORT}")
            except Exception:
                pass
            try:
                command("shell", "aa", "force-stop", bundle)
            except Exception:
                pass
            try:
                command("uninstall", bundle)
                report["cleanupUninstalled"] = True
            except Exception as exc:
                report["cleanupWarning"] = str(exc)
            server.shutdown()
            server.server_close()
            (out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(json.dumps({"verdict": report["verdict"], "passed": report["passed"], "behaviors": report["behaviors"]}, indent=2))


if __name__ == "__main__":
    main()
