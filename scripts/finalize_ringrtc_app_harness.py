"""Bind a prepared RingRTC candidate to its completed HAP and embedded ELF image."""
from pathlib import Path
import argparse, hashlib, json, shutil, sys, zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'clients/element-x-android/tests'))
from elf_runtime_image import digest, runtime_image


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preparation', type=Path, required=True)
    parser.add_argument('--build-report', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    args = parser.parse_args()
    out = args.evidence.resolve()
    assert out.is_relative_to(ROOT / 'audits') and not out.exists()
    out.mkdir(parents=True)
    shutil.copyfile(__file__, out / 'executed-script.py')
    helper = ROOT / 'clients/element-x-android/tests/elf_runtime_image.py'
    shutil.copyfile(helper, out / 'executed-elf-reader.py')
    report = dict(passed=False, agentResult=False, productParityClaim=False,
                  embeddedNativeIdentityVerified=False, elfReaderSha256=digest(helper))
    try:
        preparation = json.loads(args.preparation.read_text(encoding='utf8'))
        build = json.loads(args.build_report.read_text(encoding='utf8'))
        project = Path(preparation['project']).resolve()
        assert project.is_relative_to(ROOT) and preparation['nativeBridgeCompiled']
        assert build['passed'] and Path(build['project']).resolve() == project
        native = preparation['ringrtcBuild']
        assert native['passed'] and native['sdkBuildPassed'] and not native['simulation']
        receipt_path = project / '.benchmark-build-receipt.json'
        receipt = json.loads(receipt_path.read_text(encoding='utf8'))
        assert receipt['passed']
        for row in receipt['sources']:
            source = (project / row['path']).resolve()
            assert source.is_relative_to(project) and digest(source) == row['sha256']
        artifacts = receipt['artifacts']
        assert len(artifacts) == 1
        hap = (project / artifacts[0]['path']).resolve()
        assert hap.is_relative_to(project) and digest(hap) == artifacts[0]['sha256']
        shutil.copyfile(hap, out / 'subject.hap')
        shutil.copyfile(receipt_path, out / 'build-receipt.json')
        arch = native['target'].split('-')[0]
        abi = 'arm64-v8a' if arch == 'aarch64' else arch
        embedded = []
        with zipfile.ZipFile(hap) as archive:
            for name in ('libringrtc.so', 'libringrtcaudit.so'):
                member = 'libs/' + abi + '/' + name
                assert archive.namelist().count(member) == 1
                actual = out / name
                with archive.open(member) as src, actual.open('wb') as dst:
                    shutil.copyfileobj(src, dst)
                original = project / 'entry/libs' / abi / name
                before, after = runtime_image(original), runtime_image(actual)
                assert before == after, 'Embedded ELF runtime image differs: ' + name
                if name == 'libringrtc.so':
                    assert digest(original) == native['artifact']['sha256']
                (out / (name + '.runtime-image.json')).write_text(json.dumps(after, indent=2), encoding='utf8')
                embedded.append(dict(member=member, bytes=actual.stat().st_size,
                                     sha256=digest(actual), inputSha256=digest(original),
                                     runtimeImageEqual=True))
        report.update(passed=True, project=str(project), ringrtcBuild=native,
                      embeddedNativeIdentityVerified=True, embeddedNative=embedded,
                      hap=dict(path=str(out / 'subject.hap'), sha256=digest(out / 'subject.hap')),
                      buildReceiptSha256=digest(receipt_path))
    except BaseException as error:
        report['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({key: report.get(key) for key in ('passed', 'embeddedNativeIdentityVerified', 'error')}))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
