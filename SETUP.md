# Setup (macOS)

Clone this repository and configure tools via environment variables. Sibling folders next to the repo (caches, `eval_runs`, local AVD images) are **not** part of git and must be recreated on each machine.

## Required tools

| Tool | Notes |
| --- | --- |
| Python 3.11+ | Used by `scripts/` and kit runners |
| JDK 17 | Prefer Temurin/OpenJDK 17; export `JAVA_HOME` |
| Android SDK | API 37 emulator + `platform-tools`; export `ANDROID_HOME` |
| DevEco Studio / OpenHarmony SDK 23 | For ArkTS HAP builds; export `DEVECO_SDK_HOME` |
| `hdc` | From OpenHarmony SDK `23/toolchains` (or set `HDC_BIN`) |
| Gradle 8.14.3 | Via wrapper cache or `GRADLE_BIN` |
| Optional: `ohpm` | On `PATH`, or discovered under DevEco |

## Environment variables

Set these in your shell profile (or export before running evals). Existing exports always win over discovered defaults.

```bash
export JAVA_HOME="$(/usr/libexec/java_home -v 17 2>/dev/null || echo /opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home)"
export ANDROID_HOME="$HOME/Library/Android/sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export DEVECO_SDK_HOME="$HOME/Library/OpenHarmony/Sdk"
export OHOS_BASE_SDK_HOME="$DEVECO_SDK_HOME"
export HVIGORW="/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw"
export HDC_BIN="$DEVECO_SDK_HOME/23/toolchains/hdc"
# Pin devices when more than one is online:
# export ANDROID_SERIAL=emulator-5554
# export LTB_HDC_TARGET=127.0.0.1:5555
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$(dirname "$HVIGORW"):$PATH"
```

Portable resolution lives in [`scripts/ltb_paths.py`](scripts/ltb_paths.py). Critical entrypoints (`scripts/run_multi_project_eval.py`, `benchmark_projects/kit/build_*.py`, `run_*_matrix.py`) call it instead of baking in one laptop’s absolute paths.

## Devices

- **Android:** API 37 emulator (or device). Runners auto-pick an online `adb` serial unless `ANDROID_SERIAL` / `--serial` is set.
- **OpenHarmony / HarmonyOS:** API 23 target reachable by `hdc list targets`. Runners prefer `LTB_HDC_TARGET` / `HDC_TARGET`, then the first online target.

`execution.json` no longer pins machine-local `JAVA_HOME`, `deviceSerial`, or `deviceTarget`.

## Smoke check

```bash
cd Long-Term-Benchmark
python3 -c "import sys; sys.path.insert(0,'scripts'); from ltb_paths import *; print(java_home()); print(android_sdk()); print(openharmony_sdk()); print(hvigorw()); print(hdc_bin()); print(adb_bin())"
adb devices
hdc list targets
```

## Running calibration / eval

```bash
python3 scripts/run_multi_project_eval.py --help
```

Task kits under `benchmark_projects/*/migrations/*/`:

```bash
python3 benchmark_projects/kit/build_android.py --project <android-project> --mode runtime
python3 benchmark_projects/kit/run_android_matrix.py --project <android-project> --migration <migration-dir> --role final --output /tmp/out.json

python3 benchmark_projects/kit/build_arkts.py --project <arkts-project> --mode runtime --migration <migration-dir>
python3 benchmark_projects/kit/run_arkts_matrix.py --project <arkts-project> --migration <migration-dir> --role final --output /tmp/out.json
```

## What is not in git

- `eval_runs/` and other local result trees (gitignored)
- Gradle / ohpm / Hvigor caches
- AVD / emulator images and OpenHarmony device state
- Absolute Windows helper scripts referenced in historical README sections — prefer this macOS setup

## New machine checklist

1. Clone `https://github.com/UESuperGate/Long-Term-Benchmark`
2. Install JDK 17, Android SDK (API 37), DevEco + OH SDK 23
3. Export the env vars above
4. Start an API 37 emulator and an OH target; confirm `adb` / `hdc`
5. Run the smoke check, then resume calibration from the task you need
