"""Prepare an isolated real-NAPI backup probe; does not build or use devices."""
from pathlib import Path
import argparse, hashlib, json, re, shutil, subprocess

ROOT = Path(__file__).resolve().parents[3]
SCRIPT_BYTES = Path(__file__).read_bytes()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source', type=Path, required=True)
    p.add_argument('--project', type=Path, required=True)
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--native-sizing', action='store_true', help='Verify actual modern SDK sizing and NAPI numeric boundaries')
    p.add_argument('--native-export', action='store_true', help='Generate a backup with the actual OHOS gzip/AES/HMAC pipeline and validate with the pinned Rust SDK')
    a = p.parse_args()
    source = a.source.resolve(); project = a.project.resolve(); out = a.evidence.resolve()
    assert project.is_relative_to(ROOT/'work') and not project.exists()
    binding = json.loads((source/'native-source-binding.json').read_text(encoding='utf8'))
    tag = binding['libsignalTag']; code = {'v0.69.1': '0691', 'v0.102.2': '01022', 'v0.103.0': '01030'}[tag]
    assert not a.native_sizing or code in ('01022', '01030'), 'Native sizing vectors target the two modern releases'
    assert not a.native_export or code in ('01022', '01030'), 'The earlier local backup format is separate'
    upstream = ROOT/'_sources'/('libsignal-v'+code)
    assert subprocess.check_output(['git','-C',str(upstream),'rev-parse',tag+'^{commit}'],text=True).strip()==binding['libsignalCommit']
    out.mkdir(parents=True,exist_ok=False)
    (out/'executed-script.py').write_bytes(SCRIPT_BYTES)
    shutil.copytree(source,project,ignore=shutil.ignore_patterns('build','.hvigor','.git','.benchmark-build-receipt.json'))
    app = project/'AppScope/app.json5'; text = app.read_text(encoding='utf8')
    bundle = 'org.signal.harmony.integration.backup.v'+code
    text,count = re.subn(r'("bundleName"\s*:\s*")[^"]+',lambda m:m[1]+bundle,text,count=1)
    text = re.sub(r'"versionName"\s*:\s*"[^"]+"','"versionName": "'+tag[1:]+'-native-backup-probe"',text,count=1)
    assert count==1; app.write_text(text,encoding='utf8')
    page = ROOT/'clients/signal-android/tests/backup_validation_probe.ets.template'
    page_text=page.read_text(encoding='utf8').replace('__MODERN__','false' if code=='0691' else 'true')
    if a.native_sizing:
        padding_source=upstream/'rust/message-backup/src/padding.rs'
        assert hashlib.sha256(padding_source.read_bytes()).hexdigest()=='c58ab092b9ad8f6df6ede7eebc07083ab286fdd99d0f77ebfe0460b2ae71b063', 'Review the actual release sizing vectors before reusing them'
        (out/'upstream-padding.rs').write_bytes(padding_source.read_bytes())
        extra='''      this.check(native.messageBackupFlushInterval(0, null) === 8192, 'sizingInitialInterval');
      this.check(native.messageBackupFlushInterval(65536, null) === 9459, 'sizing65536Vector');
      this.check(native.messageBackupFlushInterval(1048576, null) === 37837, 'sizing1MiBVector');
      this.check(native.messageBackupFlushInterval(16777216, null) === 151348, 'sizing16MiBVector');
      this.check(native.messageBackupFlushInterval(200000000, null) === 522557, 'sizing200MVector');
      this.check(native.messageBackupFlushInterval(0, 1048576) === 26754, 'sizingExplicitEstimateVector');
      this.check(native.messageBackupFlushInterval(1048576, 0) === 37837, 'sizingZeroEstimateMeansUnknown');
      let rejected = 0;
      for (const invalid of [-1, 0.5, NaN, Infinity, Number.MAX_SAFE_INTEGER + 1]) {
        try { native.messageBackupFlushInterval(invalid, null); } catch (_) { ++rejected; }
        try { native.messageBackupPaddingSize(8192, invalid); } catch (_) { ++rejected; }
      }
      this.check(rejected === 10, 'sizingRejectsInvalidNumericInputs');
      const minimumPadding: number = native.messageBackupPaddingSize(8192, 0);
      this.check(Number.isSafeInteger(minimumPadding) && minimumPadding >= 65536, 'sizingNativeRandomPaddingMinimum');
      const padding: number = native.messageBackupPaddingSize(8192, 1048576);
      this.check(Number.isSafeInteger(padding) && padding >= 1, 'sizingNativeRandomPaddingPositive');
'''
        anchor='      const keys: ProbeBackupKeys ='
        assert page_text.count(anchor)==1
        page_text=page_text.replace(anchor,extra+anchor)
    if a.native_export:
        page_text="import { probeBackupExport, BackupExportProbeResult } from '../components/BackupExportProbe';\n"+page_text
        page_text=page_text.replace("    const paths: string[] = [];", "    const paths: string[] = [];\n    let exported: BackupExportProbeResult | null = null;")
        extra='''      const canonical = await context.resourceManager.getRawFileContent('canonical-backup.binproto');
      exported = await probeBackupExport(canonical, context.cacheDir + '/native-export.bin', key, aci);
      this.check(exported.nativeAccepted, 'platformExportAcceptedByOriginalRustSdk');
      this.check(exported.borrowedOutputCleared, 'exportBorrowedOutputCleared');
      this.check(exported.borrowedInputPreserved, 'exportBorrowedInputPreserved');
      this.check(exported.summary.uncompressedBytes === canonical.length, 'exportAllCanonicalFrames');
      canonical.fill(0);
'''
        anchor="      this.check(ticks > 0, 'eventLoopContinuedDuringNativeWork');"
        assert page_text.count(anchor)==1
        page_text=page_text.replace(anchor,extra+anchor)
        page_text=page_text.replace('checks: this.checks, timerTicks: ticks','checks: this.checks, timerTicks: ticks, exported')
        component=project/'entry/src/main/ets/components/BackupExportProbe.ets'
        component.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(ROOT/'clients/signal-android/tests/backup_export_probe.ets',component)
        canonical_platform=ROOT/'clients/signal-android/harmony/entry/src/main/ets/platform'
        for name in ['MessageBackupExport.ets','MessageBackupCompression.ets','MessageBackupCrypto.ets','BackupGzip.ets']:
            shutil.copyfile(canonical_platform/name,project/'entry/src/main/ets/platform'/name)
        for name in ['BackupCompressionSchedule.ts','BackupFrameStream.ts']:
            shutil.copyfile(canonical_platform.parent/'core'/name,project/'entry/src/main/ets/core'/name)
    (project/'entry/src/main/ets/pages/Index.ets').write_text(page_text,encoding='utf8')
    (project/'entry/src/main/ets/entryability/EntryAbility.ets').write_text("import UIAbility from '@ohos.app.ability.UIAbility';\nimport window from '@ohos.window';\nexport default class EntryAbility extends UIAbility { onWindowStageCreate(stage: window.WindowStage): void { stage.loadContent('pages/Index'); } }\n",encoding='utf8')
    fixture = upstream/'rust/message-backup/tests/res/canonical-backup.binproto'
    raw = project/'entry/src/main/resources/rawfile'; raw.mkdir(parents=True,exist_ok=True)
    if a.native_export:
        shutil.copyfile(fixture,raw/'canonical-backup.binproto')
    generator = out/'fixture-generator.cjs'
    generator.write_text(r'''
const fs=require('node:fs'),crypto=require('node:crypto'),zlib=require('node:zlib');
const [fixture,out,modern]=process.argv.slice(2);
const iv=Buffer.from('000102030405060708090a0b0c0d0e0f','hex'); // Public test IV, never a production RNG.
function seal(payload,aes,hmac,name) {
 const cipher=crypto.createCipheriv('aes-256-cbc',Buffer.from(aes,'hex'),iv);
 const compressed=Buffer.concat([zlib.gzipSync(payload),Buffer.alloc(8*1024*1024)]);
 const encrypted=Buffer.concat([iv,cipher.update(compressed),cipher.final()]);
 fs.writeFileSync(out+'/'+name,Buffer.concat([encrypted,crypto.createHmac('sha256',Buffer.from(hmac,'hex')).update(encrypted).digest()]));
}
const payload=fs.readFileSync(fixture);
seal(payload,'e143f4ad5668d8bfed2f88562f0693f53bda2c0e55c9d71730f30e24695fd6df','f425e22a607c529717e1e1b29f9fe139f9d1c7e7d01e371c7753c544a3026649','valid.bin');
seal(Buffer.from([1,255]),'e143f4ad5668d8bfed2f88562f0693f53bda2c0e55c9d71730f30e24695fd6df','f425e22a607c529717e1e1b29f9fe139f9d1c7e7d01e371c7753c544a3026649','invalid-proto.bin');
if(modern==='yes')seal(payload,'602af6ecfc09d695a8d58da9f18225e967979c5e03543ca0224a03cca3d9735e','20e6ab57b87e051f3e695e953cf8a261dd307e4f92ae2921673f1d397e07887b','token.bin');
''',encoding='utf8')
    subprocess.run(['node',str(generator),str(fixture),str(raw),'no' if code=='0691' else 'yes'],check=True)
    fixtures=[]
    for path in raw.glob('*.bin'):
        with path.open('rb') as stream:digest=hashlib.file_digest(stream,'sha256').hexdigest()
        fixtures.append({'name':path.name,'bytes':path.stat().st_size,'sha256':digest})
    (out/'preparation.json').write_text(json.dumps({'prepared':True,'passed':False,'agentResult':False,'productIntegration':False,
      'sourceTag':tag,'sourceCommit':binding['libsignalCommit'],'bundle':bundle,'nativeSizingRequested':a.native_sizing,'nativeExportRequested':a.native_export,'upstreamFixtureSha256':hashlib.sha256(fixture.read_bytes()).hexdigest(),
      'project':str(project),'executedScriptSha256':hashlib.sha256(SCRIPT_BYTES).hexdigest(),'fixtures':fixtures,
      'note':'Real encrypted canonical fixtures and corrupted/semantic rejection checks. Explicit test-only keys and IV. No build, install or microphone use.'},indent=2),encoding='utf8')
    print(json.dumps({'prepared':True,'bundle':bundle,'project':str(project)}))


if __name__=='__main__':main()
