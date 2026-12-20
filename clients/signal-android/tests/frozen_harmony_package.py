"""Freeze a source-verified HAP before acquiring either device lease."""
from pathlib import Path
import hashlib, json, shutil, sys

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from build_runtime_arkts import source_manifest
from ltb_filelock import LOCK_EX, flock, lock_path

def freeze(project: Path, destination: Path) -> dict:
    project=project.resolve()
    destination.mkdir(parents=True,exist_ok=False)
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lease:
        flock(lease,LOCK_EX)
        receipt_bytes=(project/'.benchmark-build-receipt.json').read_bytes()
        receipt=json.loads(receipt_bytes)
        assert receipt['passed'] and receipt['sources']==source_manifest(project)
        artifact=receipt['artifacts'][0]
        original=(project/artifact['path']).resolve()
        assert original.is_relative_to(project)
        assert hashlib.sha256(original.read_bytes()).hexdigest()==artifact['sha256']
        package=destination/'subject.hap';shutil.copy2(original,package)
        assert hashlib.sha256(package.read_bytes()).hexdigest()==artifact['sha256']
        assert receipt['sources']==source_manifest(project)
        assert (project/'.benchmark-build-receipt.json').read_bytes()==receipt_bytes
        (destination/'build-receipt.json').write_bytes(receipt_bytes)
    record=dict(project=str(project),receipt=receipt,artifact=artifact,package=str(package),
                receiptSha256=hashlib.sha256(receipt_bytes).hexdigest())
    (destination/'freeze.json').write_text(json.dumps(record,indent=2),encoding='utf8')
    return record
