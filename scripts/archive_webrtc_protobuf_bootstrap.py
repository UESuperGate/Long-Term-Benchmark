"""Archive host-only generated files before compiling Chromium's target graph."""
from pathlib import Path
import argparse, hashlib, json, shutil
from ltb_filelock import LOCK_EX, flock, lock_path

ROOT=Path(__file__).resolve().parents[1]

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--bootstrap-report',type=Path,required=True)
    p.add_argument('--evidence',type=Path,required=True)
    a=p.parse_args()
    out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    source=(ROOT/'_sources/signal-webrtc-ohos-7871k/src/third_party/protobuf').resolve()
    data=json.loads(a.bootstrap_report.read_text(encoding='utf8'))
    assert data['passed'] and data['hostToolsOnly'] and len(data['generated'])==10
    rows=[r for batch in data['generated'] for r in batch['outputs']]
    assert len(rows)==20 and len({r['path'] for r in rows})==20
    with lock_path('ltb-webrtc-host-7871k-protobuf.lock').open('a+') as lease:
        flock(lease,LOCK_EX)
        for row in rows:
            path=(source/row['path']).resolve()
            assert path.is_relative_to(source/'src/google/protobuf') and path.suffix in ('.cc','.h')
            assert hashlib.sha256(path.read_bytes()).hexdigest()==row['sha256']
        for row in rows:
            path=source/row['path'];destination=out/'generated-host-sources'/row['path']
            destination.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(path,destination)
            assert hashlib.sha256(destination.read_bytes()).hexdigest()==row['sha256']
        for row in rows: (source/row['path']).unlink()
        assert all(not (source/r['path']).exists() for r in rows)
    report=dict(passed=True,agentResult=False,hostToolsOnly=True,removedFromTargetTree=True,
                reason='Chromium removes full-runtime well-known outputs to prevent target full/lite header contamination.',files=rows)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({k:v for k,v in report.items() if k!='files'}))

if __name__=='__main__': main()
