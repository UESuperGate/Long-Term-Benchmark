"""Drive the pinned Jetpack UI against the authenticated loopback account."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

from android_cloud_fixture import EMAIL, PASSWORD, PORT, android_cloud_fixture
from domain_directory_fixture import CHECKOUT_PAGES
from android_source_role import original_android_role,inspect_original_apk

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-report', required=True, type=Path)
    parser.add_argument('--evidence', required=True, type=Path)
    parser.add_argument('--serial', required=True)
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument('--contract-purchase', action='store_true', help='Execute canonical product-42 purchase and retry inputs')
    scope.add_argument('--contract-directory', action='store_true', help='Run exact canonical directory inputs for cases 001/002/003/004/011')
    scope.add_argument('--empty-entry', action='store_true', help='Verify the version-specific empty directory action')
    scope.add_argument('--search-entry', action='store_true', help='Enter 23.7 search from the empty directory and test the purchase path')
    scope.add_argument('--checkout', action='store_true', help='Verify WebView checkout using the dedicated test build')
    parser.add_argument('--contract-checkout-only', action='store_true', help='Run canonical cancel/success after independent purchase-mode and retry evidence')
    parser.add_argument('--explicit-checkout-cancel', action='store_true', help='Exercise original typed cancellation using the controlled close-button input')
    args = parser.parse_args()
    if args.contract_checkout_only and not args.contract_purchase:
        parser.error('--contract-checkout-only requires --contract-purchase')
    build = json.loads(args.build_report.read_text(encoding='utf8'))
    role=original_android_role(build)
    assert build['controlledCloud']['loopbackPort'] == PORT
    assert build['applicationId']==role['package']
    assert build['sourceTag'] in ('23.6', '23.7')
    legacy = build['sourceTag'] == '23.6'
    checkout_run = args.checkout or args.contract_purchase
    if args.contract_purchase: args.explicit_checkout_cancel = True
    if legacy and args.search_entry:
        parser.error('--search-entry requires 23.7')
    if checkout_run and (legacy or build.get('controlledCheckout', {}).get('loopbackPort') != PORT or
                          not build['controlledCheckout'].get('restored')):
        parser.error('--checkout requires the restored 23.7 loopback checkout build receipt')
    if args.explicit_checkout_cancel and (not checkout_run or not build.get('controlledCheckout', {}).get('explicitCloseButtonInput')):
        parser.error('Explicit cancellation requires its input-adapted controlled build')
    if checkout_run and bool(build.get('controlledCheckout', {}).get('explicitCloseButtonInput')) != args.explicit_checkout_cancel:
        parser.error('Checkout cancellation input and test mode must match')
    directory_title = 'My Domains' if legacy else 'All Domains'
    assert len(build['artifacts']) == 1
    artifact = build['artifacts'][0]
    apk = Path(artifact['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == artifact['sha256']
    package = build['applicationId']
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    (out / 'build-receipt.json').write_bytes(args.build_report.read_bytes())
    sources=(Path(__file__), Path(__file__).with_name('android_cloud_fixture.py'),
             Path(__file__).with_name('domain_directory_fixture.py'),Path(__file__).with_name('android_source_role.py'))
    startup_sources={source.name:source.read_bytes() for source in sources}
    for source in sources:
        (out / source.name).write_bytes(source.read_bytes())
    frozen_apk=out/'subject.apk'
    shutil.copyfile(apk,frozen_apk)
    assert hashlib.sha256(apk.read_bytes()).hexdigest()==artifact['sha256']
    assert hashlib.sha256(frozen_apk.read_bytes()).hexdigest()==artifact['sha256']
    report = {'uninstalled': False, 'absenceVerified': False,'passed': False, 'agentResult': False, 'variant': build['variant'], 'sourceCommit': build['sourceCommit'],
              'artifact': artifact, 'platform': 'android', 'steps': [], 'fixture': {}, 'installedConfirmed': False, 'initialPackageAbsenceVerified': False, 'preexistingPackagePreserved': False}
    report['sourceTag']=role['sourceTag']
    report['testSourceHashes']={name:hashlib.sha256(data).hexdigest() for name,data in startup_sources.items()}
    report['actualApkMetadata']=inspect_original_apk(role,frozen_apk,android_sdk(),out)
    adb = str(android_sdk() / 'platform-tools' / 'adb.exe')
    remote = '/data/local/tmp/ltb-jetpack-domain-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.xml'
    launched_at = 0

    def adb_command(*values, data=None, timeout=60):
        command = values if values[0] != 'shell' else ('shell', shlex.join(values[1:]))
        result = subprocess.run([adb, '-s', args.serial, *command], input=data, capture_output=True,
                                text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError((result.stdout + result.stderr).replace(PASSWORD, '[fixture password]'))
        return result.stdout

    def read_screen(name):
        try:
            adb_command('shell', 'uiautomator', 'dump', remote)
            raw = adb_command('shell', 'cat', remote)
        finally:
            adb_command('shell','rm','-f',remote)
        (out / (name + '.xml')).write_text(raw.replace(PASSWORD, '[fixture password]'), encoding='utf8')
        return ET.fromstring(raw)

    def node_labels(node):
        rid = node.get('resource-id', '').rsplit(':id/', 1)[-1]
        return (node.get('text'), node.get('content-desc'), rid)

    def require_responsive_ui(tree):
        for node in tree.iter('node'):
            label = node.get('text', '')
            if node.get('package') == 'android' and ("isn't responding" in label or 'keeps stopping' in label):
                raise AssertionError(f'Android reported a process failure: {label}')

    def require_no_app_crash():
        try:
            messages = adb_command('logcat', '-d', '-b', 'crash', '-v', 'epoch', '-t', '160', timeout=8).splitlines()
        except (RuntimeError, subprocess.TimeoutExpired):
            return
        for index, line in enumerate(messages):
            timestamp = re.match(r'^\s*(\d+)\.', line)
            if not timestamp or int(timestamp[1]) < launched_at or f'Process: {package}, PID:' not in line:
                continue
            evidence = '\n'.join(messages[index:index + 2])
            (out / 'app-crash.txt').write_text(evidence + '\n', encoding='utf8')
            raise AssertionError('Jetpack exited after a native crash; see app-crash.txt')

    def wait(*labels, name, editable=False, password=False, timeout=55, error_id='', match=None):
        deadline = time.monotonic() + timeout
        last_error = ''
        while time.monotonic() < deadline:
            try:
                tree = read_screen(name)
            except (RuntimeError, ET.ParseError, subprocess.TimeoutExpired) as error:
                last_error = str(error)
                time.sleep(1)
                continue
            require_responsive_ui(tree)
            if error_id:
                if launched_at and not any(node.get('package') == package for node in tree.iter('node')):
                    require_no_app_crash()
                for node in tree.iter('node'):
                    if node.get('package') == package and error_id in node_labels(node) and node.get('text'):
                        raise AssertionError(f'{name}: {node.get("text")}')
            for label in labels:
                for node in tree.iter('node'):
                    if node.get('enabled') != 'true' or node.get('package') != package:
                        continue
                    if editable and node.get('class') != 'android.widget.EditText':
                        continue
                    if editable and (node.get('password') == 'true') != password:
                        continue
                    if (match(node) if match else label in node_labels(node) or (editable and label == '*')):
                        return node
            time.sleep(.8)
        raise AssertionError(f'{name}: controls {labels!r} were not present. {last_error}')

    def tap(*labels, name, value=None, password=False, match=None):
        node = wait(*labels, name=name + '-before', editable=value is not None, password=password, match=match)
        bounds = node.get('bounds', '')
        left, top, right, bottom = map(int, re.findall(r'\d+', bounds))
        assert right > left and bottom > top
        adb_command('shell', 'input', 'tap', str((left + right) // 2), str((top + bottom) // 2))
        if value is not None:
            adb_command('shell', 'input', 'keycombination', '113', '29')
            adb_command('shell', 'input', 'keyevent', '67')
            adb_command('shell', 'input', 'text', value.replace(' ', '%s'))
            ime = adb_command('shell', 'dumpsys', 'input_method')
            if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:
                adb_command('shell', 'input', 'keyevent', '4')
        report['steps'].append({'name': name, 'selector': labels, 'bounds': bounds, 'realUi': True})

    def start():
        nonlocal launched_at
        launched_at = int(adb_command('shell', 'date', '+%s').strip())
        launch = adb_command('shell', 'cmd', 'package', 'resolve-activity', '--brief', '-c',
                             'android.intent.category.LAUNCHER', package).strip().splitlines()[-1]
        assert launch.startswith(package + '/'), launch
        report['launchActivity']=launch
        report['launchOutput']=adb_command('shell', 'am', 'start', '-W', '-n', launch)

    def seed_debug_feature():
        # This is the upstream ManualFeatureConfig flag only. Authentication uses the normal UI.
        prefs = ('<?xml version="1.0" encoding="utf-8"?><map>'
                 '<boolean name="MANUAL_FEATURE_CONFIGdomain_management" value="true" /></map>')
        destination = f'shared_prefs/{package}_preferences.xml'
        adb_command('shell', 'run-as', package, 'sh', '-c', f'mkdir -p shared_prefs && cat > {destination}',
                    data=prefs)
        assert adb_command('shell', 'run-as', package, 'cat', destination).strip() == prefs
        report['nativeManualFeatureEnabled'] = True

    def open_domains():
        tap('nav_me', 'My profile', 'Me', 'my_avatar', name='open-native-me')
        tap('domain_management_container', 'Domains', directory_title, name='open-native-domain-directory')
        wait(directory_title, name='native-domain-directory')

    def pull_to_refresh(name):
        tree = read_screen(name + '-before')
        require_responsive_ui(tree)
        root = next(node for node in tree.iter('node') if node.get('package') == package)
        left, top, right, bottom = map(int, re.findall(r'\d+', root.get('bounds', '')))
        x = str((left + right) // 2)
        height = bottom - top
        assert right > left and height > 0
        adb_command('shell', 'input', 'swipe', x, str(top + height * 2 // 5), x, str(top + height * 4 // 5), '450')
        report['steps'].append({'name': name, 'realUi': True})

    def verify_contract_directory(domains):
        contract_path=ROOT/'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json'
        contract=json.loads(contract_path.read_text())
        report['contractSha256']=hashlib.sha256(contract_path.read_bytes()).hexdigest()
        report['formalFourWayPassed']=False
        report['contractCases']=[]
        def check(c):
            report['contractCases'].append({'caseId':c['caseId'],'passed':True,'platform':'android',
                'role':'23.7-final','formalFourWayPassed':False})
        def rows(values):
            return [{'domain':v['domain'],'site_slug':v['siteSlug'],'blog_name':v['blogName'],
                     'type':'registration','domain_status':{'status':v.get('status','')}} for v in values]
        def back(): adb_command('shell','input','keyevent','4')
        if legacy:
            report['contractCases']=[]
            def gap(c, observed):
                report['contractCases'].append({'caseId':c['caseId'],'expectedPolarity':'semantic_fail',
                    'observedPolarity':'semantic_fail','semanticGapObserved':True,'observation':observed,
                    'platform':'android','role':'23.6-base','formalFourWayPassed':False})
            domains.update(status=503,domains=[])
            open_domains();wait("Couldn't Update",name='base-contract-003-error')
            assert not any(n.get('text')=='Retry' and n.get('enabled')=='true' for n in read_screen('base-contract-003-no-retry').iter('node'))
            before=len(domains['queries']);domains.update(status=200,domains=rows(contract['cases'][2]['given']['accountDomainResponses'][1]['domains']))
            wait("Couldn't Update",name='base-contract-003-cannot-dispatch-retry');assert len(domains['queries'])==before
            gap(contract['cases'][2],'No production Retry action exists in 23.6; recovered.example cannot be requested without leaving the screen');back()
            domains.update(status=503,domains=[]);open_domains();wait("Couldn't Update",name='base-contract-011-error')
            assert not any(n.get('text')=='Retry' and n.get('enabled')=='true' for n in read_screen('base-contract-011-retry-absent').iter('node'))
            gap(contract['cases'][10],'Error screen lacks the expected retry action in 23.6');back()
            c=contract['cases'][0];domains.update(status=200,domains=rows(c['given']['accountDomainsResponse']['domains']))
            open_domains();wait('alpha.example',name='base-contract-001-alpha');wait('beta.example',name='base-contract-001-beta')
            tap('Purchase a domain',name='base-contract-001-add');wait(directory_title,name='base-contract-001-inactive-add')
            assert not domains['suggestionQueries'] and not domains['cartRequests']
            gap(c,'Loaded Add callback leaves My Domains open instead of entering search');back()
            c=contract['cases'][3];domains['domains']=rows(c['given']['loadedDomains'])
            open_domains();wait('beta.example',name='base-contract-004-loaded')
            tap('Search your domains','*',name='base-contract-004-STUDIO',value='STUDIO')
            assert not any('alpha.example' in node_labels(n) for n in read_screen('base-contract-004-blog-name-unmatched').iter('node'))
            gap(c,'STUDIO does not match blogName Studio North in 23.6')
            tap('*',name='base-contract-004-clear',value='');wait('beta.example',name='base-contract-004-restored');back()
            c=contract['cases'][1];domains['domains']=[]
            open_domains();wait("You don't have any domains",name='base-contract-002-empty')
            tap('Find a domain',name='base-contract-002-find');wait("You don't have any domains",name='base-contract-002-inactive-find')
            assert not domains['suggestionQueries'] and not domains['cartRequests']
            gap(c,'Empty Find callback leaves My Domains open instead of entering search')
            return
        open_domains();wait("Couldn't retrieve your domains",name='contract-011-error')
        assert not any('Purchase a domain' in node_labels(n) and n.get('clickable')=='true' and n.get('enabled')=='true'
                       for n in read_screen('contract-011-add-blocked').iter('node'))
        assert not domains['suggestionQueries'] and not domains['cartRequests']
        check(contract['cases'][10]);back()
        c=contract['cases'][2];open_domains();wait("Couldn't retrieve your domains",name='contract-003-error')
        domains.update(status=200,domains=rows(c['given']['accountDomainResponses'][1]['domains']))
        pull_to_refresh('contract-003-retry');wait('recovered.example',name='contract-003-recovered');check(c);back()
        c=contract['cases'][0];domains['domains']=rows(c['given']['accountDomainsResponse']['domains'])
        open_domains();wait('alpha.example',name='contract-001-alpha');wait('beta.example',name='contract-001-beta')
        tap('Purchase a domain',name='contract-001-add');wait('Search for a domain',name='contract-001-search');check(c);back();back()
        c=contract['cases'][3];domains['domains']=rows(c['given']['loadedDomains'])
        open_domains();wait('beta.example',name='contract-004-loaded');before=len(domains['queries'])
        tap('Search your domains','*',name='contract-004-STUDIO',value='STUDIO');wait('alpha.example',name='contract-004-alpha')
        assert not any('beta.example' in node_labels(n) for n in read_screen('contract-004-beta-hidden').iter('node'))
        tap('*',name='contract-004-clear',value='');wait('beta.example',name='contract-004-beta-restored')
        assert len(domains['queries'])==before
        check(c);back()
        domains['domains']=[];open_domains();wait("You don't have any domains",name='contract-002-empty')
        tap('Find a domain',name='contract-002-find');wait('Search for a domain',name='contract-002-search')
        assert not domains['cartRequests'];check(contract['cases'][1])

    def verify_empty_entry(domains):
        domains.update(status=200, domains=[])
        open_domains()
        wait("You don't have any domains", name='native-directory-empty')
        assert len(domains['queries']) == 1 and not domains['suggestionQueries']
        tap('Find a domain', name='tap-native-empty-domain-action')
        if legacy:
            wait("You don't have any domains", name='legacy-empty-action-stays-on-directory')
        else:
            wait('Search for a domain', name='open-native-domain-search-from-empty')
        assert len(domains['queries']) == 1 and not domains['cartRequests']
        report['nativeEmptyDomainAction'] = 'staysOnDirectory' if legacy else 'opensDomainSearch'

    def verify_search_and_cart_failure(domains):
        wait('Search for a domain', name='native-domain-search')
        domains['failNextSuggestion'] = True
        tap('Type to get more suggestions', '*', name='native-domain-suggestion-query', value='custom')
        wait("Couldn't retrieve domains", name='native-suggestions-after-503')
        assert domains['suggestionQueries'] == ['custom'] and domains['suggestionFailures'] == ['custom']
        pull_to_refresh('pull-to-refresh-native-suggestions')
        select_suggestion('custom')
        assert domains['suggestionQueries'] == ['custom', 'custom'] and domains['catalogReads'] >= 1
        report['nativeSuggestionsRecoveredAfterServiceError'] = True
        verify_cart_failure(domains)

    def verify_cart_failure(domains):
        wait('Purchase Domain', name='native-purchase-options')
        report['nativePaidDomainSuggestion'] = True
        domains['failNextCart'] = True
        tap('Get Domain', name='submit-controlled-cart-failure')
        wait('Something went wrong while adding the domain to the cart. Make sure you are online and retry.',
             name='native-cart-failure')
        assert len(domains['cartRequests']) == 1 and domains['cartRequests'][0]['site'] == 0
        assert not domains['carts'] and not domains['failNextCart']
        report['nativeDomainSearchAndCartFailure'] = True

    def select_suggestion(query):
        def is_paid_suggestion(node):
            if node.get('clickable') != 'true':
                return False
            labels = [child.get('text') for child in node.iter('node') if child.get('text')]
            # Compose splits the prefix and suffix into separately styled text nodes.
            if args.contract_purchase:
                return labels[:2] == [query + '.', 'example'] and any('$12' in label for label in labels)
            return labels == [query + '.', 'example', '$5.00 for the first year', '$20.00 / year']

        tap(query + '.example', name='select-native-domain-proposal-' + query, match=is_paid_suggestion)

    def verify_contract_purchase(domains):
        report['contractSha256']=hashlib.sha256((ROOT/'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json').read_bytes()).hexdigest()
        domains.update(status=200,domains=[],productId=42,proposalCost='$12',salePrice='')
        report['contractCases']=[];report['formalFourWayPassed']=False
        def record(case_id):
            report['contractCases'].append({'caseId':case_id,'passed':True,'platform':'android','role':'23.7-final',
                'formalFourWayPassed':False,'inputAdapter':'Original close-button result parser; domain-only site=null yields empty email, so exact canonical owner@example.test is a separate DTO event proof'})
        def search(query):
            tap('Find a domain','Purchase a domain',name=query+'-open-search')
            wait('Search for a domain',name=query+'-search')
            tap('Type to get more suggestions','*',name=query+'-query',value=query)
            def ready(node):
                labels=[child.get('text') for child in node.iter('node') if child.get('text')]
                return node.get('text')=="Couldn't retrieve domains" or (node.get('clickable')=='true' and labels[:2]==[query+'.','example'] and any('$12' in label for label in labels))
            ready_node=wait('*',name=query+'-suggestion-or-setup-error',match=ready)
            if ready_node.get('text')=="Couldn't retrieve domains":
                report.setdefault('setupSearchRecoveries',[]).append({'query':query,'action':'User pull-to-refresh before target purchase case','observedQueries':list(domains['suggestionQueries'])})
                pull_to_refresh(query+'-recover-search-setup')
            select_suggestion(query)
            wait('Purchase Domain',name=query+'-purchase')
        def close(name):
            tap('*',name=name+'-explicit-close',match=lambda n:n.get('class')=='android.widget.ImageButton' and n.get('clickable')=='true')
            wait(directory_title,name=name+'-directory')
        open_domains();wait("You don't have any domains",name='contract-purchase-empty')
        if not args.contract_checkout_only:
            search('chosen');wait('Get Domain',name='contract-006-new');wait('Choose Site',name='contract-006-existing')
            assert not domains['cartRequests'];record('dm_state_006_purchase_mode_entry')
            adb_command('shell','input','keyevent','4');adb_command('shell','input','keyevent','4')
            search('retry');domains['failNextCart']=True;tap('Get Domain',name='contract-007-first')
            wait('Something went wrong while adding the domain to the cart. Make sure you are online and retry.',name='contract-007-error')
            assert len(domains['cartRequests'])==1 and not domains['checkoutReads']
            tap('OK',name='contract-007-acknowledge');tap('Get Domain',name='contract-007-retry')
            wait('Domain test checkout',name='contract-007-checkout')
            assert domains['cartRequests'][0]==domains['cartRequests'][1]
            assert domains['cartRequests'][0]['body']['products']==[{'product_id':42,'meta':'retry.example','extra':{'privacy':True}}]
            record('dm_state_007_cart_failure_retry');close('contract-007-cleanup')
        search('cancel');tap('Get Domain',name='contract-008-cart');wait('Domain test checkout',name='contract-008-checkout')
        cancel_cart_count=len(domains['cartRequests'])
        close('contract-008')
        assert not any('Something went wrong' in n.get('text','') for n in read_screen('contract-008-no-error').iter('node'))
        assert len(domains['cartRequests'])==cancel_cart_count and report['fixture']['identity']['webCheckoutCompletions']==0
        record('dm_state_008_checkout_cancel')
        search('registered');tap('Get Domain',name='contract-009-cart');wait('Domain test checkout',name='contract-009-checkout')
        tap('Finish test checkout',name='contract-009-complete');wait(directory_title,name='contract-009-directory')
        assert any(c['domain']=='registered.example' and c['outcome']=='completed' for c in domains['carts'].values())
        assert report['fixture']['identity']['webCheckoutCompletions']==1
        assert not any('Something went wrong' in n.get('text','') for n in read_screen('contract-009-no-error').iter('node'))
        record('dm_state_009_checkout_success')

    def verify_checkout(domains):
        verify_empty_entry(domains)
        tap('Type to get more suggestions', '*', name='native-domain-suggestion-query', value='custom')
        select_suggestion('custom')
        assert domains['suggestionQueries'] == ['custom'] and domains['catalogReads'] >= 1
        verify_cart_failure(domains)
        tap('OK', name='acknowledge-native-cart-failure')
        tap('Get Domain', name='retry-native-domain-only-cart')
        url, title = CHECKOUT_PAGES[0]
        wait(title, name='native-domain-only-web-checkout')
        assert domains['cartRequests'][0] == domains['cartRequests'][1]
        assert domains['checkoutReads'] == [{'domain': 'custom.example', 'site': 0, 'url': url}]
        if args.explicit_checkout_cancel:
            tap('*', name='native-checkout-explicit-close', match=lambda node:
                node.get('class') == 'android.widget.ImageButton' and node.get('clickable') == 'true')
            wait(directory_title, name='native-return-after-explicit-cancel')
            assert not any('Something went wrong' in node.get('text','')
                           for node in read_screen('explicit-cancel-no-purchase-error').iter('node'))
            report['nativeTypedCheckoutCancellation']=True
            report['cancellationInput']='Original close button with SHOW_CLOSE_BUTTON=true; ordinary purchase Back is a separate regression'
        else:
            adb_command('shell', 'input', 'keyevent', '4')
            wait('Something went wrong while adding the domain to the cart. Make sure you are online and retry.',
                 name='native-purchase-error-after-checkout-cancel')
            tap('OK', name='acknowledge-native-checkout-cancel')
            wait('Get Domain', name='native-purchase-options-restored-after-cancel')
            adb_command('shell', 'input', 'keyevent', '4')
            wait('Search for a domain', name='native-search-restored-after-cancel')
            adb_command('shell', 'input', 'keyevent', '4')
            wait(directory_title, name='native-return-after-checkout-cancel')
        assert report['fixture']['identity']['webCheckoutCompletions'] == 0
        assert [cart['outcome'] for cart in domains['carts'].values()] == ['']
        report['nativeDomainOnlyCheckoutCancel'] = True

        for site, query, label in ((701, 'complete', 'Paid site'), (702, 'package', 'Free site')):
            url, title = CHECKOUT_PAGES[site]
            tap('Find a domain', 'Purchase a domain', name='open-domain-search-' + query)
            wait('Search for a domain', name='native-domain-search-' + query)
            tap('Type to get more suggestions', '*', name='native-domain-suggestion-query-' + query, value=query)
            select_suggestion(query)
            wait('Purchase Domain', name='native-purchase-options-' + query)
            tap('Choose Site', name='native-choose-existing-site-' + query)
            if site == 701:
                tap('Read-only site', name='select-native-read-only-site')
                wait('Something went wrong while adding the domain to the cart. Make sure you are online and retry.',
                     name='native-read-only-site-cart-denied')
                denied = domains['deniedCartSites']
                assert denied and set(denied) == {703} and len(domains['checkoutReads']) == 1, denied
                assert len(domains['carts']) == 1, 'Read-only site denial created a cart'
                tap('OK', name='acknowledge-native-read-only-site-denial')
                tap('Choose Site', name='reopen-native-site-picker-after-denial')
                report['nativeReadOnlySiteCartDenied'] = True
            tap(label, name='native-select-existing-site-' + query)
            wait(title, name='native-existing-site-checkout-' + query)
            assert domains['checkoutReads'][-1] == {'domain': query + '.example', 'site': site, 'url': url}
            tap('Finish test checkout', name='native-finish-checkout-' + query)
            wait(directory_title, name='native-return-after-checkout-' + query)
            assert any(cart['site'] == site and cart['domain'] == query + '.example' and cart['outcome'] == 'completed'
                       for cart in domains['carts'].values())
            report['nativePaidSiteCheckout' if site == 701 else 'nativeFreeSitePlansCheckout'] = True

        assert [request['site'] for request in domains['cartRequests']] == [0, 0, 701, 702]
        assert report['fixture']['identity']['webCheckoutStarts'] == 3
        assert report['fixture']['identity']['webCheckoutCompletions'] == 2

    install_attempted = False
    mapped = False
    lock = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    report.update(phase='waiting-for-device-lease',deviceOperationsStarted=False)
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
    handle=None
    try:
        handle=lock.open('a+')
        flock(handle, LOCK_EX)
    except BaseException as error:
        if handle is not None:handle.close()
        report['preflightError']='Device lease: '+str(error)
        (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
        raise
    with handle:
        report.update(phase='device-regression',deviceOperationsStarted=True)
        (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
        try:
            for service in ('activity', 'package', 'accessibility'):
                state = adb_command('shell', 'service', 'check', service)
                assert state.strip() == f'Service {service}: found', state.strip()
            initial = read_screen('device-before-install')
            require_responsive_ui(initial)
            assert all(source.read_bytes()==startup_sources[source.name] for source in sources),'Startup test inputs changed before device entry'
            assert hashlib.sha256(frozen_apk.read_bytes()).hexdigest()==artifact['sha256'],'Copied APK changed before device entry'
            if 'package:' + package in adb_command('shell', 'pm', 'list', 'packages').splitlines():
                report['preexistingPackagePreserved']=True
                raise AssertionError('The test package already exists; preserve it and refuse installation')
            report['initialPackageAbsenceVerified']=True
            with android_cloud_fixture(report['fixture'], source_tag=build['sourceTag']) as (port, domains):
                assert port == PORT
                adb_command('reverse', '--no-rebind', f'tcp:{PORT}', f'tcp:{PORT}')
                mapped = True
                install_attempted = True
                report['install']=adb_command('install', str(frozen_apk), timeout=180)
                assert 'Success' in report['install']
                report['installedConfirmed']=True
                seed_debug_feature()
                start()
                tap('Continue with WordPress.com', 'Log in or sign up with WordPress.com',
                    'Log in with WordPress.com', name='choose-native-wordpress-account')
                tap('input', '*', name='enter-test-account', value=EMAIL)
                tap('login_continue_button', 'Continue', name='discover-test-account')
                tap('input', '*', name='enter-test-password', value=PASSWORD, password=True)
                tap('bottom_button', 'Continue', 'Log in', name='sign-in-to-controlled-cloud')
                destination = wait('Paid site', 'nav_sites', 'Get started', name='native-login-destination', timeout=100,
                                   error_id='textinput_error')
                if 'Paid site' in node_labels(destination):
                    adb_command('shell', 'input', 'keyevent', '4')
                elif 'Get started' in node_labels(destination):
                    tap('Get started', name='dismiss-native-welcome')
                wait('nav_sites', 'nav_me', 'My profile', name='native-account-home')
                assert report['fixture']['identity']['validCredentials'] >= 1
                assert report['fixture']['identity']['accountReads'] >= 1
                report['nativeAccountLogin'] = True
                if args.contract_purchase:
                    verify_contract_purchase(domains)
                elif args.contract_directory:
                    verify_contract_directory(domains)
                elif args.checkout:
                    verify_checkout(domains)
                elif args.empty_entry or args.search_entry:
                    verify_empty_entry(domains)
                    if args.search_entry:
                        verify_search_and_cart_failure(domains)
                else:
                    open_domains()
                    error_title = "Couldn't Update" if legacy else "Couldn't retrieve your domains"
                    wait(error_title, name='native-directory-after-503')
                    failed_reads = len(domains['queries'])
                    assert failed_reads > 0 and domains['status'] == 503, 'The fixture did not serve the native directory error'
                    domains.update(status=200, domains=[
                        {'domain': 'alpha.example', 'blog_name': 'Alpha Studio', 'site_slug': 'alpha-site',
                         'type': 'registration', 'domain_status': {'status': 'Expiring'}},
                        {'domain': 'beta.example', 'blog_name': 'Beta Journal', 'site_slug': 'beta-site',
                         'type': 'registration', 'domain_status': {'status': 'Active'}},
                    ])
                    if legacy:
                        adb_command('shell', 'input', 'keyevent', '4')
                        open_domains()
                    else:
                        pull_to_refresh('pull-to-refresh-native-directory')
                    wait('alpha.example', name='native-alpha-domain')
                    wait('beta.example', name='native-beta-domain')
                    count = len(domains['queries'])
                    assert count > failed_reads, 'No fresh all-domains request was observed after retry'
                    report['nativeDirectoryRecoveredAfterServiceError'] = True
                    query = 'alpha-site' if legacy else 'Expiring'
                    tap('Search your domains', '*', name='filter-native-account-domains', value=query)
                    wait('alpha.example', name='native-filtered-alpha-domain')
                    assert not any('beta.example' in node_labels(node)
                                   for node in read_screen('native-filtered-beta-hidden').iter('node'))
                    assert len(domains['queries']) == count
                    report['nativeDomainDirectory'] = True
                    tap('Purchase a domain', name='tap-native-add-domain')
                    if legacy:
                        wait(directory_title, name='legacy-add-stays-on-directory')
                        assert not domains['suggestionQueries']
                    else:
                        verify_search_and_cart_failure(domains)
                report['passed'] = True
        except Exception as error:
            report['error'] = str(error).replace(PASSWORD, '[fixture password]')
            for name, command in [('app-exit-info',('shell','dumpsys','activity','exit-info',package)),
                                  ('lifecycle-events',('logcat','-d','-b','events','-v','epoch','-t','400'))]:
                try:
                    diagnostic=adb_command(*command,timeout=15).replace(PASSWORD,'[fixture password]')
                    (out/(name+'.txt')).write_text(diagnostic,encoding='utf8')
                except (RuntimeError,subprocess.TimeoutExpired):
                    pass
            raise
        finally:
            cleanup_errors = []
            if mapped:
                try:
                    adb_command('reverse', '--remove', f'tcp:{PORT}', timeout=25)
                    report['reverseRemoved'] = True
                    report['reverseAbsenceVerified']=not any(f'tcp:{PORT}' in line.split()[1:] for line in adb_command('reverse','--list').splitlines())
                    assert report['reverseAbsenceVerified'],'Owned reverse mapping remains'
                except (RuntimeError, subprocess.TimeoutExpired) as error:
                    cleanup_errors.append(f'remove test port: {error}')
            if install_attempted:
                try:
                    packages = adb_command('shell', 'pm', 'list', 'packages', timeout=25).splitlines()
                    owned_package_detected='package:'+package in packages
                    report['ownedPackageDetectedBeforeCleanup']=owned_package_detected
                    if owned_package_detected:
                        report['uninstall'] = adb_command('uninstall', package, timeout=45).strip()
                        assert report['uninstall'] == 'Success', report['uninstall']
                    else:
                        report['uninstall'] = 'Already absent'
                    packages_after=adb_command('shell','pm','list','packages',timeout=25).splitlines()
                    report['absenceVerified']='package:'+package not in packages_after
                    report['uninstalled']=(report['installedConfirmed'] or owned_package_detected) and report['absenceVerified']
                    assert report['absenceVerified'], 'Installed test package remains after cleanup'
                except (RuntimeError, subprocess.TimeoutExpired, AssertionError) as error:
                    report['uninstalled']=False
                    report['absenceVerified']=False
                    cleanup_errors.append(f'uninstall test app: {error}')
            if not install_attempted:
                try:
                    remaining=adb_command('shell','pm','list','packages',timeout=25).splitlines()
                    report['absenceVerified']='package:'+package not in remaining
                    if not report['absenceVerified']:report['preexistingPackagePreserved']=True
                except (RuntimeError,subprocess.TimeoutExpired) as error:
                    report['absenceVerified']=False
                    cleanup_errors.append('verify unused test package: '+str(error))
            if report.get('initialPackageAbsenceVerified'):
                try:
                    processes=adb_command('shell','ps','-A',timeout=25)
                    report['processAbsenceVerified']=not any(line.split() and (line.split()[-1]==package or line.split()[-1].startswith(package+':')) for line in processes.splitlines())
                    assert report['processAbsenceVerified'],'Owned package process remains'
                    tree=read_screen('cleanup-ui')
                    labels=' '.join(str(value) for node in tree.iter('node') for value in node.attrib.values())
                    owned_labels=(package,'WordPress' if role['flavor']=='wordpressVanilla' else 'Jetpack')
                    report['ownedANRDialogAbsent']=not ('responding' in labels and any(label in labels for label in owned_labels))
                    assert report['ownedANRDialogAbsent'],'Owned ANR dialog remains'
                    adb_command('shell','rm','-f',remote,timeout=15)
                    report['temporaryUiDumpRemoved']=adb_command('shell','sh','-c','if [ -e '+shlex.quote(remote)+' ]; then echo present; else echo absent; fi',timeout=15).strip()=='absent'
                    assert report['temporaryUiDumpRemoved'],'Owned temporary UI dump remains'
                except (RuntimeError,subprocess.TimeoutExpired,AssertionError) as error:
                    cleanup_errors.append('independent owned process/temp cleanup: '+str(error))
            report['testInputsUnchanged']=all(source.read_bytes()==startup_sources[source.name] for source in sources)
            if not report['testInputsUnchanged']:cleanup_errors.append('Startup test sources changed during the run')
            report['credentialStorageRemovedWithOwnedPackage']=bool(report['uninstalled'] and report['absenceVerified'])
            if cleanup_errors:
                report['passed'] = False
                report['cleanupErrors'] = cleanup_errors
            report['phase']='finished'
            (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
        if cleanup_errors:
            raise RuntimeError('; '.join(cleanup_errors))


if __name__ == '__main__':
    main()
