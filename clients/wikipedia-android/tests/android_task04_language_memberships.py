"""Exact en/fr membership setup through complete final product UI and real Room."""
import argparse
import json
from pathlib import Path
import shutil
import time
from task04_android_native_round import WikiAndroidRound

p = argparse.ArgumentParser()
p.add_argument('--build-report', type=Path, required=True)
p.add_argument('--fixture', type=Path, required=True)
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--sitematrix-mode', choices=['live', 'captured-mock'], default='live')
a = p.parse_args()
fixture = json.loads(a.fixture.read_text(encoding='utf8'))
assert fixture['passed'] and fixture['serviceFixtureOnly'] and not fixture['clientStateInjected']
assert fixture['identities'] == ['en:Ada_Lovelace', 'en:Paris', 'fr:Paris']

with WikiAndroidRound(a.build_report, a.evidence, 'final', matrix_mode=a.sitematrix_mode) as ui:
    shutil.copy2(__file__, ui.out / 'scenario-source.py')
    shutil.copy2(a.fixture, ui.out / 'fixture-reference.json')
    ui.report['scenario'] = 'rl_all_articles_deduplicates_memberships'
    ui.report['canonicalAcceptanceClaimed'] = False

    def back_main():
        for index in range(10):
            tree = ui.dump('back-main-' + str(index))
            reminder = ui.find(tree, 'No thanks') or ui.find(tree, 'Not now')
            if ui.find(tree, 'Sync collections') and reminder:
                ui.tap_node(reminder[0], 'decline-sync-reminder')
            elif ui.find(tree, ui.package + ':id/nav_tab_reading_lists'):
                return
            else:
                ui.command('shell', 'input', 'keyevent', 'KEYCODE_BACK')
                time.sleep(.25)
        raise AssertionError('Real main navigation was unavailable')

    def saved():
        back_main()
        ui.tap(ui.package + ':id/nav_tab_reading_lists', 'open-saved')
        ui.tap('All articles', 'all-articles')

    def create_collection(title):
        saved()
        ui.tap('Collections', 'collections-for-' + title)
        ui.tap('Create a new collection', 'new-' + title)
        tree = ui.dump('form-' + title)
        fields = [node for node in tree.iter('node') if node.get('class') == 'android.widget.EditText' and node.get('enabled') == 'true']
        assert fields
        ui.tap_node(fields[0], 'name-' + title, title)
        tree = ui.dump('confirm-' + title)
        labels = [label for label in ['Create', 'OK', 'Save'] if ui.find(tree, label)]
        assert labels
        ui.tap_node(ui.find(tree, labels[0])[0], 'create-' + title)
        ui.tap(title, 'collection-visible-' + title)
        back_main()

    def enter_search(title, french=False):
        back_main()
        for index in range(2):
            ui.tap(ui.package + ':id/nav_tab_search', 'search-tab-' + str(index))
            tree = ui.dump('search-enter-' + str(index))
            if ui.find(tree, ui.package + ':id/search_src_text'): break
        assert ui.find(tree, ui.package + ':id/search_src_text')
        if french:
            ui.tap(ui.package + ':id/search_lang_button', 'open-wiki-languages')
            ui.tap('Add language', 'add-french-language')
            tree = ui.dump('language-search-entry')
            fields = [node for node in tree.iter('node') if node.get('class') == 'android.widget.EditText']
            if not fields:
                for label in ['Search languages', 'Search']:
                    if ui.find(tree, label):
                        ui.tap_node(ui.find(tree, label)[0], 'activate-language-search')
                        break
                tree = ui.dump('language-query-field')
                fields = [node for node in tree.iter('node') if node.get('class') == 'android.widget.EditText']
            assert len(fields) == 1, 'Real language search field unavailable'
            ui.tap_node(fields[0], 'query-french-language', 'French')
            deadline = time.monotonic() + 40
            while True:
                tree = ui.dump('french-language-result')
                matches = ui.find(tree, 'French') or ui.find(tree, 'français')
                matches = [node for node in matches if node.get('class') != 'android.widget.EditText']
                if matches:
                    ui.tap_node(matches[0], 'add-french')
                    break
                assert time.monotonic() < deadline
                time.sleep(.4)
            for index in range(5):
                tree = ui.dump('select-french-' + str(index))
                if ui.find(tree, ui.package + ':id/search_src_text'): break
                matches = ui.find(tree, 'French') or ui.find(tree, 'français')
                assert matches, 'French was not in the real Wikipedia language list'
                ui.tap_node(matches[0], 'choose-french-search-language')
            assert ui.find(tree, ui.package + ':id/search_src_text')
        fields = ui.find(tree, ui.package + ':id/search_src_text')
        ui.tap_node(fields[0], 'search-' + title + ('-fr' if french else '-en'), title)
        ime = ui.command('shell', 'dumpsys', 'input_method')
        if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:
            ui.command('shell', 'input', 'keyevent', 'KEYCODE_BACK')

    def save_search_result(title, collection=None):
        deadline = time.monotonic() + 60
        while True:
            tree = ui.dump('result-' + title)
            nodes = [node for node in ui.find(tree, title) if node.get('resource-id') == ui.package + ':id/page_list_item_title']
            if nodes: break
            assert time.monotonic() < deadline, 'Real search-result article did not appear'
            time.sleep(.4)
        assert len(nodes) == 1
        ui.tap_node(nodes[0], 'long-save-' + title, long=True)
        ui.tap('Save', 'open-sheet-' + title)
        deadline = time.monotonic() + 30
        while True:
            state = ui.room('saved-' + title)
            live = [row for row in state['memberships'] if row['status'] != 2]
            if any(row['apiTitle'].replace(' ', '_') == title.replace(' ', '_') for row in live): break
            assert time.monotonic() < deadline
            time.sleep(.25)
        if collection: ui.tap(collection, 'add-to-' + collection)
        else: ui.command('shell', 'input', 'keyevent', 'KEYCODE_BACK')

    def paris_in_places(tree):
        parents = {child: parent for parent in tree.iter() for child in parent}
        titles = [node for node in ui.find(tree, 'Paris') if node.get('class') != 'android.widget.EditText']
        for title in titles:
            current = title
            for _ in range(5):
                labels = [label.strip().lower() for node in current.iter('node')
                          for value in [node.get('text', ''), node.get('content-desc', '')] for label in value.split('\n')]
                title_count = sum(1 for node in current.iter('node') if node in titles)
                if title_count == 1 and 'places' in labels: return title
                if current not in parents: break
                current = parents[current]
        raise AssertionError('Paris row was not uniquely identified by its real Places membership chip')

    def menu_item(resource, labels, name):
        tree = ui.dump(name + '-menu')
        matches = ui.find(tree, ui.package + ':id/' + resource)
        if matches:
            ui.tap_node(matches[0], name)
            return
        for label in labels:
            if ui.find(tree, label):
                ui.tap_node(ui.find(tree, label)[0], name)
                return
        ui.tap('More options', name + '-overflow')
        tree = ui.dump(name + '-overflow-menu')
        for label in labels:
            if ui.find(tree, label):
                ui.tap_node(ui.find(tree, label)[0], name)
                return
        raise AssertionError('Real selection menu action unavailable: ' + name)

    create_collection('People')
    create_collection('Places')
    enter_search('Ada Lovelace')
    save_search_result('Ada Lovelace', 'People')
    enter_search('Paris')
    save_search_result('Paris')
    enter_search('Paris', french=True)
    save_search_result('Paris', 'Places')
    saved()
    stage = ui.room('three-identity-stage')
    stage_lists = {row['id']: row['title'] for row in stage['collections']}
    assert any(row['lang'] == 'fr' and row['apiTitle'] == 'Paris' and stage_lists[row['listId']] == 'Places' and row['status'] != 2 for row in stage['memberships'])
    assert not any(row['lang'] == 'en' and row['apiTitle'] == 'Paris' and stage_lists[row['listId']] == 'Places' and row['status'] != 2 for row in stage['memberships'])
    tree = ui.dump('all-three-before-default-scope-removal')
    ui.tap_node(paris_in_places(tree), 'select-french-paris', long=True)
    tree = ui.dump('french-article-actions')
    if ui.find(tree, 'Select'): ui.tap_node(ui.find(tree, 'Select')[0], 'enter-french-selection')
    menu_item('menu_add_to_another_list', ['Add to another list', 'Add to another collection', 'Add to list'], 'add-selection-to-list')
    # The genuine legacy picker still offers Saved. Its real View action opens
    # that existing collection even when the selected page is already in it.
    ui.tap('Saved', 'open-default-list-through-add-picker')
    ui.tap('View collection', 'view-real-default-list', timeout=10)
    # The legacy list's actual search reveals its membership chips. The final
    # All-articles renderer does not display a language badge, so never guess
    # one of the two identically titled Paris rows by screen position.
    ui.tap(ui.package + ':id/menu_search_lists', 'search-real-default-list')
    tree = ui.dump('default-list-search-field')
    fields = [node for node in tree.iter('node') if node.get('class') == 'android.widget.EditText']
    assert len(fields) == 1
    ui.tap_node(fields[0], 'default-list-query-paris', 'Paris')
    tree = ui.dump('default-list-before-removal')
    ui.tap_node(paris_in_places(tree), 'select-default-french-membership', long=True)
    tree = ui.dump('default-selection')
    if ui.find(tree, 'Select'): ui.tap_node(ui.find(tree, 'Select')[0], 'default-enter-selection')
    menu_item('menu_delete_selected', ['Delete', 'Remove', 'Unsave'], 'remove-default-membership')
    tree = ui.dump('default-remove-confirmation')
    positive = ui.find(tree, 'android:id/button1')
    if not positive:
        positive = next((ui.find(tree, label) for label in ['Delete', 'Remove', 'Unsave'] if ui.find(tree, label)), [])
    assert len(positive) == 1
    ui.tap_node(positive[0], 'confirm-scoped-default-removal')
    expected = {'en:Ada_Lovelace': {'Saved', 'People'}, 'en:Paris': {'Saved'}, 'fr:Paris': {'Places'}}
    deadline = time.monotonic() + 30
    while True:
        state = ui.room('canonical-memberships')
        collections = {row['id']: row['title'] for row in state['collections']}
        actual = {}
        for row in state['memberships']:
            if row['status'] == 2: continue
            key = row['lang'] + ':' + row['apiTitle'].replace(' ', '_')
            actual.setdefault(key, set()).add(collections[row['listId']])
        if actual == expected: break
        assert time.monotonic() < deadline, 'Genuine UI setup did not establish exact canonical memberships'
        time.sleep(.4)
    saved()
    tree = ui.dump('canonical-all-articles-observation')
    assert len(ui.find(tree, 'Ada Lovelace')) == 1 and len(ui.find(tree, 'Paris')) == 2
    ui.report.update(exactCanonicalMemberships={key: sorted(values) for key, values in actual.items()},
        enAndFrParisRemainSeparate=True, allArticlesVisibleRowCount=3,
        realDefaultScopeRemovalPreservesPlaces=True, passed=True)

print(json.dumps({'passed': ui.report['passed'], 'scenario': ui.report['scenario'],
                  'absenceVerified': ui.report.get('absenceVerified')}))
raise SystemExit(0 if ui.report['passed'] else 1)
