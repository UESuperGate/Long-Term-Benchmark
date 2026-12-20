"""Check the real HTTP boundary before attributing failures to the system agent."""
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import shutil
import socket
import sys
import time
import urllib.request
import urllib.error

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--one-rate-limit', action='store_true')
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
report = {'passed': False, 'hostBoundaryOnly': True, 'applicationInstalled': False}
child = None
port = None
for source in [Path(__file__),Path(__file__).with_name('request_agent_probe_service.py'),Path(__file__).with_name('exclusive_http_server.py')]:
    shutil.copy2(source,out/source.name)
try:
    with (out / 'stdout.log').open('wb') as stdout, (out / 'stderr.log').open('wb') as stderr:
        command = [sys.executable, str(Path(__file__).with_name('request_agent_probe_service.py')),
            '--evidence', str(out / 'service'), '--port', '0']
        if a.one_rate_limit: command.extend(['--one-rate-limit', '--rate-limit-seconds', '3'])
        child = subprocess.Popen(command, cwd=ROOT,
            stdout=stdout, stderr=stderr, creationflags=subprocess.CREATE_NO_WINDOW)
    for _ in range(100):
        assert child.poll() is None, 'Probe HTTP listener failed'
        if (out / 'service/service.json').exists(): break
        time.sleep(.05)
    health = json.loads((out / 'service/service.json').read_text())
    port=health['port']
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    rows = json.loads((ROOT / 'audits/wikipedia_full_migration_20261210/mathjax-font-closure-v1/report.json').read_text())['resources']
    def fetch(index):
        with opener.open('http://127.0.0.1:'+str(port)+'/resource/' + str(index), timeout=30) as response:
            return hashlib.sha256(response.read()).hexdigest()
    with ThreadPoolExecutor(max_workers=4) as executor:
        pending = executor.submit(fetch, 0)
        time.sleep(.4)
        assert not pending.done(), 'Network gate released before HOME evidence'
        report['gateHeldBeforeHomeEvidence'] = True
        (out / 'service/home-confirmed.json').write_text(json.dumps({'hostPreflightOnly': True, 'at': time.time()}))
        if a.one_rate_limit:
            try:
                pending.result()
                raise AssertionError('Expected the real one-time HTTP 429')
            except urllib.error.HTTPError as error:
                assert error.code == 429 and error.headers['Retry-After'] == '3'
                error.close()
            time.sleep(3)
            assert fetch(0) == rows[0]['sha256']
            report['one429ThenRealRetryHashMatch'] = True
            events=[json.loads(line) for line in (out/'service/requests.jsonl').read_text().splitlines()]
            limited=next(row for row in events if row['phase']=='one-rate-limit-after-home')
            retried=next(row for row in events if row['phase']=='requested' and row['index']==0 and row['monotonic']>=limited['monotonic'])
            assert retried['monotonic']-limited['monotonic']>=3
            report['realRetryDelaySeconds']=retried['monotonic']-limited['monotonic']
        else:
            assert pending.result() == rows[0]['sha256']
        hashes = list(executor.map(fetch, range(1, 40)))
        assert hashes == [row['sha256'] for row in rows[1:]]
    report.update(passed=True, resourceCount=40, allCapturedHashesMatch=True, exclusiveBind=health['exclusiveBind'])
except Exception as error:
    report['errorType'] = type(error).__name__
    report['error'] = str(error)
finally:
    if child is not None:
        if child.poll() is None:
            try:child.terminate();child.wait(timeout=15)
            except Exception as error:report['serviceCleanupErrorType']=type(error).__name__
        report['ownedServiceProcessAbsent'] = child.poll() is not None
        report['passed']=report['passed'] and report['ownedServiceProcessAbsent']
    if port is not None:
        with socket.socket() as probe:
            probe.settimeout(1)
            report['ownedListenerAbsenceVerified']=probe.connect_ex(('127.0.0.1',port))!=0
        report['passed']=report['passed'] and report['ownedListenerAbsenceVerified']
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
