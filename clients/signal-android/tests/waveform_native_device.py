"""Decode a synthetic AAC fixture through the packaged OHOS decoder and read UI output."""
import argparse, hashlib, json, pathlib, re, shlex, subprocess, sys, time
ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import lock_path, flock, LOCK_EX

p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='127.0.0.1:15555')
p.add_argument('--cold-restart', action='store_true')
p.add_argument('--fault-recovery', action='store_true')
p.add_argument('--attachment-backup', action='store_true', help='Verify attachment converter and encrypted record restore, not full backup containers')
p.add_argument('--playback', action='store_true', help='Verify the real AVPlayer prepare/play/pause/seek/complete/release chain')
a = p.parse_args()
out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
project = a.project.resolve(); bundle = 'org.signal.harmony.integration.waveform'
assert bundle in (project/'AppScope/app.json5').read_text()
hap = project/'entry/build/default/outputs/default/entry-default-unsigned.hap'
report = {'passed': False, 'agentResult': False, 'kind': 'isolated-native-decoder-ui',
          'artifactSha256': hashlib.sha256(hap.read_bytes()).hexdigest(),
          'fixtureSha256': hashlib.sha256((project/'entry/src/main/resources/rawfile/waveform.m4a').read_bytes()).hexdigest(),
          'productIntegration': False, 'backupRestore': False}
def command(*args):
    values = [str(hdc_bin()), '-t', a.serial, *args]
    if args[0] == 'shell': values = [*values[:3], 'shell', shlex.join(args[1:])]
    r = subprocess.run(values, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=90)
    if r.returncode or '[Fail]' in r.stdout: raise RuntimeError(r.stdout+r.stderr)
    return r.stdout
def walk(node):
    yield node.get('attributes', {})
    for child in node.get('children', []): yield from walk(child)
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock, LOCK_EX)
    installed = False
    try:
        assert bundle not in command('shell','bm','dump','-a'), 'Use an uninstalled test package'
        installed = True
        report['install'] = command('install', '-r', str(hap))
        assert 'install bundle successfully' in report['install'].lower(), 'Harmony installation failed'
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        deadline = time.monotonic()+100
        while time.monotonic() < deadline:
            raw = command('shell', 'uitest', 'dumpLayout')
            path = re.search(r'/data/\S+\.json', raw)
            if not path: time.sleep(1); continue
            tree = command('shell', 'cat', path[0])
            (out/'layout.json').write_text(tree, encoding='utf8')
            item = next((r for r in walk(json.loads(tree)) if r.get('id') == 'waveform-result'), None)
            text = item.get('text', '') if item else ''
            if text.startswith('ERROR'): raise AssertionError(text)
            if text.startswith('{'):
                result = json.loads(text); break
            time.sleep(1)
        else: raise AssertionError('Decoder did not produce a waveform')
        bars = result['bars']
        assert 1900000 <= result['durationUs'] <= 2200000, result
        assert len(bars) == 100 and all(isinstance(v,int) and 0 <= v <= 255 for v in bars)
        assert max(bars[4:18]) <= 15 and max(bars[82:94]) <= 15, bars
        assert min(bars[30:65]) >= 180, bars
        report['decoded'] = result
        if a.playback:
            assert result['audioPlaybackPassed']
            report['nativeAudioPlaybackPauseSeekCompleteRelease'] = True
        if a.attachment_backup:
            assert result['backupRestored'] and result['backupRendered']
            report['attachmentBackupRecordRestore'] = True
            report['fullBackupContainer'] = False
        if a.fault_recovery:
            assert result['invalidAudioRejected']
            report['invalidAudioRejectedBeforeSuccessfulDecode'] = True
        if a.cold_restart:
            assert result['senderFallback'] and not result['coldRead']
            command('shell','aa','force-stop',bundle)
            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
            deadline = time.monotonic()+60
            while time.monotonic() < deadline:
                raw = command('shell','uitest','dumpLayout')
                path = re.search(r'/data/\S+\.json',raw)
                if path:
                    tree = command('shell','cat',path[0])
                    item = next((r for r in walk(json.loads(tree)) if r.get('id')=='waveform-result'),None)
                    text = item.get('text','') if item else ''
                    if text.startswith('ERROR'): raise AssertionError(text)
                    if text.startswith('{'):
                        recovered = json.loads(text)
                        if recovered.get('coldRead'):
                            (out/'cold-layout.json').write_text(tree,encoding='utf8')
                            assert recovered['bars']==bars and recovered['durationUs']==result['durationUs']
                            assert recovered['senderFallback']
                            if a.attachment_backup:
                                assert recovered['backupRestored'] and recovered['backupRendered']
                                report['attachmentBackupAfterColdRestart'] = True
                            report['coldRestartWithoutAudioFile']=True
                            report['senderProvidedWithoutLocalAudio']=True
                            break
                time.sleep(1)
            else: raise AssertionError('Waveform was not recovered after force-stop')
        report['passed'] = True
    except Exception as e:
        report['error'] = str(e)
        raise
    finally:
        if installed:
            try:
                if bundle in command('shell','bm','dump','-a'): command('uninstall', bundle)
                report['absenceVerified'] = bundle not in command('shell','bm','dump','-a')
                report['uninstalled'] = report['absenceVerified']
                if not report['absenceVerified']:
                    report['passed'] = False
                    report['cleanupError'] = 'Test package remains installed'
            except Exception as cleanup_error:
                report['passed'] = False
                report['cleanupError'] = str(cleanup_error)
        (out/'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
        (out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
assert report['passed'] and report.get('absenceVerified'), 'Waveform regression or package cleanup failed'
print('PASS native AAC decoding, timestamps, silence and tone waveform; package absence verified')
