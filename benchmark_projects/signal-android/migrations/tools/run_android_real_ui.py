"""Drive application widgets through adb, then score unchanged canonical transitions."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import adb_bin
from ltb_filelock import flock, LOCK_EX, lock_path
from ltb_checkpoints import score_checkpoints


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--role', choices=['base', 'final'], required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    args = parser.parse_args()
    project, output = args.project.resolve(), args.output.resolve()
    migration = project.parent.parent
    contract = json.loads((migration / 'canonical/transitions.json').read_text())
    config = json.loads((project / 'build/harness-config.json').read_text())
    bundle = config['packageName']
    apk = project / 'build/harness.apk'
    raw = output.with_suffix('.raw')
    raw.mkdir(parents=True, exist_ok=True)
    binary = str(adb_bin())
    proof = {}
    drag_position = None
    def adb(*arguments, check=True, timeout=120):
        result = subprocess.run([binary, '-s', args.serial, *map(str, arguments)], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
        if check and result.returncode:
            raise RuntimeError(result.stderr or result.stdout)
        return result
    error = None
    observations = []
    with lock_path('long-term-benchmark-android-device.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            if adb('shell', 'getprop', 'ro.build.version.sdk').stdout.strip() != '37':
                raise RuntimeError('API37 target unavailable')
            adb('uninstall', bundle, check=False)
            adb('install', '--no-streaming', '-r', '-t', apk)
            adb('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP')
            adb('shell', 'wm', 'dismiss-keyguard')
            launch = adb('shell', 'am', 'start', '-W', '-n', bundle + '/evaluator.harness.HarnessActivity', '--es', 'probeClass', config['probeMainClass'])
            (raw / 'launch.txt').write_text(launch.stdout, encoding='utf-8')
            deadline = time.monotonic() + 1200
            while time.monotonic() < deadline:
                status = adb('shell', 'run-as', bundle, 'cat', 'files/runtime.status', check=False).stdout
                if status.startswith('error'):
                    raise RuntimeError(status)
                if status.startswith('ok'):
                    break
                pending = adb('shell', 'run-as', bundle, 'cat', 'files/ui-request.json', check=False).stdout
                try:
                    request = json.loads(pending)
                except ValueError:
                    time.sleep(.15)
                    continue
                sequence = request['sequence']
                if sequence in proof:
                    time.sleep(.1)
                    continue
                adb('shell', 'uiautomator', 'dump', '--compressed', '/sdcard/ltb-real-ui.xml')
                xml = adb('shell', 'cat', '/sdcard/ltb-real-ui.xml').stdout
                (raw / f'{sequence:03d}-layout.xml').write_text(xml, encoding='utf-8')
                tree = ET.fromstring(xml)
                targets = [node for node in tree.iter('node') if node.get('content-desc') == request['control'] and node.get('enabled') == 'true']
                if len(targets) != 1:
                    raise RuntimeError(f'Expected one visible control {request["control"]}, found {len(targets)}')
                target = targets[0]
                bounds = list(map(int, re.findall(r'\d+', target.get('bounds', ''))))
                if len(bounds) != 4 or bounds[2] <= bounds[0] or bounds[3] <= bounds[1]:
                    raise RuntimeError('Control has no visible bounds')
                x, y = (bounds[0] + bounds[2]) // 2, (bounds[1] + bounds[3]) // 2
                commands = [['shell', 'input', 'tap', str(x), str(y)]]
                if request['kind'] == 'drag':
                    destinations = [node for node in tree.iter('node') if node.get('content-desc') == request['text'] and node.get('enabled') == 'true']
                    if len(destinations) != 1:
                        raise RuntimeError('Drag destination unavailable')
                    end = list(map(int, re.findall(r'\d+', destinations[0].get('bounds',''))))
                    if len(end) != 4:
                        raise RuntimeError('Drag destination has no bounds')
                    drag_position = ((end[0]+end[2])//2, (end[1]+end[3])//2)
                    commands = [['shell','input','motionevent','DOWN',str(x),str(y)], ['shell','input','motionevent','MOVE',str(drag_position[0]),str(drag_position[1])]]
                elif request['kind'] == 'drop':
                    if drag_position is None:
                        raise RuntimeError('Drop has no active physical gesture')
                    commands = [['shell','input','motionevent','UP',str(drag_position[0]),str(drag_position[1])]]
                    drag_position = None
                elif request['kind'] == 'text':
                    # Current canonical text is plain ASCII; reject shell metacharacters.
                    if not re.fullmatch(r'[A-Za-z0-9 _.-]*', request['text']):
                        raise RuntimeError('Unsupported input text encoding')
                    commands += [['shell', 'input', 'keyevent', 'KEYCODE_MOVE_END']]
                    commands += [['shell', 'input', 'keyevent', 'KEYCODE_DEL'] for _ in target.get('text', '')]
                    if request['text']:
                        commands += [['shell', 'input', 'text', request['text'].replace(' ', '%s')]]
                    commands += [['shell', 'input', 'keyevent', 'KEYCODE_ESCAPE']]
                elif request['kind'] != 'click':
                    raise RuntimeError('Unsupported input gesture')
                for command in commands:
                    adb(*command)
                proof[sequence] = {**request, 'found': True, 'performed': True, 'bounds': bounds, 'transport': 'adb_input', 'commands': commands}
                (raw / f'{sequence:03d}-input.json').write_text(json.dumps(proof[sequence], indent=2), encoding='utf-8')
                adb('shell', 'run-as', bundle, 'touch', f'files/ui-ack-{sequence}')
            else:
                raise RuntimeError('Native UI episode timeout')
            source = adb('shell', 'run-as', bundle, 'cat', 'files/runtime.jsonl').stdout
            (raw / 'device-observations.jsonl').write_text(source, encoding='utf-8')
            observations = [json.loads(line) for line in source.splitlines() if line.strip()]
            for row in observations:
                sequences = row.get('uiRequestSequences', [])
                row['uiInteractions'] = [proof[number] for number in sequences if number in proof]
                row['realUiVerified'] = bool(sequences) and len(row['uiInteractions']) == len(sequences) and row.get('uiInteractionMode') == 'real_ui'
        except Exception as exc:
            error = str(exc)
            (raw / 'error.txt').write_text(error, encoding='utf-8')
            (raw / 'logcat.txt').write_text(adb('logcat', '-d', '-s', 'BenchmarkObserver:*', 'AndroidRuntime:*', check=False).stdout, encoding='utf-8')
        finally:
            adb('uninstall', bundle, check=False)
    raw_observations = raw / 'observations.jsonl'
    raw_observations.write_text(''.join(json.dumps(row) + '\n' for row in observations), encoding='utf-8')
    if error is None:
        scorer = migration / 'android/evaluator/run-semantic.mjs'
        scored = subprocess.run(['node', str(scorer), '--project', str(project), '--role', args.role, '--output', str(output), '--observations', str(raw_observations), '--native-device', args.serial, '--apk', str(apk), '--probe-candidate', config.get('probeCandidate', 'role')], capture_output=True, text=True, encoding='utf-8', errors='replace')
        (raw / 'scorer.txt').write_text(scored.stdout + scored.stderr, encoding='utf-8')
        if scored.returncode:
            error = scored.stderr or scored.stdout
    if error is not None:
        report = {'schemaVersion': 1, 'taskId': contract['taskId'], 'platform': 'android', 'role': args.role, 'semantic': {'cases': [{'caseId': c['caseId'], 'traceDigest': c['traceDigest'], 'status': 'not_scored', 'diagnostic': error} for c in contract['cases']]}, 'diagnostics': {'error': error}}
    else:
        report = json.loads(output.read_text())
    by_id = {row['caseId']: row for row in observations}
    for row in report['semantic']['cases']:
        observed = by_id.get(row['caseId'], {})
        row['uiInteractions'] = observed.get('uiInteractions', [])
        if observed.get('realUiVerified') is not True:
            row['status'] = 'not_scored'
            row.setdefault('diagnostic', 'Missing real OS input proof')
    rows = report['semantic']['cases']
    summary = {key: sum(row['status'] == value for row in rows) for key, value in [('passed', 'pass'), ('failed', 'fail'), ('notScored', 'not_scored')]}
    summary['total'] = len(rows)
    report['semantic'].update(summary)
    report['semantic']['summary'] = summary
    report['semantic']['checkpointSummary'], report['semantic']['taskCheckpoints'] = score_checkpoints(contract['checkpoints'], rows)
    report['uiInteractionMode'] = 'real_ui'
    report['diagnostics']['rawEvidence'] = {'path': raw.name, 'files': [{'path': p.name, 'sha256': hashlib.sha256(p.read_bytes()).hexdigest()} for p in sorted(raw.iterdir()) if p.is_file()]}
    output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(summary), flush=True)
    return 0 if summary['notScored'] == 0 and summary['failed' if args.role == 'base' else 'passed'] == len(rows) else 1


if __name__ == '__main__':
    raise SystemExit(main())
