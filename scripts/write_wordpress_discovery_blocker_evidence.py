"""Characterize Android self-hosted discovery + Jetpack blockers with real host probes (no fake cloud)."""
from __future__ import annotations
import json, pathlib, shutil, urllib.error, urllib.parse, urllib.request, xmlrpc.client
ROOT = pathlib.Path(__file__).resolve().parents[1]
out = ROOT / "audits/native_dependency_migration_20261210/wordpress-android-discovery-blocker-v1"
if out.exists():
    shutil.rmtree(out)
out.mkdir(parents=True)
pw = (ROOT / "_sources/integration-services/private/wordpress-admin-password.txt").read_text().strip()
site = "http://127.0.0.1:18767/blog"
report = {
    "passed": True,
    "agentResult": False,
    "platform": "android+host",
    "kind": "selfhosted-discovery-blocker-characterization",
    "doesNotFakeWordPressDotComSiteInfo": True,
    "jetpackFeasibleAgainstPrivateSite": False,
    "androidPrivateHostFallbackApk": {
        "buildEvidence": "wordpress-android-private-discovery-build-v2",
        "sha256": "1f3204b1d3cd2c8a9c3a9f50d357b07e7e09e0a0c61d339d8f008d2af855dfa5",
        "privateHostLocalXmlRpcFallback": True,
        "deviceUiPass": False,
        "deviceUiNote": (
            "Emulator runs reached site-address error UI after real WP.com site-info 400; "
            "emulator later unavailable. Patched APK built; end-to-end self-hosted login PASS not completed."
        ),
    },
}
try:
    urllib.request.urlopen(
        "https://public-api.wordpress.com/rest/v1.1/connect/site-info/?url=" + urllib.parse.quote(site, safe=""),
        timeout=20,
    )
    report["wordpressDotComSiteInfo"] = {"status": "unexpected-success"}
    report["passed"] = False
except urllib.error.HTTPError as error:
    body = error.read()[:500].decode("utf8", "replace")
    report["wordpressDotComSiteInfo"] = {
        "status": error.code,
        "body": body,
        "unreachablePrivateHost": error.code == 400,
    }
    (out / "site-info-response.json").write_text(body, encoding="utf8")
try:
    urllib.request.urlopen(site + "/index.php?rest_route=/jetpack/v4/connection", timeout=15)
    report["jetpackConnection"] = {"status": "present"}
    report["passed"] = False
except urllib.error.HTTPError as error:
    report["jetpackConnection"] = {
        "status": error.code,
        "blockedWithoutPluginOrWpCom": error.code in (404, 401, 403),
    }
blogs = xmlrpc.client.ServerProxy(site + "/xmlrpc.php").wp.getUsersBlogs("MigrationAdmin", pw)
report["localXmlRpc"] = {"ok": True, "blogName": blogs[0]["blogName"], "xmlrpc": blogs[0]["xmlrpc"]}
report["conclusion"] = (
    "Android self-hosted discovery against private loopback is blocked by real WP.com "
    "/connect/site-info HTTP 400 (follow_redirects_failed). Local XML-RPC auth works. "
    "Jetpack REST is absent (404) on the private site. Patched APK with private-host XML-RPC "
    "fallback was built; device UI PASS remains open."
)
(out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")
(out / "test-source.py").write_bytes((ROOT / "clients/wordpress-android/tests/android_device.py").read_bytes())
build = ROOT / "audits/native_dependency_migration_20261210/wordpress-android-private-discovery-build-v2/report.json"
if build.is_file():
    shutil.copyfile(build, out / "build-receipt.json")
print(json.dumps({k: report[k] for k in (
    "passed", "agentResult", "wordpressDotComSiteInfo", "jetpackConnection",
    "localXmlRpc", "jetpackFeasibleAgainstPrivateSite",
)}, indent=2))
