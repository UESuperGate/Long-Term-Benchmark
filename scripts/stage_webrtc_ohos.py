"""Freeze a separately writable OHOS tree from the verified 7871k Git inputs."""
from pathlib import Path
import argparse, hashlib, json, shutil, subprocess, time

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--source-report', type=Path, required=True)
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    source = ROOT/'_sources/signal-webrtc-7871k/src'
    target = ROOT/'_sources/signal-webrtc-ohos-7871k/src'
    assert not target.exists()
    inputs = json.loads(args.source_report.read_text(encoding='utf8'))
    assert inputs['passed'] and inputs['webrtcTag'] == '7871k'
    assert inputs['webrtcCommit'] == '4b0e77c26cef9905817a2e78cd60e61bde18afa0'
    assert len(inputs['results']) == 69 and all(row['passed'] for row in inputs['results'])
    repos = [dict(path='src', commit=inputs['webrtcCommit'])] + inputs['results']
    record = dict(passed=False, sourcePreparationOnly=True, sdkBuildPassed=False,
                  agentResult=False, webrtcTag='7871k', target=str(target), repositories=[])
    try:
        for row in repos:
            directory = source.parent/row['path']
            head = subprocess.check_output(['git','-C',str(directory),'rev-parse','HEAD'],text=True).strip()
            assert head == row['commit'], row['path']
            assert not subprocess.check_output(['git','-C',str(directory),'diff','--name-only'],text=True).strip(), row['path']
            record['repositories'].append(dict(path=row['path'], commit=head))
        assert shutil.disk_usage(source).free > 12 * 1024**3
        started = time.monotonic()
        # Nested repositories stay in the pristine tree. Never mutate the inputs
        # or carry old output/generated files into the new release's adapter.
        shutil.copytree(source, target, ignore=shutil.ignore_patterns('.git', 'out', '__pycache__'))
        record['copySeconds'] = round(time.monotonic()-started, 2)
        record['depsSha256'] = hashlib.sha256((target/'DEPS').read_bytes()).hexdigest()
        assert record['depsSha256'] == inputs['depsSha256']
        record['passed'] = True
    except Exception as error:
        record['error'] = str(error)
        raise
    finally:
        (out/'report.json').write_text(json.dumps(record,indent=2),encoding='utf8')
    print(json.dumps({k:v for k,v in record.items() if k!='repositories'}))

if __name__ == '__main__':
    main()
