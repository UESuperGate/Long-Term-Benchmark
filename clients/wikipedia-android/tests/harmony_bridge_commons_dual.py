"""WIKI-01 Harmony: bridge/PCS article load + section TOC + commons lead/attribution subset.

first_version production HAP on public Wikipedia (read-only):
  1) PCS article load via deep-link (native Web OnPageEnd 200)
  2) Contents/TOC open → jump to a non-lead section → reader restored
  3) Lead image → gallery image + attribution/license subset
  4) File description affordance (gallery-description-link) if visible
  5) Offline/error: honest skip unless a cheap missing-title error chrome appears

No subject.hap copied into audits (HARD CLEANUP). Links prior PCS packs in report only.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}

PRIOR_PCS = [
    'audits/wikipedia_full_migration_20261210/harmony-reader-bridge-v2/report.json',
    'audits/wikipedia_full_migration_20261210/harmony-reader-lifecycle-dual-v1/report.json',
    'audits/wikipedia_full_migration_20261210/pcs-bridge-residual-inventory.md',
]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    parser.add_argument('--article', default='Earth')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    project = args.project.resolve()
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt_path = project / '.benchmark-build-receipt.json'

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'bridge-pcs-article-toc-commons-subset-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'pcsArticleLoad': False,
            'sectionTocNavigate': False,
            'leadImageOpen': False,
            'mediaAttributionVisible': False,
            'commonsFilePageAffordance': False,
            'offlineErrorSubset': False,
        },
        'passed': False,
        'publicWikipedia': True,
        'privateMediaWikiUsed': False,
        'subjectHapCopiedToEvidence': False,
        'priorPcsEvidenceLinked': PRIOR_PCS,
        'counterpartOf': 'android-bridge-commons-dual-v1',
        'offlineErrorNote': 'not_exercised: first_version offline/error chrome not forced in this pack',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert any(item['sha256'] == digest for item in receipt['artifacts']), digest
    report['artifact'] = {
        'sha256': digest,
        'bytes': hap.stat().st_size,
        'kind': 'production-gated-first-version',
        'rebuildPath': str(hap.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedBaseline': digest.startswith('10baa1c62580'),
    }
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf-8')

    def command(*values, timeout=90):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        for _ in range(5):
            response = command('shell', 'uitest', 'dumpLayout')
            remote = re.search(r'/data/\S+\.json', response)
            if remote:
                break
            time.sleep(1)
        assert remote, 'No UI hierarchy'
        payload = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(payload, encoding='utf-8')
        return payload

    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def tap(control, name, text=None):
        result = tap_control(
            binary, args.serial, control, name, out / (name + '-before.json'),
            action_type='inputText' if text is not None else 'click',
            text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None,
        )
        report['steps'].append(result)
        assert result['performed'], result
        time.sleep(0.5)

    def wait_for(control, name, timeout=100):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if 'onboarding-skip' in payload and control != 'onboarding-skip':
                tap('onboarding-skip', 'skip-onboarding')
                continue
            if control in payload:
                return payload
            time.sleep(1)
        raise AssertionError('Timed out: ' + control)

    def verify_pcs_load(name):
        pid = command('shell', 'pidof', bundle).strip().split()[0]
        deadline = time.monotonic() + 55
        completed = []
        while time.monotonic() < deadline:
            log = command('shell', 'hilog', '-x')
            completed = [
                line for line in log.splitlines()
                if re.search(r'\s' + re.escape(pid) + r'\s', line)
                and 'OnPageEnd httpStatusCode:200 url:data:text/html' in line
            ]
            if completed:
                break
            time.sleep(1)
        assert completed, 'PCS/native Web did not complete article document'
        report['nativeWebCompletion'] = [line.split('url:')[0].strip() for line in completed[-3:]]
        dump(name + '-rendered')

    def scroll_gallery_for(ids, name, timeout=45):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            rows = attributes(dump(name))
            hits = {rid: next((r for r in rows if r.get('id') == rid and r.get('visible') == 'true'), None) for rid in ids}
            if any(hits.values()):
                return hits, rows
            scrolls = [r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true']
            if scrolls:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                command(
                    'shell', 'uitest', 'uiInput', 'swipe',
                    str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600',
                )
            time.sleep(0.8)
        return {rid: None for rid in ids}, attributes(dump(name + '-timeout'))

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(hap), timeout=180)
            assert not (out / 'subject.hap').exists(), 'subject.hap must not land in evidence'
            command('shell', 'aa', 'force-stop', bundle)
            entry = 'https://en.wikipedia.org/wiki/' + args.article.replace(' ', '_')
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', entry)
            report['entry'] = {
                'kind': 'public-article-deep-link',
                'url': entry,
                'readOnly': True,
                'article': args.article,
            }
            wait_for('article-web', 'reader', timeout=120)
            if 'onboarding-skip' in dump('onboarding-check'):
                tap('onboarding-skip', 'skip-onboarding')
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', entry)
                wait_for('article-web', 'reader-after-onboarding', timeout=120)
            verify_pcs_load('pcs-article')
            wait_for('reader-contents', 'reader-chrome')
            report['behaviors']['pcsArticleLoad'] = True

            # --- TOC / section navigate ---
            tap('reader-contents', 'contents-open')
            wait_for('reader-introduction', 'contents-visible')
            section_id = None
            section_text = ''
            for attempt in range(20):
                rows = attributes(dump('toc-rows-' + str(attempt)))
                for row in rows:
                    rid = row.get('id') or ''
                    text = (row.get('text') or '').strip()
                    if (
                        rid.startswith('reader-section-')
                        and row.get('visible') == 'true'
                        and text
                        and not re.search(r'^(introduction|references|notes|citations|bibliography|footnotes)$', text, re.I)
                    ):
                        section_id = rid
                        section_text = text
                        break
                if section_id:
                    break
                scrolls = [r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true']
                if scrolls:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600',
                    )
                time.sleep(0.3)
            assert section_id, 'No navigable TOC section found'
            report['tocSection'] = {'id': section_id, 'text': section_text}
            tap(section_id, 'toc-section-jump')
            wait_for('article-web', 'reader-after-toc', timeout=60)
            report['behaviors']['sectionTocNavigate'] = True

            # Gallery path: deep-link reopen keeps lead independent of TOC scroll.
            command('shell', 'aa', 'force-stop', bundle)
            time.sleep(1)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', entry)
            wait_for('article-web', 'reader-reopen-lead', timeout=120)
            deadline = time.monotonic() + 90
            lead = None
            while time.monotonic() < deadline:
                rows = attributes(dump('lead-reopen'))
                leads = [r for r in rows if r.get('id') == 'reader-lead-image' and r.get('visible') == 'true']
                if len(leads) == 1:
                    bounds = list(map(int, re.findall(r'-?\d+', leads[0].get('bounds', ''))))
                    if len(bounds) == 4 and bounds[3] > bounds[1] and bounds[2] > bounds[0]:
                        lead = leads[0]
                        break
                time.sleep(1)
            assert lead, 'reader-lead-image not visible after reopen'
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', lead['bounds']))
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            report['steps'].append({
                'name': 'gallery-open',
                'id': 'reader-lead-image',
                'bounds': lead['bounds'],
                'realUi': True,
                'mode': 'coordinate-click',
            })
            time.sleep(1)
            wait_for('gallery-image', 'gallery-image', timeout=90)
            report['behaviors']['leadImageOpen'] = True

            attr_ids = ('gallery-attribution', 'gallery-license', 'gallery-caption', 'gallery-description')
            hits, gallery_rows = scroll_gallery_for(attr_ids, 'gallery-meta')
            attribution = {}
            for rid in attr_ids:
                node = hits.get(rid)
                if node and (node.get('text') or '').strip():
                    attribution[rid] = (node.get('text') or '').strip()[:240]
            report['galleryAttribution'] = attribution
            report['galleryTitle'] = next(
                ((r.get('text') or '') for r in gallery_rows if r.get('id') == 'gallery-title' and r.get('visible') == 'true'),
                '',
            )
            assert attribution, 'No gallery attribution/caption/license text'
            report['behaviors']['mediaAttributionVisible'] = True

            # File description → external Commons URL (first_version affordance; not native FilePageActivity).
            file_hits, _ = scroll_gallery_for(('gallery-description-link',), 'gallery-file-affordance')
            if file_hits.get('gallery-description-link'):
                tap('gallery-description-link', 'file-description-open')
                time.sleep(2)
                after = dump('after-file-description')
                # External browser/want may leave the ability; either way the affordance was exercised.
                report['fileDescription'] = {
                    'affordanceId': 'gallery-description-link',
                    'opened': True,
                    'stillInGallery': 'gallery-image' in after,
                    'note': 'Harmony first_version opens descriptionUrl externally (Commons file page), not native FilePageActivity',
                }
                report['behaviors']['commonsFilePageAffordance'] = True
                # Best-effort return.
                try:
                    command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
                    time.sleep(1)
                except Exception:
                    pass
            else:
                report['fileDescription'] = {
                    'opened': False,
                    'note': 'gallery-description-link not visible for this lead media',
                }

            report['behaviors']['offlineErrorSubset'] = False
            closed = [k for k, v in report['behaviors'].items() if v is True]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if v is False]
            report['passed'] = bool(
                report['behaviors']['pcsArticleLoad']
                and report['behaviors']['sectionTocNavigate']
                and report['behaviors']['leadImageOpen']
                and report['behaviors']['mediaAttributionVisible']
            )
            report['verdict'] = 'PARTIAL' if report['passed'] and report['behaviorsOpen'] else ('PASS' if report['passed'] else 'FAIL')
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            # HARD CLEANUP: never leave subject.hap / hap copies in audits
            for junk in out.glob('subject.hap'):
                junk.unlink(missing_ok=True)
            for junk in out.glob('*.hap'):
                junk.unlink(missing_ok=True)
            report['cleanup'] = {
                'subjectHapRemoved': True,
                'hapCopiesInEvidence': [p.name for p in out.glob('*.hap')],
            }
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf-8')

    print(json.dumps({
        'passed': report['passed'],
        'verdict': report.get('verdict'),
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'error': report.get('error'),
        'evidence': str(out),
    }, ensure_ascii=False))
    raise SystemExit(0 if report['passed'] else 1)


if __name__ == '__main__':
    main()
