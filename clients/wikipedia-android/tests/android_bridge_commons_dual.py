"""WIKI-01 Android: bridge/PCS article load + section TOC + commons lead/attribution subset.

Public Wikipedia prodDebug APK (baseline c286ec73… preferred):
  1) Article deep-link load (PCS/mobile-html reader chrome)
  2) Contents/TOC → jump to a non-lead section → reader restored
  3) Lead image → gallery + credit/license attribution
  4) Go to image page / File page if reachable from gallery menu
  5) Offline/error: honest skip unless cheap missing-title chrome appears

No APK copied into audits. Counterpart of harmony-bridge-commons-dual-v1.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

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
    'audits/wikipedia_full_migration_20261210/android-reader-lifecycle-dual-v1/report.json',
    'audits/wikipedia_full_migration_20261210/android-pronunciation-current-v1/report.json',
    'audits/wikipedia_full_migration_20261210/pcs-bridge-residual-inventory.md',
]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article', default='Earth')
    parser.add_argument(
        '--apk',
        type=Path,
        default=ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk',
    )
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = 'org.wikipedia'
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    apk = args.apk.resolve()

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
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
        'subjectApkCopiedToEvidence': False,
        'priorPcsEvidenceLinked': PRIOR_PCS,
        'counterpartOf': 'harmony-bridge-commons-dual-v1',
        'offlineErrorNote': 'not_exercised: first_version offline/error chrome not forced in this pack',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report['artifact'] = {
        'sha256': digest,
        'bytes': apk.stat().st_size,
        'kind': 'upstream-prodDebug-r50566',
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedBaseline': digest.startswith('c286ec73a08b') or digest.startswith('62178bde2ebe'),
    }

    def command(*values, timeout=90):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-bridge-commons-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                command('shell', 'uiautomator', 'dump', remote)
                raw = command('shell', 'cat', remote)
                tree = ET.fromstring(raw)
                (out / (name + '.xml')).write_text(raw, encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(1)

    def matches(tree, value, field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field) == value and n.get('enabled') == 'true']

    def found(tree, value):
        return [
            n for n in tree.iter('node')
            if value in [n.get('resource-id'), n.get('text'), n.get('content-desc')] and n.get('enabled') == 'true'
        ]

    def wait(value, name, field='resource-id', timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            items = matches(tree, value, field) if field == 'resource-id' else found(tree, value)
            if items:
                return items
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds')))
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({
            'name': name,
            'selector': node.get('resource-id') or node.get('text') or node.get('content-desc'),
            'bounds': node.get('bounds'),
            'realUi': True,
        })
        time.sleep(0.8)

    def tap(value, name, field='resource-id'):
        nodes = wait(value, name + '-before', field=field)
        tap_node(nodes[0], name)

    def dismiss_overlays(tree=None, name='overlay'):
        tree = tree if tree is not None else dump(name)
        for value in (
            'com.android.permissioncontroller:id/permission_allow_button',
            package + ':id/closeButton',
            package + ':id/fragment_onboarding_skip_button',
            package + ':id/view_announcement_action_negative',
            'Got it',
            'Skip',
            'CLOSE',
            'Close',
        ):
            hits = found(tree, value)
            if hits:
                tap_node(hits[0], name + '-' + re.sub(r'\W+', '-', value)[-40:])
                time.sleep(0.5)
                return True
        return False

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert not list(out.glob('*.apk')), 'APK must not land in evidence'
            command('shell', 'am', 'force-stop', package)
            entry = 'https://en.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
            launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            (out / 'launch.txt').write_text(launch, encoding='utf8')
            if 'Error:' in launch:
                raise RuntimeError(launch)
            report['entry'] = {
                'kind': 'public-article-deep-link',
                'url': entry,
                'readOnly': True,
                'article': args.article,
            }
            time.sleep(3)
            for attempt in range(12):
                tree = dump('startup-' + str(attempt))
                if matches(tree, package + ':id/page_find_in_article') or matches(tree, package + ':id/page_contents'):
                    break
                if dismiss_overlays(tree):
                    command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
                    time.sleep(2)
                    continue
                time.sleep(1)
            wait(package + ':id/page_contents', 'reader-chrome', timeout=100)
            report['behaviors']['pcsArticleLoad'] = True

            # --- TOC section navigate ---
            tap(package + ':id/page_contents', 'contents-open')
            wait(package + ':id/page_toc_item_text', 'toc-visible', timeout=40)
            section_nodes = []
            for attempt in range(20):
                toc = dump('toc-' + str(attempt))
                section_nodes = [
                    n for n in toc.iter('node')
                    if n.get('resource-id') == package + ':id/page_toc_item_text'
                    and (n.get('text') or '').strip()
                    and not re.search(
                        r'^(introduction|references|notes|citations|bibliography|footnotes)$',
                        (n.get('text') or '').strip(),
                        re.I,
                    )
                ]
                if section_nodes:
                    break
                list_nodes = [
                    n for n in toc.iter('node')
                    if n.get('resource-id') in (
                        package + ':id/toc_list',
                        package + ':id/page_toc_recycler',
                        package + ':id/toc_Recycler',
                    ) or (n.get('class') or '').endswith('RecyclerView')
                ]
                target = list_nodes[0] if list_nodes else next(
                    (n for n in toc.iter('node') if n.get('resource-id') == package + ':id/page_toc_item_text'),
                    None,
                )
                assert target is not None, 'No TOC scroll target'
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', target.get('bounds')))
                command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 80), str((x1 + x2) // 2), str(y1 + 80), '500')
                time.sleep(0.4)
            assert section_nodes, 'No navigable TOC section'
            report['tocSection'] = {'text': section_nodes[0].get('text')}
            tap_node(section_nodes[0], 'toc-section-jump')
            time.sleep(1.5)
            after = dump('after-toc-jump')
            if matches(after, package + ':id/page_toc_item_text') and not matches(after, package + ':id/page_find_in_article'):
                command('shell', 'input', 'keyevent', '4')
                time.sleep(1)
            wait(package + ':id/page_find_in_article', 'reader-after-toc', timeout=40)
            report['behaviors']['sectionTocNavigate'] = True

            # --- Lead image + attribution ---
            header = []
            for attempt in range(14):
                tree = dump('lead-search-' + str(attempt))
                header = matches(tree, package + ':id/view_page_header_image')
                if header:
                    break
                web = next((n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView'), None)
                if web is not None:
                    x1, y1, x2, y2 = map(int, re.findall(r'\d+', web.get('bounds')))
                    command(
                        'shell', 'input', 'swipe',
                        str((x1 + x2) // 2), str(y1 + 160),
                        str((x1 + x2) // 2), str(y2 - 120), '450',
                    )
                time.sleep(0.4)
            if not header:
                command('shell', 'am', 'force-stop', package)
                command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
                time.sleep(3)
                for attempt in range(10):
                    tree = dump('lead-reopen-' + str(attempt))
                    dismiss_overlays(tree)
                    header = matches(tree, package + ':id/view_page_header_image')
                    if header:
                        break
                    time.sleep(1)
            assert header, 'Native lead image not visible'
            tap_node(header[0], 'gallery-open')
            wait(package + ':id/imageView', 'gallery-image', timeout=90)
            report['behaviors']['leadImageOpen'] = True

            gallery = dump('gallery-focus')
            credit = matches(gallery, package + ':id/credit_text')
            license_nodes = matches(gallery, package + ':id/license_text') or found(gallery, 'license')
            # Attribution may be below fold — swipe gallery once.
            if not credit:
                for attempt in range(4):
                    command('shell', 'input', 'swipe', '540', '1600', '540', '700', '500')
                    time.sleep(0.6)
                    gallery = dump('gallery-scroll-' + str(attempt))
                    credit = matches(gallery, package + ':id/credit_text')
                    license_nodes = matches(gallery, package + ':id/license_text') or license_nodes
                    if credit:
                        break
            report['galleryAttribution'] = {
                'hasCredit': bool(credit),
                'creditText': ((credit[0].get('text') or '')[:240] if credit else ''),
                'hasLicense': bool(license_nodes),
                'licenseText': ((license_nodes[0].get('text') or '')[:240] if license_nodes else ''),
            }
            assert credit or license_nodes, 'No gallery credit/license attribution'
            report['behaviors']['mediaAttributionVisible'] = True

            # File page: More options → Go to image page → FilePageActivity.
            file_opened = False
            tree = dump('filepage-probe')
            more = found(tree, 'More options')
            if more:
                tap_node(more[0], 'gallery-more-options')
                time.sleep(1)
                menu = dump('filepage-menu')
                visit = (
                    found(menu, 'Go to image page')
                    or found(menu, package + ':id/menu_gallery_visit_image_page')
                    or found(menu, 'File page')
                )
                if visit:
                    tap_node(visit[0], 'goto-image-page')
                    time.sleep(2.5)
                    after = dump('after-filepage')
                    if (
                        found(after, 'File page')
                        or found(after, 'Add image caption')
                        or found(after, 'Add image tags')
                        or any(
                            'commons' in ((n.get('text') or '') + (n.get('content-desc') or '')).lower()
                            for n in after.iter('node')
                        )
                    ):
                        file_opened = True
            report['fileDescription'] = {
                'opened': file_opened,
                'note': 'Android FilePage via gallery More options → Go to image page',
            }
            report['behaviors']['commonsFilePageAffordance'] = file_opened
            try:
                command('shell', 'input', 'keyevent', '4')
                time.sleep(0.8)
            except Exception:
                pass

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
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            for junk in out.glob('*.apk'):
                junk.unlink(missing_ok=True)
            report['cleanup'] = {
                'apkCopiesInEvidence': [p.name for p in out.glob('*.apk')],
            }
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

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
