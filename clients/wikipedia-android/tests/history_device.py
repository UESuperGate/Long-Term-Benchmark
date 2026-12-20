"""Native History filter/delete/undo regression; no evaluator or injected state."""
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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.baseline')
    parser.add_argument('--history-reentry', action='store_true')
    parser.add_argument('--saved-search-source', action='store_true', help='Also verify the source for saved-list search results')
    parser.add_argument('--metadata', action='store_true', help='Verify the stored display title, description and thumbnail control')
    args = parser.parse_args()
    if args.saved_search_source and not args.history_reentry:
        parser.error('--saved-search-source requires --history-reentry')
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    configured_bundle = re.search(r'"bundleName"\s*:\s*"([^"]+)"', (project / 'AppScope/app.json5').read_text(encoding='utf8'))
    if not configured_bundle or configured_bundle[1] != args.bundle:
        parser.error('--bundle must match the project package name')
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    bundle = args.bundle
    binary = str(hdc_bin())
    report = {'passed': False, 'platform': 'harmony', 'agentResult': False,
              'fullClientParity': False, 'taskBindingsChanged': False,
              'feature': 'history-search-group-delete-undo', 'steps': [], 'checks': {},
              'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
              'productProfile': 'first_version', 'serial': args.serial}
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    def command(*values):
        result = subprocess.run([binary, '-t', args.serial, *values], capture_output=True,
                                text=True, encoding='utf8', errors='replace', timeout=90)
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        output = command('shell', 'uitest', 'dumpLayout')
        remote = re.search(r'/data/\S+\.json', output)
        if not remote:
            raise AssertionError('UI hierarchy missing: ' + output)
        raw = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(raw, encoding='utf8')
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(raw)))

    def visible(rows, control):
        return any(row.get('id') == control and row.get('visible') == 'true' for row in rows)

    def tap(control, name, text=None):
        result = tap_control(binary, args.serial, control, name, out / (name + '-before.json'),
                             action_type='inputText' if text is not None else 'click',
                             text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None)
        report['steps'].append(result)
        assert result['performed'], 'Control unavailable: ' + control
        time.sleep(0.6)

    def wait(control, name):
        deadline = time.monotonic() + 100
        while time.monotonic() < deadline:
            rows = dump(name)
            if visible(rows, control):
                return rows
            if visible(rows, 'onboarding-skip'):
                tap('onboarding-skip', 'skip-onboarding')
            for row in rows:
                if row.get('text') in ('同意', '允许', 'Allow', 'OK') and row.get('visible') == 'true':
                    bounds = list(map(int, re.findall(r'-?\d+', row['bounds'])))
                    command('shell', 'uitest', 'uiInput', 'click', str((bounds[0]+bounds[2])//2), str((bounds[1]+bounds[3])//2))
                    break
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + control)

    installed = False
    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
                flock(build_lock, LOCK_EX)
                receipt = json.loads((project / '.benchmark-build-receipt.json').read_text(encoding='utf8'))
                digest = hashlib.sha256(hap.read_bytes()).hexdigest()
                assert any(item['sha256'] == digest for item in receipt['artifacts'])
                for source in receipt['sources']:
                    assert hashlib.sha256((project / source['path']).read_bytes()).hexdigest() == source['sha256'], source['path']
                report['artifact'] = {'sha256': digest, 'path': str(hap)}
                (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')
                if bundle in command('shell','bm','dump','-a'):
                    raise RuntimeError('The device already has a Wikipedia baseline installation')
                command('install', str(hap))
                installed = True
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            wait('nav-more', 'home')
            tap('nav-more', 'more'); tap('settings', 'settings')
            wait('settings-language', 'language')
            tap('settings-language', 'english', 'en'); tap('save-settings', 'save-settings')
            tap('nav-search', 'search'); wait('search-input', 'search-ready')
            tap('search-input', 'query', args.article)
            article_id = 'article-en-' + args.article
            wait(article_id, 'results'); tap(article_id, 'open-article')
            wait('save-article', 'reader')
            tap('nav-history', 'history'); wait(article_id, 'history-row')
            def visits():
                path='/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'
                state=json.loads(command('shell','cat',path))
                return [row for row in state['history'] if row['page']['language']=='en' and row['page']['title']==args.article]
            recorded=visits()
            assert recorded and recorded[0].get('source')==1, 'Search visit source missing or incorrect'
            report['checks']['searchSourcePersisted'] = True
            rows = dump('history-groups')
            assert any((r.get('id') or '').startswith('history-day-') for r in rows)
            report['checks']['localDateHeader'] = True
            if args.metadata:
                page = recorded[0]['page']
                assert page.get('displayTitle') and page.get('description') and page.get('thumbnail'), page.keys()
                title = re.sub(r'<[^>]*>', '', page['displayTitle'])
                title = title.replace('&amp;', '&').replace('&quot;', '"').replace('&#39;', "'").strip()
                assert any(row.get('id') == article_id and row.get('text') == title
                           and row.get('visible') == 'true' for row in rows)
                assert any(row.get('text') == page['description'] and row.get('visible') == 'true' for row in rows)
                assert visible(rows, 'history-thumbnail-en-' + args.article)
                report['checks']['displayMetadataRendered'] = True
            tap('history-search', 'filter-missing', 'no-such-history-20261215')
            wait('history-empty', 'empty-filter'); assert not visible(dump('filtered-out'), article_id)
            tap('history-search', 'filter-match', args.article.lower())
            wait(article_id, 'filtered-match'); report['checks']['filterAndEmpty'] = True
            tap('history-select-en-' + args.article, 'select-history')
            tap('history-delete-selected', 'delete-history')
            wait('history-empty', 'deleted'); assert not visible(dump('after-delete'), article_id)
            tap('history-undo', 'undo-history'); wait(article_id, 'restored')
            report['checks']['deleteAndUndo'] = True
            assert visits()[0].get('source')==1, 'Undo lost original visit source'
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            wait('nav-history', 'cold-home'); tap('nav-history', 'cold-history'); wait(article_id, 'cold-restored')
            report['checks']['undoSurvivesColdStart'] = True
            if args.history_reentry:
                tap(article_id, 'reopen-from-history')
                wait('save-article', 'history-reentry-reader')
                sources = [entry.get('source') for entry in visits()]
                assert sources[:2] == [4, 1], sources
                report['checks']['historyAndSearchSourcesPersistIndependently'] = True
            if args.saved_search_source:
                tap('save-article', 'save-for-list-search')
                wait('save-to-list-0', 'default-save-list'); tap('save-to-list-0', 'save-to-default-list')
                wait('save-article', 'reader-after-save')
                tap('nav-saved', 'open-saved-lists'); wait('reading-filter', 'saved-search-ready')
                tap('reading-filter', 'filter-saved-lists', args.article)
                saved_result = 'reading-match-en-' + args.article
                wait(saved_result, 'saved-search-result'); tap(saved_result, 'open-saved-search-result')
                wait('save-article', 'saved-search-reader')
                sources = [entry.get('source') for entry in visits()]
                assert sources == [11, 4, 1], sources
                report['historySourcesNewestFirst'] = sources
                report['checks']['savedSearchPreservesReadingListSource'] = True
            report['passed'] = all(report['checks'].values()) and len(report['checks']) == (
                5 + args.history_reentry + args.saved_search_source + args.metadata)
            report['limitations'] = ['Single-day native fixture; multi-day/year-boundary covered by core tests only.',
                                    'Android counterpart and all entry sources remain pending; not dual_pass.']
        except Exception as error:
            report['error'] = str(error)
            raise
        finally:
            try:
                if installed:
                    command('shell', 'aa', 'force-stop', bundle)
                    command('uninstall', bundle)
                    report['uninstalled'] = True
            except Exception as error:
                report['cleanupError'] = str(error)
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({'passed': report['passed'], 'checks': report['checks']}))


if __name__ == '__main__':
    main()
