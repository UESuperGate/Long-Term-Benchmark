#!/usr/bin/env sh
set -eu
project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
gradle_bin=${GRADLE_BIN:-$HOME/.gradle/wrapper/dists/gradle-8.14.3-bin/cv11ve7ro1n3o1j4so8xd9n66/gradle-8.14.3/bin/gradle}
python3 - "$gradle_bin" "$project_dir" <<'PY'
import fcntl, hashlib, json, pathlib, shutil, subprocess, sys
gradle, project = sys.argv[1:]
if shutil.disk_usage(project).free < 8 * 1024 ** 3:
    raise SystemExit("refusing disk-heavy Android build below 8 GiB free")
with open("/tmp/long-term-benchmark-android-full-build.lock", "a+") as lock:
    fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
    command = [gradle, "--init-script", "/Users/z1an/research/Long-Term-Benchmark/benchmark_projects/kit/android/offline_mirrors.init.gradle", "-p", project, "--no-daemon", "--offline", ":app:assembleDebug", ":app:assembleDebugAndroidTest"]
    run = subprocess.run(command)
    if run.returncode:
        raise SystemExit(run.returncode)
    root = pathlib.Path(project)
    paths = [root / "app/build/outputs/apk/debug/app-debug.apk", root / "app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk"]
    artifacts = []
    for path in paths:
        raw = path.read_bytes()
        artifacts.append({"path": str(path.relative_to(root)), "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)})
    (root / ".benchmark-build-receipt.json").write_text(json.dumps({"schemaVersion": 1, "passed": True, "command": command, "artifacts": artifacts}, indent=2) + "\n")
PY
