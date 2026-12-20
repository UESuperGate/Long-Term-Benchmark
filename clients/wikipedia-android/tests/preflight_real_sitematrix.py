"""Read the genuine public SiteMatrix API without changing the local service."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import urllib.parse
import urllib.request

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--origin', choices=['en.wikipedia.org', 'meta.wikimedia.org', 'www.mediawiki.org'], default='en.wikipedia.org')
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'test-source.py')
query = urllib.parse.urlencode({'action': 'sitematrix', 'smtype': 'language',
    'smlangprop': 'code|name|localname', 'format': 'json', 'formatversion': 2})
url = 'https://' + a.origin + '/w/api.php?' + query
report = {'realPublicBackend': True, 'responseRewritten': False, 'localServiceChanged': False, 'url': url}
try:
    request = urllib.request.Request(url, headers={
        'User-Agent': 'LongTermBenchmarkMigration/1.0 (read-only client integration verification)',
        'Accept-Encoding': 'identity'})
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    report['environmentProxyDisabled'] = True
    with opener.open(request, timeout=25) as response:
        body = response.read()
        payload = json.loads(body)
        (out / 'response.json').write_bytes(body)
        report.update(httpStatus=response.status, sha256=hashlib.sha256(body).hexdigest(),
            bytes=len(body), hasSiteMatrix='sitematrix' in payload,
            errorCode=payload.get('error', {}).get('code'))
        codes = {row.get('code') for row in payload.get('sitematrix', {}).values() if isinstance(row, dict)}
        report.update(englishPresent='en' in codes, frenchPresent='fr' in codes)
except Exception as error:
    report.update(errorType=type(error).__name__, error=str(error), httpStatus=getattr(error, 'code', None))
finally:
    report['passed'] = report.get('httpStatus') == 200 and report.get('hasSiteMatrix', False) and report.get('englishPresent', False) and report.get('frenchPresent', False)
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
