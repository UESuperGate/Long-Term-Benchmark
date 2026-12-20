"""Honest block: private MediaWiki lacks Wikibase for wbsetdescription / Commons wbsetlabel."""
from __future__ import annotations
import argparse, hashlib, json, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


def fetch(url: str) -> tuple[int, bytes]:
    req = urllib.request.Request(url, headers={'User-Agent': 'LTB-private-integration/1.0'})
    try:
        with urllib.request.urlopen(req, timeout=30) as reply:
            return reply.status, reply.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--origin', default='http://127.0.0.1:18765')
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report = {
        'passed': False,
        'agentResult': False,
        'feature': 'wikidata-commons-description-paths',
        'kind': 'honest-blocked-private-wiki',
        'origin': args.origin,
        'reason': (
            'Private MediaWiki fixture does not install Wikibase / Commons structured-data; '
            'wbsetdescription and Commons wbsetlabel publish cannot be proven against '
            f'{args.origin} without changing the frozen private service. '
            'Public Wikidata/Commons writes are out of scope for private-fixture publish regressions.'
        ),
        'fullClientParity': False,
    }
    status, body = fetch(args.origin + '/w/api.php?action=query&meta=siteinfo&siprop=extensions|general&format=json')
    (out / 'siteinfo-extensions.json').write_bytes(body)
    report['siteinfoStatus'] = status
    data = json.loads(body.decode('utf8'))
    extensions = [item.get('name', '') for item in data.get('query', {}).get('extensions', [])]
    report['extensionsPresent'] = sorted(extensions)
    report['general'] = {
        'wikiid': data.get('query', {}).get('general', {}).get('wikiid'),
        'lang': data.get('query', {}).get('general', {}).get('lang'),
    }
    report['wikibaseExtensionPresent'] = any('wikibase' in name.lower() for name in extensions)
    report['commonsExtensionPresent'] = any(name.lower() in ('wikibasefilerepo', 'commonsmetadata') or 'commons' == name.lower() for name in extensions)
    for action in ('wbsetdescription', 'wbsetlabel'):
        code, payload = fetch(args.origin + f'/w/api.php?action={action}&format=json')
        path = out / f'{action}-probe.json'
        path.write_bytes(payload)
        try:
            parsed = json.loads(payload.decode('utf8'))
        except Exception:
            parsed = {'raw': payload.decode('utf8', 'replace')[:500]}
        report[action + 'Probe'] = {
            'status': code,
            'errorCode': (parsed.get('error') or {}).get('code') or (parsed.get('errors') or [{}])[0].get('code'),
            'bodyPreview': payload.decode('utf8', 'replace')[:400],
            'note': 'Unrecognized/missing Wikibase action on private wiki is not a publish proof',
        }
    report['clientPathsImplemented'] = {
        'englishShortDescription': 'MediaWiki.submitDescription local section-0 {{Short description}}',
        'wikidataWbsetdescription': 'MediaWiki.submitDescription non-local path',
        'commonsWbsetlabel': 'MediaWiki.submitCaption',
        'unitCoverage': 'core.test.cjs Wikidata + Commons caption protocol mocks',
    }
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({k: report[k] for k in ('passed', 'kind', 'wikibaseExtensionPresent', 'feature')}, ensure_ascii=False))


if __name__ == '__main__':
    main()
