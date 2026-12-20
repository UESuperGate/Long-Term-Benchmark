"""Wire Signal v7.40.2 shared Harmony product with packaged OHOS libsignal FFI probe."""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "clients/signal-android/harmony"
AUDITS = ROOT / "audits/native_dependency_migration_20261210"
REPORTS = {
    "x86_64": AUDITS / "libsignal-sdk-x86-v9/report.json",
    "aarch64": AUDITS / "libsignal-sdk-arm-v2/report.json",
}
MODERN_RELEASES = {
    "0.102.2": ("libsignal-v01022", "libsignal-01022-x86-20261216-v1", "v8.28.4", "d0b314d2d7197c38737c6189d1f6c294e76e247e"),
    "0.103.0": ("libsignal-v01030", "libsignal-01030-x86-20261216-v1", "v8.30.0", "d8d36376f480eb4669efe8bfee94b2c196a9f7bd"),
}


def file_sha256(path: Path) -> str:
    # SDK libraries can exceed 200 MiB. Keep verification bounded while the
    # two emulators and a serialized Android build share this Windows host.
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--project", type=Path, default=PROJECT)
    parser.add_argument("--sdk-version", choices=["0.69.1", *MODERN_RELEASES], default="0.69.1")
    parser.add_argument("--architectures", nargs="+", choices=["x86_64", "aarch64"], default=["x86_64", "aarch64"])
    args = parser.parse_args()
    project = args.project.resolve()
    evidence = args.evidence.resolve()
    evidence.mkdir(parents=True, exist_ok=True)

    if not (project / "build-profile.json5").is_file():
        raise SystemExit(f"missing product scaffold at {project}")
    if project != PROJECT.resolve() and (project / '.benchmark-build-receipt.json').exists():
        raise SystemExit('Completed isolated candidates remain frozen; use a fresh project')
    if args.sdk_version != "0.69.1" and project == PROJECT.resolve():
        raise SystemExit("Use an isolated --project for a modern release until product regressions pass")

    sdk_candidates = [
        Path(r"C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native"),
        Path(r"D:/Envs/Huawei/Sdk/default/openharmony/native"),
    ]
    sdk = next((path for path in sdk_candidates if (path / "llvm/bin/clang++.exe").is_file()), None)
    if sdk is None:
        raise SystemExit("OHOS native SDK clang++ not found")

    bridge = project / "entry/src/main/cpp/signal_probe_bridge.cpp"
    name_source = bridge.parent / 'profile_name_icu.c'
    assert name_source.is_file(), 'The source-bound OS ICU profile name module is missing'
    reports = REPORTS
    header = None
    if args.sdk_version in MODERN_RELEASES:
        source_name, report_dir, android_ref, android_commit = MODERN_RELEASES[args.sdk_version]
        source = ROOT / "_sources" / source_name
        header = source / "swift/Sources/SignalFfi/signal_ffi.h"
        original_header = header
        header_text = header.read_text(encoding="utf8")
        # cbindgen's C enum tags share a namespace with typedefs in C++.
        # Rename only those tags; numeric constants and fixed-width ABI stay intact.
        enum_tags = re.findall(r"enum (\w+) \{", header_text)
        renamed = [tag for tag in enum_tags if re.search(r"typedef uint8_t " + tag + r";", header_text)]
        for tag in renamed:
            header_text = header_text.replace("enum " + tag + " {", "enum " + tag + "Constants {")
        header_dir = evidence / "cpp-header"
        header_dir.mkdir(exist_ok=True)
        header = header_dir / "signal_ffi.h"
        header.write_text(header_text, encoding="utf8")
        (evidence / "header-adaptation.json").write_text(json.dumps({
            "source": str(original_header), "sourceSha256": hashlib.sha256(original_header.read_bytes()).hexdigest(),
            "cppSha256": hashlib.sha256(header.read_bytes()).hexdigest(), "renamedCEnumTags": renamed,
            "abiChanges": False}, indent=2), encoding="utf8")
        reports = {"x86_64": AUDITS / report_dir / "report.json",
                   "aarch64": AUDITS / report_dir.replace("-x86-", "-arm-") / "report.json"}
    libraries = {}
    for arch in args.architectures:
        report_path = reports[arch]
        record = json.loads(report_path.read_text(encoding="utf-8"))
        assert record.get("passed"), report_path
        assert record["target"] == arch + "-unknown-linux-ohos"
        if header:
            assert record["sourceTag"] == "v" + args.sdk_version
            assert subprocess.check_output(["git", "-C", str(source), "rev-parse", "HEAD"], text=True).strip() == record["sourceCommit"]
        library = Path(record["artifact"]["path"])
        digest = file_sha256(library)
        assert digest == record["artifact"]["sha256"], library
        abi = "arm64-v8a" if arch == "aarch64" else arch
        libs = project / "entry/libs" / abi
        libs.mkdir(parents=True, exist_ok=True)
        shutil.copy2(library, libs / "libsignal_ffi.so")
        packaged = libs / "libsignal_ffi.so"
        if header:
            nm = str(sdk / "llvm/bin/llvm-nm.exe")
            before_symbols = subprocess.check_output([nm, "-D", "--defined-only", str(packaged)])
            subprocess.run([str(sdk / "llvm/bin/llvm-strip.exe"), "--strip-unneeded", str(packaged)], check=True)
            after_symbols = subprocess.check_output([nm, "-D", "--defined-only", str(packaged)])
            assert before_symbols == after_symbols, "Stripping changed exported ABI"
        out = libs / "libsignalprobe.so"
        command = [
            str(sdk / "llvm/bin/clang++.exe"),
            f"--target={arch}-linux-ohos",
            f"--sysroot={sdk / 'sysroot'}",
            "-std=c++17",
            "-fPIC",
            "-shared",
            "-static-libstdc++",
            "-D_GNU_SOURCE",
            str(bridge),
            "-lace_napi.z",
            "-lnative_media_adec",
            "-lnative_media_core",
            "-lnative_media_codecbase",
            "-lnative_media_avdemuxer",
            "-lnative_media_avsource",
            "-ldl",
            "-pthread",
            "-Wl,--no-undefined",
            "-o",
            str(out),
        ]
        if header:
            command[1:1] = ["-DLTB_LIBSIGNAL_MODERN=1", "-I" + str(header.parent)]
        result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
        (evidence / f"compile-{abi}.log").write_text(result.stdout + result.stderr, encoding="utf-8")
        if result.returncode != 0:
            raise SystemExit(f"native probe compile failed for {abi}:\n{result.stdout}{result.stderr}")
        name_library = libs / 'libsignal_profile_name.so'
        name_command = [str(sdk / 'llvm/bin/clang.exe'), f'--target={arch}-linux-ohos',
            f"--sysroot={sdk / 'sysroot'}", '-D__OHOS_API__=23', '-std=c11', '-fPIC', '-shared',
            '-O2', '-Wall', '-Wextra', '-Werror', '-Wno-deprecated-declarations', '-Wl,--no-undefined',
            '-Wl,-soname,libsignal_profile_name.so', str(name_source), '-licu', '-lace_napi.z', '-o', str(name_library)]
        name_result = subprocess.run(name_command, capture_output=True, text=True, encoding='utf8', errors='replace')
        (evidence / f'compile-profile-name-{abi}.log').write_text(name_result.stdout + name_result.stderr, encoding='utf8')
        if name_result.returncode != 0:
            raise SystemExit(f'Native profile name compile failed for {abi}:\n{name_result.stdout}{name_result.stderr}')
        libraries[abi] = {
            "libsignal_ffi_sha256": file_sha256(packaged),
            "libsignal_ffi_bytes": packaged.stat().st_size,
            "sourceArtifactSha256": digest,
            "strippedUnneededSymbols": header is not None,
            "libsignalprobe_sha256": hashlib.sha256(out.read_bytes()).hexdigest(),
            "libsignalprobe_bytes": out.stat().st_size,
            "libsignal_profile_name_sha256": file_sha256(name_library),
            "libsignal_profile_name_bytes": name_library.stat().st_size,
            "sourceReport": str(report_path.relative_to(ROOT)).replace("\\", "/"),
            "sourceCommit": record.get("sourceCommit"),
            "target": record.get("target"),
        }

    backup_profile = project / 'entry/src/main/ets/platform/BackupProfile.ets'
    backup_profile.write_text("// Bound to the packaged SDK by prepare_harmony.py.\n" +
        "export const BACKUP_NATIVE_SDK_VERSION: string = '" + args.sdk_version + "';\n" +
        "export const BACKUP_FORWARD_SECRECY_SUPPORTED: boolean = " +
        ('false' if args.sdk_version == '0.69.1' else 'true') + ";\n" +
        "export const BACKUP_ARCHIVE_COMPRESSION_VERSION: '' | '8.28.4' | '8.30.0' = '" +
        {'0.69.1': '', '0.102.2': '8.28.4', '0.103.0': '8.30.0'}[args.sdk_version] + "';\n", encoding='utf8')
    protocol_profile = project / 'entry/src/main/ets/platform/ProtocolProfile.ets'
    prekey_id_limit = 0xffffff if args.sdk_version == '0.69.1' else 0x7fffffff
    protocol_profile.write_text("// Source-bound initial registration signed/PQ key range.\n" +
        "export const REGISTRATION_PRE_KEY_ID_LIMIT: number = " + str(prekey_id_limit) + ";\n" +
        "export const SIGNAL_ANDROID_VERSION: string = '" +
        {'0.69.1': '7.40.2', '0.102.2': '8.28.4', '0.103.0': '8.30.0'}[args.sdk_version] + "';\n", encoding='utf8')
    binding = {
        "androidCommit": "556bcda58ae65abbba75bf899a43666ba6d9d427",
        "androidRef": "v7.40.2",
        "libsignalTag": "v0.69.1",
        "libsignalCommit": "5da4ff2ea9c17cafd95903b80d3fc0ff83092111",
        "productClaim": "scaffold_with_libsignal_probe",
        "messagingE2E": False,
        "registrationBackend": False,
        "agentResult": False,
        "profileNameModule": {"androidSourceRef": "v8.30.0", "sourceSha256": file_sha256(name_source),
                              "clientEnabledForSelectedRelease": args.sdk_version == '0.103.0',
                              "fullProfileUiPassed": False},
        "protocolProfile": {"path": protocol_profile.relative_to(project).as_posix(),
                            "sha256": file_sha256(protocol_profile),
                            "androidVersion": {'0.69.1': '7.40.2', '0.102.2': '8.28.4', '0.103.0': '8.30.0'}[args.sdk_version],
                            "registrationPreKeyIdLimitExclusive": prekey_id_limit},
        "backupProfile": {"path": backup_profile.relative_to(project).as_posix(),
                          "sha256": file_sha256(backup_profile),
                          "supportsForwardSecrecyToken": args.sdk_version != '0.69.1'},
        "nativeSources": [
            {"path": str(path.relative_to(ROOT)).replace("\\", "/"),
             "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
            for path in [bridge, name_source, *sorted(bridge.parent.glob("*.h"))]
        ],
        "libraries": libraries,
    }
    if header:
        binding.update(androidCommit=android_commit, androidRef=android_ref, libsignalTag="v" + args.sdk_version,
                       libsignalCommit=record["sourceCommit"], modernHeaderSha256=hashlib.sha256(original_header.read_bytes()).hexdigest(),
                       productClaim="modern_adapter_pending_device_regression")
    (project / "native-source-binding.json").write_text(json.dumps(binding, indent=2) + "\n", encoding="utf-8")
    (evidence / "native-source-binding.json").write_text(json.dumps(binding, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"passed": True, "abis": sorted(libraries.keys()), "sdk": str(sdk)}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
