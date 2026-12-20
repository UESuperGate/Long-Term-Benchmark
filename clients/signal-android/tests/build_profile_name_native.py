"""Build an independent OS-ICU name module; never installs or changes libsignal."""
from pathlib import Path
import argparse, hashlib, json, os, re, shutil, subprocess, sys, time
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--prepare-only', action='store_true')
    args = parser.parse_args()
    out = args.evidence.resolve()
    assert out.is_relative_to(ROOT/'audits') and not out.exists()
    out.mkdir(parents=True)
    shutil.copy2(__file__, out/'executed-build.py')
    source = ROOT/'clients/signal-android/harmony/entry/src/main/cpp/profile_name_icu.c'
    shutil.copy2(source, out/source.name)
    sdk = Path('D:/Envs/Huawei/Sdk/default/openharmony/native')
    clang = sdk/'llvm/bin/clang.exe'
    reference = ROOT/'work/signal-android-8300-20261216-v2'
    files = [reference/'app/src/main/java/org/thoughtcrime/securesms/profiles/ProfileName.java',
             reference/'app/src/main/java/org/thoughtcrime/securesms/util/cjkv/CJKVUtil.java',
             reference/'core/util/src/main/java/org/signal/core/util/CharacterIterable.java',
             reference/'core/util/src/main/java/org/signal/core/util/StringUtil.kt',
             reference/'lib/libsignal-service/src/main/java/org/whispersystems/signalservice/api/crypto/ProfileCipher.java']
    commit = subprocess.check_output(['git', '-C', str(reference), 'rev-parse', 'HEAD'], text=True).strip()
    assert commit == 'd8d36376f480eb4669efe8bfee94b2c196a9f7bd'
    assert not subprocess.check_output(['git', '-C', str(reference), 'diff', '--name-only', 'HEAD', '--', *[str(p.relative_to(reference)) for p in files]], text=True).strip()
    cipher_source = files[-1].read_text(encoding='utf8')
    assert re.search(r'NAME_PADDED_LENGTH_2\s*=\s*257\s*;', cipher_source)
    assert re.search(r'MAX_POSSIBLE_NAME_LENGTH\s*=\s*NAME_PADDED_LENGTH_2\s*;', cipher_source)
    report = dict(passed=False, prepared=True, buildStarted=False, agentResult=False,
                  fullProfileUiPassed=False, deviceExecuted=False, androidCommit=commit,
                  platformUnicodeVersionMayDiffer=True, sourceSha256=digest(source),
                  compilerSha256=digest(clang), androidSources=[{'path':str(p.relative_to(ROOT)), 'sha256':digest(p)} for p in files],
                  requiredAvailableMiB=2048, artifacts=[], commands=[], observations=[])
    for abi, triple in [('x86_64', 'x86_64-linux-ohos'), ('arm64-v8a', 'aarch64-linux-ohos')]:
        artifact = out/abi/'libsignal_profile_name.so'
        command = [str(clang), '--target='+triple, '--sysroot='+str(sdk/'sysroot'), '-D__OHOS_API__=23',
                   '-std=c11', '-fPIC', '-shared', '-O2', '-Wall', '-Wextra', '-Werror',
                   '-Wno-deprecated-declarations', '-Wl,--no-undefined', '-Wl,-soname,libsignal_profile_name.so',
                   str(source), '-licu', '-lace_napi.z', '-o', str(artifact)]
        report['commands'].append(command)
    lease = None
    try:
        if not args.prepare_only:
            lease = lock_path('long-term-benchmark-full-build.lock').open('a+')
            flock(lease, LOCK_EX)
            assert psutil.virtual_memory().available >= 2048*1048576, 'Resource deferred before native compilation'
            process = psutil.Process()
            if os.name == 'nt': process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
            process.cpu_affinity([15])
            report['buildStarted'] = True
            for (abi, _), command in zip([('x86_64', 0), ('arm64-v8a', 0)], report['commands']):
                artifact = Path(command[-1]); artifact.parent.mkdir()
                with (out/(abi+'.stdout')).open('w', encoding='utf8') as stdout, (out/(abi+'.stderr')).open('w', encoding='utf8') as stderr:
                    child = subprocess.Popen(command, stdout=stdout, stderr=stderr,
                                             creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
                    observed = psutil.Process(child.pid)
                    while child.poll() is None:
                        try: report['observations'].append({'abi':abi,'pid':child.pid,'rssMiB':observed.memory_info().rss//1048576,'cpuAffinity':observed.cpu_affinity()})
                        except psutil.Error: pass
                        time.sleep(.1)
                    assert child.returncode == 0, 'Native compilation failed: '+abi
                report['artifacts'].append({'abi':abi,'path':str(artifact),'sha256':digest(artifact),'bytes':artifact.stat().st_size})
            assert digest(source) == report['sourceSha256']
            report['passed'] = True
    except BaseException as error:
        report.update(errorType=type(error).__name__, error=str(error))
    finally:
        if lease is not None: lease.close()
        (out/'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','prepared','buildStarted','deviceExecuted','error']}))
    return 0 if args.prepare_only or report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
