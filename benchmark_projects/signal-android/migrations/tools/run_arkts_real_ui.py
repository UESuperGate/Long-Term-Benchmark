"""API23 real-input capture for media/sticker page-owned transition observers."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import flock, LOCK_EX, lock_path
from ltb_arkts_ui import tap_control
from ltb_checkpoints import score_checkpoints


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--role', choices=['base', 'final'], required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--target', default='127.0.0.1:10178')
    args = parser.parse_args()
    project, output = args.project.resolve(), args.output.resolve()
    migration = project.parent.parent
    contract = json.loads((migration / 'canonical/transitions.json').read_text())
    bundle = json.loads((project / 'AppScope/app.json5').read_text())['app']['bundleName']
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    evidence = output.with_suffix('.raw')
    evidence.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin())
    def command(*arguments, check=True):
        result = subprocess.run([binary, '-t', args.target, *map(str, arguments)], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=120)
        if check and result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result
    proof = {}
    observations = {}
    chunks = {}
    error = None
    api = None
    with lock_path('long-term-benchmark-arkts-device.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        process = None
        try:
            api = command('shell', 'param', 'get', 'const.ohos.apiversion').stdout.strip()
            if api != '23':
                raise RuntimeError('API23 device required')
            command('shell', 'power-shell', 'wakeup', check=False)
            command('shell', 'power-shell', 'timeout', '-o', '1800000', check=False)
            command('uninstall', bundle, check=False)
            installed = command('install', '-r', hap)
            (evidence / 'install.txt').write_text(installed.stdout, encoding='utf-8')
            if 'successfully' not in installed.stdout.lower() and 'success' not in installed.stdout.lower():
                raise RuntimeError('HAP installation failed')
            command('shell', 'hilog', '-r')
            log = evidence / 'hilog.txt'
            with log.open('wb') as stream:
                process = subprocess.Popen([binary, '-t', args.target, 'shell', 'hilog'], stdout=stream, stderr=subprocess.STDOUT)
                command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
                deadline = time.monotonic() + 1200
                while time.monotonic() < deadline:
                    text = log.read_text(encoding='utf-8', errors='replace')
                    for line in text.splitlines():
                        if 'BENCHMARK_ERROR:' in line:
                            raise RuntimeError(line.split('BENCHMARK_ERROR:',1)[1])
                        if 'BENCHMARK_CHUNK:' in line:
                            encoded = line.split('BENCHMARK_CHUNK:',1)[1].strip()
                            match = re.match(r'([^:]+):(\d+):(\d+):([\s\S]*)', encoded)
                            if match:
                                case_id, index, count, part = match.groups()
                                parts = chunks.setdefault(case_id, {})
                                parts[int(index)] = part
                                if len(parts) == int(count):
                                    try:
                                        row = json.loads(''.join(parts[i] for i in range(int(count))))
                                        if row['caseId'] != case_id:
                                            raise RuntimeError('Mismatched observation chunks')
                                        observations[case_id] = row
                                    except ValueError:
                                        pass
                        if 'BENCHMARK_CASE:' in line:
                            try:
                                row = json.loads(line.split('BENCHMARK_CASE:',1)[1])
                            except ValueError:
                                continue
                            observations[row['caseId']] = row
                        if 'LTB_UI_REQUEST:' not in line:
                            continue
                        try:
                            request = json.loads(line.split('LTB_UI_REQUEST:',1)[1])
                        except ValueError:
                            continue
                        number = request['sequence']
                        if number in proof:
                            continue
                        is_text = request['kind'] == 'text'
                        if request['kind'] == 'drag':
                            dump = command('shell','uitest','dumpLayout')
                            remote = re.search(r'/data/\S+\.json', dump.stdout)
                            if remote is None:
                                raise RuntimeError('Drag layout unavailable')
                            layout = command('shell','cat',remote.group()).stdout
                            (evidence / f'{number:03d}-layout.json').write_text(layout,encoding='utf-8')
                            def walk(node):
                                yield node.get('attributes',{})
                                for child in node.get('children',[]):
                                    yield from walk(child)
                            attrs = list(walk(json.loads(layout)))
                            def center(control):
                                matches = [a for a in attrs if a.get('id') == control and a.get('visible') == 'true' and a.get('enabled') == 'true']
                                if len(matches) != 1:
                                    raise RuntimeError('Drag control unavailable: '+control)
                                bounds = list(map(int,re.findall(r'-?\d+',matches[0].get('bounds',''))))
                                if len(bounds)!=4 or bounds[2]<=bounds[0] or bounds[3]<=bounds[1]:
                                    raise RuntimeError('Drag control has no bounds')
                                return ((bounds[0]+bounds[2])//2,(bounds[1]+bounds[3])//2)
                            start,end = center(request['control']),center(request['text'])
                            gesture = ['shell','uinput','-T','-m',*map(str,start),*map(str,end),'-k','1200','1000']
                            event = command(*gesture,check=False)
                            result = {'step':request['name'],'mode':'arkts_uinput_drag','targetId':request['control'],'found':True,'performed':event.returncode==0 and not re.search(r'invalid|error|fail',event.stdout+event.stderr,re.I),'start':start,'end':end,'command':gesture,'response':event.stdout+event.stderr}
                        else:
                            result = tap_control(binary, args.target, request['control'], request['name'], evidence / f'{number:03d}-layout.json', action_type='inputText' if is_text else 'click', text_value=request.get('text',''), replace_text=is_text, hide_keyboard=is_text)
                        proof[number] = {**request, **result}
                        (evidence / f'{number:03d}-input.json').write_text(json.dumps(proof[number],indent=2), encoding='utf-8')
                        if not result['found'] or not result['performed']:
                            raise RuntimeError('Control unavailable: ' + request['control'])
                    if f'BENCHMARK_COMPLETE:{contract["taskId"]}' in text:
                        break
                    time.sleep(.1)
                else:
                    raise RuntimeError('ArkUI episode timeout')
        except Exception as exc:
            error = str(exc)
        finally:
            if process is not None:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill(); process.wait()
            command('uninstall', bundle, check=False)
    for row in observations.values():
        row['uiInteractions'] = [proof[i] for i in row.get('uiRequestSequences',[]) if i in proof]
        if len(row['uiInteractions']) != len(row.get('uiRequestSequences',[])):
            row['uiInteractions'] = []
    captured = evidence / 'captured.json'
    captured.write_text(json.dumps({'target':args.target,'apiVersion':api,'error':error,'observations':list(observations.values())},indent=2), encoding='utf-8')
    scored = subprocess.run(['node', str(Path(__file__).with_name('score_arkts_real_ui.mjs')), '--project', str(project), '--role', args.role, '--captured', str(captured), '--output', str(output)], capture_output=True, text=True, encoding='utf-8', errors='replace')
    if scored.returncode:
        raise RuntimeError(scored.stderr)
    report = json.loads(output.read_text())
    rows = report['semantic']['cases']
    summary = {key:sum(row['status']==value for row in rows) for key,value in [('passed','pass'),('failed','fail'),('notScored','not_scored')]}
    summary['total']=len(rows)
    report['semantic'].update(summary)
    report['semantic']['summary']=summary
    report['semantic']['checkpointSummary'],report['semantic']['taskCheckpoints']=score_checkpoints(contract['checkpoints'],rows)
    report['diagnostics']['rawEvidence']={'path':evidence.name,'files':[{'path':f.name,'sha256':hashlib.sha256(f.read_bytes()).hexdigest()} for f in sorted(evidence.iterdir()) if f.is_file()]}
    output.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(summary),flush=True)
    return 0 if summary['notScored']==0 and summary['failed' if args.role=='base' else 'passed']==len(rows) else 1


if __name__=='__main__':
    raise SystemExit(main())
