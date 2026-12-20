"""Observe public WordPress discovery failures without credentials or server restart."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import urllib.request

from wordpress_error_observer import WordPressErrorObserver

ROOT = Path(__file__).resolve().parents[3]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence', required=True, type=Path)
args = parser.parse_args()
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
report = {'passed': False, 'agentResult': False, 'nativeClientRegression': False,
          'kind': 'public-read-only-discovery-diagnostic', 'attempts': [],
          'observerRemoved': False, 'credentialsUsed': False, 'serviceRestarted': False}
observer = None
try:
    observer = WordPressErrorObserver(ROOT / '_sources/integration-services/wordpress-7.2', out)
    report['observerSourceSha256'] = observer.digest
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    payload = b'<?xml version="1.0"?><methodCall><methodName>system.listMethods</methodName><params/></methodCall>'
    for attempt in range(1, 6):
        request = urllib.request.Request('http://127.0.0.1:18767/blog/xmlrpc.php',
                                        data=payload, headers={'Content-Type': 'text/xml; charset=UTF-8'},
                                        method='POST')
        try:
            with opener.open(request, timeout=30) as response:
                body = response.read()
                assert b'wp.getUsersBlogs' in body
                report['attempts'].append({'attempt': attempt, 'status': response.status,
                                           'bodySha256': hashlib.sha256(body).hexdigest()})
        except urllib.error.HTTPError as error:
            report['attempts'].append({'attempt': attempt, 'status': error.code})
    report['passed'] = all(row['status'] == 200 for row in report['attempts'])
finally:
    if observer:
        report['observerRemoved'] = observer.close()
        if not report['observerRemoved']:
            report['passed'] = False
    shutil.copyfile(__file__, out / 'test-source.py')
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps({'passed': report['passed'], 'observerRemoved': report['observerRemoved'],
                  'statuses': [row['status'] for row in report['attempts']]}))
