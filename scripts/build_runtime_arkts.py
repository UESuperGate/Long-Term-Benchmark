"""Build a standalone ArkTS project with the host SDK, retaining an artifact receipt."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hvigorw, java_home, openharmony_sdk

def source_manifest(project: Path) -> list[dict]:
    excluded = {'.git', '.hvigor', 'build', 'oh_modules', 'node_modules'}
    rows = []
    for directory, folders, files in os.walk(project):
        folders[:] = sorted(folder for folder in folders if folder not in excluded)
        for filename in sorted(files):
            if filename in {'.benchmark-build-receipt.json', 'local.properties'}: continue
            path = Path(directory) / filename
            rows.append({'path':path.relative_to(project).as_posix(), 'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
    return sorted(rows, key=lambda row: row['path'])


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--record-sources", action="store_true", help="Bind the package to a stable source-file manifest")
    args = parser.parse_args()
    project = args.project.resolve()
    if shutil.disk_usage(project).free < 8 * 1024 ** 3:
        raise RuntimeError("at least 8 GiB free required before building")
    executable = hvigorw()
    env = os.environ.copy()
    env.setdefault("JAVA_HOME", str(java_home()))
    harmony = bool(re.search(r'"runtimeOS"\s*:\s*"HarmonyOS"', (project / 'build-profile.json5').read_text(encoding='utf-8')))
    if harmony:
        candidates = [env.get('LTB_HARMONY_SDK_HOME'), env.get('DEVECO_SDK_HOME'), 'D:/Envs/Huawei/Sdk', str(executable.parents[3] / 'sdk')]
        sdk = next((Path(value) for value in candidates if value and (Path(value) / 'default/sdk-pkg.json').is_file()), None)
        if sdk is None: raise RuntimeError('HarmonyOS SDK not found. Set LTB_HARMONY_SDK_HOME to the DevEco SDK root.')
        env['DEVECO_SDK_HOME'] = str(sdk)
    else:
        env.setdefault("OHOS_BASE_SDK_HOME", str(openharmony_sdk()))
        sdk = Path(env['OHOS_BASE_SDK_HOME'])
    if os.name == "nt":
        tools = executable.parents[2]
        env["PATH"] = os.pathsep.join([str(tools / "node"), str(tools / "ohpm/bin"), env.get("PATH", "")])
    command = [str(executable), "--no-daemon", "--mode", "module", "-p", "module=entry@default", "assembleHap"]
    with lock_path("long-term-benchmark-full-build.lock").open("a+") as lock:
        flock(lock, LOCK_EX)
        before = source_manifest(project) if args.record_sources else None
        result = subprocess.run(command, cwd=project, env=env)
        if result.returncode:
            return result.returncode
        if before is not None and before != source_manifest(project):
            raise RuntimeError("Product sources changed during the build; refusing a misleading source receipt")
        haps = sorted((project / "entry/build").rglob("*.hap"))
        if not haps:
            raise RuntimeError("no HAP produced")
        artifacts = [{"path": p.relative_to(project).as_posix(), "sha256": hashlib.sha256(p.read_bytes()).hexdigest(),
                      "bytes": p.stat().st_size} for p in haps]
        (project / ".benchmark-build-receipt.json").write_text(json.dumps({"schemaVersion": 1, "passed": True,
            "command": command, "sdk":{'runtimeOS':'HarmonyOS' if harmony else 'OpenHarmony','path':str(sdk)}, "artifacts": artifacts, "sources":before}, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
