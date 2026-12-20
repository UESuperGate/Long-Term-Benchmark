"""Run the real product backup NAPI in an isolated HAP; always uninstall it."""
from pathlib import Path
import argparse, base64, hashlib, json, re, shlex, subprocess, sys, time, zlib
import os
import psutil

ROOT = Path(__file__).resolve().parents[3]
SCRIPT_BYTES = Path(__file__).read_bytes()
sys.path.insert(0, str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from frozen_harmony_package import freeze


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True)
    p.add_argument('--serial',default='127.0.0.1:15555')
    p.add_argument('--component',choices=['backup','profile','profilename'],default='backup');a=p.parse_args()
    out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    (out/'executed-script.py').write_bytes(SCRIPT_BYTES)
    project=a.project.resolve()
    match=re.search(r'"bundleName"\s*:\s*"(org\.signal\.harmony\.integration\.'+a.component+r'\.v\d+)"',
                    (project/'AppScope/app.json5').read_text(encoding='utf8'))
    assert match;bundle=match[1]
    report=dict(passed=False,agentResult=False,productIntegration=False,fullClientParity=False,
                kind='actual-product-NAPI-'+a.component+'-validation-component',bundle=bundle,androidInstalledByThisRun=False,
                requiredAvailableMiB=2048,hostVerifierMaxNodeHeapMiB=192)
    report['executedScriptSha256']=hashlib.sha256(SCRIPT_BYTES).hexdigest()
    def phase(value):
        try:
            (out/'progress.json').write_text(json.dumps({'phase':value,'timeUtc':time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime())}),encoding='utf8')
        except OSError as error:report['progressWriteError']=type(error).__name__
    dumps={}
    def command(*values):
        args=[hdc_bin(),'-t',a.serial]
        args.extend(['shell',shlex.join(values[1:])] if values[0]=='shell' else values)
        result=subprocess.run(args,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90)
        if result.returncode or '[Fail]' in result.stdout:raise RuntimeError('Device command failed: '+result.stdout+result.stderr)
        return result.stdout
    def rows(node):
        yield node.get('attributes',{})
        for child in node.get('children',[]):yield from rows(child)
    def installed_bundles():
        lines=[line.strip() for line in command('shell','bm','dump','-a').splitlines() if line.strip()]
        assert lines and re.fullmatch(r'ID: \d+:',lines[0]), 'Bundle Manager did not return its complete installation-list format'
        packages=set()
        for line in lines:
            if re.fullmatch(r'ID: \d+:',line):continue
            assert re.fullmatch(r'[A-Za-z0-9_]+(?:\.[A-Za-z0-9_-]+)+',line), 'Unexpected installation-list row'
            packages.add(line)
        assert 'com.ohos.permissionmanager' in packages, 'Missing independent system-package anchor'
        return packages
    try:
        phase('freezing-package-before-device-reservation')
        frozen=freeze(project,out/'frozen-harmony')
        report['artifact']=frozen['artifact'];report['receiptSha256']=frozen['receiptSha256']
        phase('waiting-for-device-reservation')
        with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lease:
            flock(lease,LOCK_EX);installed=False
            try:
                report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576
                assert report['availableMiBBeforeInstall']>=2048,'Resource deferred before installation'
                owner=psutil.Process()
                if os.name=='nt':owner.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
                owner.cpu_affinity([14])
                report['hostHarnessCpuAffinity']=owner.cpu_affinity()
                assert bundle not in installed_bundles(),'Preserve the package installed before this run'
                installed=True
                phase('installing-owned-package')
                response=command('install',str(frozen['package']))
                assert 'install bundle successfully' in response.lower(),'HDC did not confirm installation'
                assert 'start ability successfully.' in command('shell','aa','start','-b',bundle,'-a','EntryAbility').lower()
                phase('waiting-for-real-native-checks')
                deadline=time.monotonic()+180
                while time.monotonic()<deadline:
                    result=command('shell','uitest','dumpLayout')
                    remote=re.search(r'/data/\S+\.json',result)
                    if not remote:time.sleep(1);continue
                    assert remote[0].startswith('/data/local/tmp/'),'Unexpected UI dump location'
                    raw=command('shell','cat',remote[0]);dumps[remote[0]]=hashlib.sha256(raw.encode()).hexdigest()
                    tree=json.loads(raw)
                    row=next((r for r in rows(tree) if r.get('id')==a.component+'-validation-result'),None)
                    if row and row.get('text','').startswith('{'):
                        observed=json.loads(row['text']);(out/'native-result.json').write_text(json.dumps(observed,indent=2),encoding='utf8')
                        report['result']=observed
                        assert observed['passed'] and observed['checks'] and all(observed['checks'].values()),'Native backup component checks failed'
                        if a.component=='profile':
                            verifier=ROOT/'clients/signal-android/tests/verify_profile_component.cjs'
                            (out/'executed-profile-host-verifier.cjs').write_bytes(verifier.read_bytes())
                            verified=subprocess.run(['node','--max-old-space-size=192',str(out/'executed-profile-host-verifier.cjs'),str(out/'native-result.json')],capture_output=True,text=True,encoding='utf8',timeout=30)
                            assert verified.returncode==0,'Independent profile AES-GCM verification failed: '+verified.stderr[:1500]
                            report['profileHostValidation']=json.loads(verified.stdout)
                            assert report['profileHostValidation']['passed']
                        if observed.get('exported') is not None:
                            binding=json.loads((project/'native-source-binding.json').read_text(encoding='utf8'))
                            code={'v0.102.2':'01022','v0.103.0':'01030'}[binding['libsignalTag']]
                            verifier=ROOT/'clients/signal-android/tests/verify_backup_export.cjs'
                            shutil_source=verifier.read_bytes()
                            (out/'executed-host-export-verifier.cjs').write_bytes(shutil_source)
                            canonical=ROOT/'_sources'/('libsignal-v'+code)/'rust/message-backup/tests/res/canonical-backup.binproto'
                            verified=subprocess.run(['node','--max-old-space-size=192',str(out/'executed-host-export-verifier.cjs'),str(out/'native-result.json'),str(canonical)],capture_output=True,text=True,encoding='utf8',timeout=30)
                            assert verified.returncode==0,'Independent host backup decryption/verification failed: '+verified.stderr[:1500]
                            report['exportHostValidation']=json.loads(verified.stdout)
                            assert report['exportHostValidation']['passed']
                        if 'gzip' in observed:
                            binding=json.loads((project/'native-source-binding.json').read_text(encoding='utf8'))
                            code={'v0.69.1':'0691','v0.102.2':'01022','v0.103.0':'01030'}[binding['libsignalTag']]
                            expected=(ROOT/'_sources'/('libsignal-v'+code)/'rust/message-backup/tests/res/canonical-backup.binproto').read_bytes()
                            compressed=base64.b64decode(observed['gzip']['encoded'],validate=True)
                            assert len(compressed)==observed['gzip']['compressedBytes'] and len(compressed)<=128*1024
                            decoder=zlib.decompressobj(31)
                            decoded=decoder.decompress(compressed,len(expected)+1)
                            assert decoder.eof and not decoder.unused_data and not decoder.unconsumed_tail and decoded==expected, 'Independent host decoding differs from upstream canonical bytes'
                            report['gzipHostValidation']={'passed':True,'upstreamFixtureSha256':hashlib.sha256(expected).hexdigest(),
                                'nativeGzipSha256':hashlib.sha256(compressed).hexdigest(),'plainBytes':len(decoded),
                                'privacyScheduleVerified':False,'fullBackupExporter':False}
                            (out/'native-gzip-component.bin').write_bytes(compressed)
                        report['passed']=True;break
                    time.sleep(1)
                else:raise AssertionError('Native backup validation did not finish')
            except Exception as error:report['error']=str(error)
            finally:
                phase('cleaning-owned-package-and-dumps')
                if installed:
                    try:command('shell','aa','force-stop',bundle)
                    except Exception as error:report['forceStopCleanupError']=type(error).__name__
                    try:command('uninstall',bundle)
                    except Exception as error:report['uninstallResponseError']=type(error).__name__
                    try:
                        report['absenceVerified']=bundle not in installed_bundles()
                        report['uninstalled']=report['absenceVerified']
                        assert report['absenceVerified'],'The owned test package remains installed'
                    except Exception as error:report['cleanupError']=str(error)
                cleanup=True
                for path,digest in dumps.items():
                    try:
                        actual=command('shell','sha256sum',path).split()[0]
                        assert actual==digest,'Preserve a changed UI dump'
                        command('shell','rm','-f',path)
                        assert command('shell','sh','-c','test ! -e '+shlex.quote(path)+' && echo absent').strip()=='absent'
                    except Exception:cleanup=False
                report['ownedUiDumpsCleaned']=cleanup
    except BaseException as error:report['error']=type(error).__name__+': '+str(error)
    clean=report.get('absenceVerified') and report.get('ownedUiDumpsCleaned') and not report.get('cleanupError')
    report['passed']=bool(report['passed'] and clean)
    phase('finished')
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({name:report.get(name) for name in ('passed','error','absenceVerified','uninstalled','ownedUiDumpsCleaned','exportHostValidation','profileHostValidation')}))
    return 0 if report['passed'] else 1


if __name__=='__main__':raise SystemExit(main())
