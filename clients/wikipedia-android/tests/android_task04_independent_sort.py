"""Observe final product tab-specific sorts through real UI and read-only storage."""
import argparse
import json
from pathlib import Path
import re
import shutil
import time
import xml.etree.ElementTree as ET
from task04_android_native_round import WikiAndroidRound

p=argparse.ArgumentParser()
p.add_argument('--build-report',type=Path,required=True)
p.add_argument('--evidence',type=Path,required=True)
p.add_argument('--fixture',type=Path,required=True)
p.add_argument('--sitematrix-mode',choices=['live','captured-mock'],default='live')
a=p.parse_args()
fixture=json.loads(a.fixture.read_text(encoding='utf8'))
assert fixture['passed'] and fixture['serviceFixtureOnly'] and not fixture['clientStateInjected']
assert any(row['title']=='Ada_Lovelace' and row['independentReadback'] for row in fixture['pages'])

with WikiAndroidRound(a.build_report,a.evidence,'final',matrix_mode=a.sitematrix_mode) as ui:
    shutil.copy2(__file__,ui.out/'scenario-source.py')
    shutil.copy2(a.fixture,ui.out/'fixture-reference.json')
    ui.report['scenario']='rl_collections_tab_uses_own_sort_and_excludes_default'
    ui.report['canonicalAcceptanceClaimed']=False
    def main():
        for number in range(12):
            tree=ui.dump('return-main-'+str(number))
            reminder=ui.find(tree,'No thanks') or ui.find(tree,'Not now')
            if ui.find(tree,'Sync collections') and reminder:ui.tap_node(reminder[0],'decline-sync-reminder')
            elif ui.find(tree,ui.package+':id/nav_tab_reading_lists'):return
            else:ui.command('shell','input','keyevent','KEYCODE_BACK');time.sleep(.25)
        raise AssertionError('Actual main navigation was unavailable')
    def saved():
        main();ui.tap(ui.package+':id/nav_tab_reading_lists','saved-tab')
    def create(title):
        saved();ui.tap('Collections','collections-create-'+title);ui.tap('Create a new collection','new-'+title)
        tree=ui.dump('form-'+title)
        fields=[n for n in tree.iter('node') if n.get('class')=='android.widget.EditText' and n.get('enabled')=='true']
        assert len(fields)>=1;ui.tap_node(fields[0],'input-'+title,title)
        tree=ui.dump('confirm-'+title);labels=[label for label in ['Create','OK','Save'] if ui.find(tree,label)]
        assert len(labels)>=1;ui.tap_node(ui.find(tree,labels[0])[0],'create-'+title)
        ui.tap(title,'created-'+title);main()
    def initialize_empty_default_through_ui():
        main()
        for number in range(2):
            ui.tap(ui.package+':id/nav_tab_search','default-search-tab-'+str(number))
            tree=ui.dump('default-search-entry-'+str(number))
            if ui.find(tree,ui.package+':id/search_src_text'):break
        fields=ui.find(tree,ui.package+':id/search_src_text');assert len(fields)==1
        ui.tap_node(fields[0],'default-search-query','Ada_Lovelace')
        ime=ui.command('shell','dumpsys','input_method')
        if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:ui.command('shell','input','keyevent','KEYCODE_BACK')
        deadline=time.monotonic()+60
        while True:
            tree=ui.dump('default-search-result')
            results=[node for node in ui.find(tree,'Ada Lovelace') if node.get('resource-id')==ui.package+':id/page_list_item_title']
            if results:break
            assert time.monotonic()<deadline;time.sleep(.3)
        assert len(results)==1;ui.tap_node(results[0],'default-long-save',long=True);ui.tap('Save','initialize-default-sheet')
        deadline=time.monotonic()+30
        while True:
            state=ui.room('default-initialized')
            if any(row['status']!=2 and row['apiTitle'].replace(' ','_')=='Ada_Lovelace' for row in state['memberships']):break
            assert time.monotonic()<deadline;time.sleep(.3)
        ui.tap('Saved','unsave-temporary-default-member')
        deadline=time.monotonic()+30
        while True:
            state=ui.room('default-now-empty')
            if not any(row['status']!=2 for row in state['memberships']):break
            assert time.monotonic()<deadline;time.sleep(.3)
        main();ui.report['emptyDefaultCollectionEstablishedThroughRealSaveAndUnsave']=True
    def sort(label,name):
        ui.tap(ui.package+':id/menu_overflow_button',name+'-overflow')
        ui.tap('Sort by',name+'-sort-menu');ui.tap(label,name+'-choose')
    def preferences(name):
        raw=ui.command('exec-out','run-as',ui.package,'cat','shared_prefs/'+ui.package+'_preferences.xml')
        tree=ET.fromstring(raw)
        values={node.get('name'):int(node.get('value')) for node in tree.findall('int')
                if node.get('name') in ['readingListSortMode','readingListPageSortMode']}
        assert values=={'readingListSortMode':0,'readingListPageSortMode':1}
        (ui.out/(name+'-sort-preferences.json')).write_text(json.dumps({'readOnly':True,'onlySortKeysArchived':True,'values':values},indent=2))
        return values
    def centre_y(node):
        bounds=[int(x) for x in re.findall(r'\d+',node.get('bounds',''))];assert len(bounds)==4
        return (bounds[1]+bounds[3])/2
    def collection_rows(name):
        tree=ui.dump(name)
        alpha=[node for node in ui.find(tree,'Alpha') if node.get('text')=='Alpha']
        zoo=[node for node in ui.find(tree,'Zoo') if node.get('text')=='Zoo']
        assert len(alpha)==1 and len(zoo)==1
        first,last=centre_y(alpha[0]),centre_y(zoo[0]);assert first<last
        parents={child:parent for parent in tree.iter() for child in parent}
        container=alpha[0]
        while zoo[0] not in list(container.iter()):
            assert container in parents;container=parents[container]
        assert not any(label.split('\n')[0]=='Saved' for node in container.iter('node')
                       for label in [node.get('text',''),node.get('content-desc','')])
        return {'orderedNamedRows':['Alpha','Zoo'],'defaultSavedRowAbsentFromCollectionsContainer':True}
    initialize_empty_default_through_ui();create('Zoo');create('Alpha')
    before=ui.room('before-sort');assert not any(row['status']!=2 for row in before['memberships'])
    assert len(before['collections'])==3 and {row['title'] for row in before['collections']} in [{'','Zoo','Alpha'},{'Saved','Zoo','Alpha'}]
    saved();ui.tap('All articles','sort-all-articles');sort('Sort by name (reverse)','article-descending')
    ui.tap('Collections','sort-collections');sort('Sort by name','collection-ascending')
    preferences('before-cold');ui.report['initialCollections']=collection_rows('collections-before-cold')
    ui.report['coldProcessProof']=ui.restart_with_process_proof('independent-sort-cold')
    saved();ui.tap('Collections','cold-collections')
    preferences('after-cold');ui.report['coldCollections']=collection_rows('collections-after-cold')
    after=ui.room('after-sort');assert before['collections']==after['collections'] and not any(row['status']!=2 for row in after['memberships'])
    ui.report['collectionAndArticleSortPreferencesIndependentAfterColdStart']=True
    ui.report['liveRoomMembershipsAndCollectionsUnchangedBySorting']=True
    ui.report['passed']=True
