"""Create only explicitly selected absent canonical pages on local MediaWiki."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
from task04_mediawiki_fixture import seed_article

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--include-original', action='store_true')
p.add_argument('--include-saved-projections', action='store_true')
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'test-source.py')
shutil.copy2(Path(__file__).with_name('task04_mediawiki_fixture.py'), out / 'fixture-source.py')
report = {'passed': False, 'serviceFixtureOnly': True, 'clientStateInjected': False,
          'canonicalCaseVerdict': False, 'nativeValidationPending': True, 'pages': []}
try:
    titles=['Ada_Lovelace', 'Paris'] + (['Original_Title'] if a.include_original else [])
    if a.include_saved_projections:
        titles+=['Cafe','Tea','Default_only','Default_and_travel','Travel_only','Grace_Hopper','Synced_Article']
    for title in titles:
        report['pages'].append(seed_article(title, canonical=True))
    report['identities'] = ['en:Ada_Lovelace', 'en:Paris', 'fr:Paris']
    report['frenchBinding'] = 'Separate anonymous client WikiSite http://localhost:81/fr to the same true local MediaWiki; no separate French server or French login claim'
    report['passed'] = True
except Exception as error:
    report['errorType'] = type(error).__name__
    report['error'] = str(error)
finally:
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
