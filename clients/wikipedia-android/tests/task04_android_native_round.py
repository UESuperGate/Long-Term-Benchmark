"""Owned full-product Android round, with fresh UI reads and verified cleanup."""
import contextlib
import hashlib
import json
from pathlib import Path
import re
import shutil
import socket
import sqlite3
import subprocess
import sys
import tempfile
import time
import urllib.request
import xml.etree.ElementTree as ET
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk
from cleanup_owned_anr import close_owned_anr
from task04_apk_identity import apk_identity

class WikiAndroidRound:
    package = 'org.wikipedia.integration'
    serial = 'emulator-5554'

    def __init__(self, build_report, evidence, role, matrix_mode='live', cafe_variant_metadata=False):
        assert matrix_mode in ['live', 'captured-mock']
        self.matrix_mode = matrix_mode
        self.cafe_variant_metadata=cafe_variant_metadata
        self.out = Path(evidence).resolve()
        assert self.out.is_relative_to(ROOT / 'audits')
        self.out.mkdir(parents=True, exist_ok=False)
        self.build_report = Path(build_report).resolve()
        self.receipt = json.loads(self.build_report.read_text(encoding='utf8'))
        expected = {'base': '8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c',
                    'final': '12d1dd2bffea3db7ead5a69b2025bcbf287fe64d'}[role]
        assert self.receipt['passed'] and self.receipt['androidCommit'] == expected
        self.apk = Path(self.receipt['artifact']['path'])
        with self.apk.open('rb') as stream:
            assert hashlib.file_digest(stream, 'sha256').hexdigest() == self.receipt['artifact']['sha256']
        compiled_identity=apk_identity(self.apk,android_sdk())
        assert compiled_identity['package']=='org.wikipedia.integration' and 'targetPackage' not in compiled_identity
        self.package=compiled_identity['package']
        (self.out/'compiled-apk-identity.json').write_text(json.dumps(compiled_identity,indent=2),encoding='utf8')
        assert any(binding.get('devicePort') == 81 and binding.get('hostPort') == 18765
                   for binding in self.receipt.get('additionalReverseBindings', [])), 'French binding is required'
        shutil.copy2(self.build_report, self.out / 'build-reference.json')
        shutil.copy2(__file__, self.out / 'native-round-source.py')
        shutil.copy2(Path(__file__).with_name('cleanup_owned_anr.py'), self.out / 'owned-anr-source.py')
        shutil.copy2(Path(__file__).with_name('task04_apk_identity.py'), self.out / 'apk-identity-source.py')
        self.adb = str(android_sdk() / 'platform-tools/adb.exe')
        self.remote_xml = '/sdcard/ltb-wiki-exact-' + hashlib.sha256(str(self.out).encode()).hexdigest()[:16] + '.xml'
        self.report = {'passed': False, 'kind': 'complete-pinned-product-native-ui-observation',
            'role': role, 'androidCommit': expected, 'artifact': self.receipt['artifact'],
            'clientStateInjected': False, 'historicalAcceptanceChanged': False,
            'canonicalCaseVerdict': False, 'fullClientParity': False, 'steps': [],
            'siteMatrixMode': matrix_mode, 'networkMockOnly': matrix_mode == 'captured-mock' or cafe_variant_metadata,
            'cafeVariantMetadata':cafe_variant_metadata}
        self.role = role
        self.attempted = False
        self.preexisting = True
        self.reverse_ports = []
        self.service = None
        self.gateway_port = None
        self.lease = None
        self.device_held = False

    def command(self, *parts, timeout=45):
        result = subprocess.run([self.adb, '-s', self.serial, *parts], capture_output=True,
            text=True, encoding='utf8', errors='replace', timeout=timeout)
        assert result.returncode == 0, 'Android command failed: ' + ' '.join(parts[:3])
        return result.stdout

    def present(self):
        return 'package:' + self.package in self.command('shell', 'pm', 'list', 'packages', self.package).splitlines()

    def restart_with_process_proof(self,name):
        before=self.command('shell','pidof',self.package).split()
        assert len(before)==1 and before[0].isdigit(),'Expected the actual main client process before cold restart'
        old_pid=int(before[0]);self.command('shell','am','force-stop',self.package)
        deadline=time.monotonic()+15
        while True:
            try:self.command('shell','test','!','-d','/proc/'+str(old_pid));break
            except AssertionError:
                assert time.monotonic()<deadline,'Original client process did not exit before cold restart'
                time.sleep(.1)
        self.command('shell','am','start','-W','-n',self.component,'-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER',timeout=90)
        after=self.command('shell','pidof',self.package).split()
        assert len(after)==1 and after[0].isdigit() and int(after[0])!=old_pid
        new_pid=int(after[0]);self.command('shell','test','!','-d','/proc/'+str(old_pid))
        cmdline=self.command('shell','cat','/proc/'+str(new_pid)+'/cmdline').rstrip('\x00\r\n')
        assert cmdline==self.package,'Fresh PID was not the target main process'
        proof={'oldPid':old_pid,'newPid':new_pid,'oldProcAbsentBeforeRestart':True,'oldProcAbsentAfterRestart':True,'newProcExactPackage':self.package}
        (self.out/(name+'-process-proof.json')).write_text(json.dumps(proof,indent=2),encoding='utf8')
        return proof

    def dump(self, name):
        attempts = []
        for _ in range(4):
            self.command('shell', 'rm', '-f', self.remote_xml)
            result = subprocess.run([self.adb, '-s', self.serial, 'shell', 'uiautomator', 'dump', self.remote_xml],
                capture_output=True, text=True, encoding='utf8', errors='replace', timeout=45)
            read = subprocess.run([self.adb, '-s', self.serial, 'shell', 'cat', self.remote_xml],
                capture_output=True, text=True, encoding='utf8', errors='replace', timeout=20)
            attempts.append({'exitCode': result.returncode, 'stdout': result.stdout,
                             'stderr': result.stderr, 'freshReadExitCode': read.returncode})
            if read.returncode == 0:
                try:
                    tree = ET.fromstring(read.stdout)
                    (self.out / (name + '.xml')).write_text(read.stdout, encoding='utf8')
                    (self.out / (name + '-dump.json')).write_text(json.dumps(attempts, indent=2), encoding='utf8')
                    return tree
                except ET.ParseError:
                    pass
            time.sleep(.5)
        (self.out / (name + '-dump.json')).write_text(json.dumps(attempts, indent=2), encoding='utf8')
        raise AssertionError('No fresh parseable UI XML: ' + name)

    @staticmethod
    def find(tree, value):
        nodes = [node for node in tree.iter('node') if node.get('enabled') == 'true']
        exact = [node for node in nodes if value in (node.get('resource-id'), node.get('text'), node.get('content-desc'))]
        if exact: return exact
        return [node for node in nodes if any(label.split('\n', 1)[0] == value
            for label in (node.get('text', ''), node.get('content-desc', '')) if '\n' in label)]

    def tap_node(self, node, name, text=None, long=False):
        bounds = list(map(int, re.findall(r'\d+', node.get('bounds', ''))))
        assert len(bounds) == 4
        x, y = str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2)
        if long: self.command('shell', 'input', 'swipe', x, y, x, y, '800')
        else: self.command('shell', 'input', 'tap', x, y)
        if text is not None:
            existing = node.get('text', '')
            if existing:
                self.command('shell', 'input', 'keyevent', 'KEYCODE_MOVE_END')
                self.command('shell', 'input', 'keyevent', *['KEYCODE_DEL'] * len(existing))
            # Android input text supports these fixture strings without shell syntax.
            assert re.fullmatch(r'[A-Za-z0-9 _]+', text)
            self.command('shell', 'input', 'text', text.replace(' ', '%s'))
        self.report['steps'].append({'name': name, 'realUi': True, 'longPress': long})
        time.sleep(.25)

    def tap(self, value, name, timeout=60):
        deadline = time.monotonic() + timeout
        while True:
            tree = self.dump(name + '-before')
            reminder = self.find(tree, 'No thanks') or self.find(tree, 'Not now')
            if self.find(tree, 'Sync collections') and reminder:
                self.tap_node(reminder[0], 'dismiss-sync-reminder')
                continue
            nodes = self.find(tree, value)
            if nodes:
                assert len(nodes) == 1, 'Ambiguous UI control: ' + value
                self.tap_node(nodes[0], name)
                return
            if self.find(tree, self.package + ':id/fragment_onboarding_skip_button'):
                self.tap_node(self.find(tree, self.package + ':id/fragment_onboarding_skip_button')[0], 'skip-real-onboarding')
            elif self.find(tree, 'com.android.permissioncontroller:id/permission_allow_button') and any(
                    'wikipedia' in node.get('text','').lower() for node in tree.iter('node')):
                self.tap_node(self.find(tree, 'com.android.permissioncontroller:id/permission_allow_button')[0], 'allow-owned-wikipedia-permission')
            elif self.find(tree, 'Close') and any('widget' in node.get('text', '').lower() for node in tree.iter('node')):
                self.tap_node(self.find(tree, 'Close')[0], 'dismiss-search-widget-prompt')
            else:
                assert time.monotonic() < deadline, 'UI control unavailable: ' + value
                time.sleep(.4)

    def room(self, name):
        for _ in range(6):
            with tempfile.TemporaryDirectory(prefix='wiki-canonical-readonly-') as folder:
                database_path = Path(folder) / 'wikipedia.db'
                def read(suffix):
                    return subprocess.run([self.adb, '-s', self.serial, 'exec-out', 'run-as', self.package,
                        'cat', 'databases/wikipedia.db' + suffix], capture_output=True, timeout=25)
                first = read('')
                assert first.returncode == 0, 'Own real Room database unavailable'
                database_path.write_bytes(first.stdout)
                wal = read('-wal')
                if wal.returncode == 0: database_path.with_name('wikipedia.db-wal').write_bytes(wal.stdout)
                if read('').stdout != first.stdout: continue
                try:
                    with contextlib.closing(sqlite3.connect(database_path.as_uri() + '?mode=ro', uri=True)) as database:
                        assert database.execute('PRAGMA quick_check').fetchone()[0] == 'ok'
                        lists = database.execute('SELECT id,listTitle FROM ReadingList').fetchall()
                        pages = database.execute('SELECT id,listId,wiki,apiTitle,lang,status,offline FROM ReadingListPage').fetchall()
                    result = {'readOnly': True, 'collections': [{'id': row[0], 'title': row[1]} for row in lists],
                        'memberships': [dict(zip(['id', 'listId', 'wikiAuthority', 'apiTitle', 'lang', 'status', 'offline'], row)) for row in pages]}
                    (self.out / (name + '-room.json')).write_text(json.dumps(result, indent=2), encoding='utf8')
                    return result
                except (sqlite3.DatabaseError, AssertionError): time.sleep(.3)
        raise AssertionError('Real Room snapshot was inconsistent')

    def __enter__(self):
        try:
            script = Path(__file__).with_name('task04_service_gateway.py')
            shutil.copy2(script, self.out / 'gateway-source.py')
            gateway_command = [sys.executable, str(script), '--evidence', str(self.out / 'gateway'),
                '--port', '0', '--sitematrix-mode', self.matrix_mode]
            if self.cafe_variant_metadata:
                gateway_command.append('--cafe-variant-metadata')
                shutil.copy2(Path(__file__).with_name('task04_display_title_fixture.py'),self.out/'metadata-fixture-source.py')
            if self.matrix_mode == 'captured-mock':
                capture = ROOT / 'audits/wikipedia_full_migration_20261210/task04-real-sitematrix-preflight-20261217-v2/response.json'
                gateway_command.extend(['--capture', str(capture)])
            with (self.out / 'gateway.stdout.log').open('wb') as stdout, (self.out / 'gateway.stderr.log').open('wb') as stderr:
                self.service = subprocess.Popen(gateway_command,
                    cwd=ROOT, stdout=stdout, stderr=stderr, creationflags=subprocess.CREATE_NO_WINDOW)
            for _ in range(100):
                assert self.service.poll() is None, 'Own exclusive gateway failed'
                if (self.out / 'gateway/service.json').exists(): break
                time.sleep(.05)
            profile = json.loads((self.out / 'gateway/service.json').read_text(encoding='utf8'))
            self.gateway_port = int(profile['port'])
            self.report['gatewayHostPort'] = self.gateway_port
            assert profile['siteMatrixMode'] == self.matrix_mode
            assert profile['networkMockOnly'] == (self.matrix_mode == 'captured-mock' or self.cafe_variant_metadata)
            assert profile['cafeVariantMetadata']==self.cafe_variant_metadata
            opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with opener.open('http://127.0.0.1:' + str(self.gateway_port) + '/_ltb_gateway_health', timeout=10) as response:
                health = json.load(response)
            assert health['sourceSha256'] == hashlib.sha256(script.read_bytes()).hexdigest() and health['exclusiveBind']
            assert health['cafeVariantMetadata']==self.cafe_variant_metadata
            if self.cafe_variant_metadata:
                assert health['metadataFixtureSourceSha256']==profile['metadataFixtureSourceSha256']==hashlib.sha256((self.out/'metadata-fixture-source.py').read_bytes()).hexdigest()
            self.report['gatewayIdentityVerified'] = True
            upstream=[]
            for name,query in [('siteinfo','action=query&meta=siteinfo&siprop=general'),('login-token','action=query&meta=tokens&type=login')]:
                with opener.open('http://127.0.0.1:18765/w/api.php?format=json&formatversion=2&'+query,timeout=30) as response:
                    value=json.load(response)
                    valid=bool(value.get('query',{}).get('general')) if name=='siteinfo' else bool(value.get('query',{}).get('tokens',{}).get('logintoken'))
                    upstream.append({'name':name,'httpStatus':response.status,'passed':response.status==200 and valid})
            (self.out/'real-upstream-preinstall-health.json').write_text(json.dumps({'checks':upstream,'tokenValuesStored':False},indent=2),encoding='utf8')
            assert all(check['passed'] for check in upstream),'Actual MediaWiki is unhealthy; no app was installed'
            self.lease = lock_path('ltb-android-device-' + hashlib.sha256(self.serial.encode()).hexdigest()[:16]).open('a+')
            flock(self.lease, LOCK_EX)
            self.device_held = True
            before=self.command('shell','pm','list','packages')
            assert 'package:android' in before.splitlines() and all(line.startswith('package:') for line in before.splitlines() if line.strip()),'Actual preinstall package inventory was invalid'
            (self.out/'packages-before.txt').write_text(before,encoding='utf8')
            self.preexisting = 'package:'+self.package in before.splitlines()
            self.report['preInstallPresent'] = self.preexisting
            assert not self.preexisting, 'Preserving a preexisting package and its data'
            self.report['availableMiBBeforeInstall'] = psutil.virtual_memory().available // 1048576
            self.report['requiredAvailableMiB'] = 2048
            self.report['resourceDeferred'] = self.report['availableMiBBeforeInstall'] < 2048
            assert not self.report['resourceDeferred'], 'Resource deferred before installation'
            anr = self.out / 'preflight-owned-anr'
            anr.mkdir()
            self.report['preflightAnrCleanup'] = close_owned_anr(self.command, anr, self.package)
            assert self.report['preflightAnrCleanup']['dialogAbsenceVerified']
            mappings = self.command('reverse', '--list').splitlines()
            for port in [80, 81]:
                assert not any(len(line.split()) >= 3 and line.split()[-2] == 'tcp:' + str(port) for line in mappings), 'Preserving a preexisting Wiki mapping'
                self.reverse_ports.append(port)
                self.command('reverse', 'tcp:' + str(port), 'tcp:' + str(self.gateway_port))
                assert any(line.split()[-2:] == ['tcp:' + str(port), 'tcp:' + str(self.gateway_port)]
                           for line in self.command('reverse', '--list').splitlines()), 'New Wiki reverse was not verified'
            self.attempted = True
            installation = self.command('install', str(self.apk), timeout=180)
            (self.out / 'install.txt').write_text(installation, encoding='utf8')
            assert 'Success' in installation and self.present()
            launchers = self.command('shell', 'cmd', 'package', 'query-activities', '--brief', '-a', 'android.intent.action.MAIN',
                '-c', 'android.intent.category.LAUNCHER', '-p', self.package)
            choices = [line.strip() for line in launchers.splitlines() if line.strip().startswith(self.package + '/') and line.strip().endswith('.DefaultIcon')]
            assert len(choices) == 1
            self.component = choices[0]
            self.command('shell', 'am', 'start', '-W', '-n', self.component, '-a', 'android.intent.action.MAIN',
                '-c', 'android.intent.category.LAUNCHER', timeout=90)
            self.tap(self.package + ':id/nav_tab_reading_lists', 'initial-real-main-navigation', timeout=120)
            return self
        except BaseException as error:
            self.cleanup(error)
            raise

    def __exit__(self, kind, error, traceback):
        self.cleanup(error)
        return False

    def cleanup(self, error=None):
        if error:
            self.report.update(errorType=type(error).__name__, error=str(error), passed=False)
        if self.device_held:
            if self.attempted and not self.preexisting:
                try: self.command('shell', 'am', 'force-stop', self.package)
                except Exception as failure: self.report['forceStopErrorType'] = type(failure).__name__
                try: self.report['uninstallOutput'] = self.command('uninstall', self.package)
                except Exception as failure: self.report['uninstallErrorType'] = type(failure).__name__
                try:
                    after=self.command('shell','pm','list','packages')
                    assert 'package:android' in after.splitlines() and all(line.startswith('package:') for line in after.splitlines() if line.strip())
                    (self.out/'packages-after.txt').write_text(after,encoding='utf8')
                    self.report['absenceVerified'] = 'package:'+self.package not in after.splitlines()
                    self.report['uninstalled'] = self.report['absenceVerified']
                except Exception as failure: self.report['absenceCheckErrorType'] = type(failure).__name__
                try:
                    anr = self.out / 'owned-anr'
                    anr.mkdir(exist_ok=True)
                    self.report['anrCleanup'] = close_owned_anr(self.command, anr, self.package)
                except Exception as failure: self.report['anrCleanupErrorType'] = type(failure).__name__
            reverse_cleanup = {}
            for port in self.reverse_ports:
                try:
                    mappings = self.command('reverse', '--list').splitlines()
                    relevant = [line for line in mappings if len(line.split()) >= 3 and line.split()[-2] == 'tcp:' + str(port)]
                    assert all(line.split()[-1] == 'tcp:' + str(self.gateway_port) for line in relevant)
                    if relevant: self.command('reverse', '--remove', 'tcp:' + str(port))
                except Exception:
                    self.report.setdefault('reverseCleanupWarnings', []).append(port)
                try:
                    reverse_cleanup[str(port)] = not any(len(line.split()) >= 3 and line.split()[-2] == 'tcp:' + str(port) for line in self.command('reverse', '--list').splitlines())
                except Exception:
                    reverse_cleanup[str(port)] = False
            self.report['createdReverseAbsenceVerified'] = reverse_cleanup
            try:
                self.command('shell', 'rm', '-f', self.remote_xml)
                self.command('shell','test','!','-e',self.remote_xml)
                self.report['remoteXmlAbsenceVerified']=True
            except Exception as failure: self.report['remoteXmlCleanupErrorType'] = type(failure).__name__
            try: self.lease.close()
            except Exception as failure: self.report['deviceLeaseCloseErrorType'] = type(failure).__name__
            self.device_held = False
        if self.lease is not None and not self.lease.closed:
            try: self.lease.close()
            except Exception as failure: self.report['deviceLeaseCloseErrorType'] = type(failure).__name__
        if self.service is not None:
            try:
                if self.service.poll() is None:
                    self.service.terminate()
                    try: self.service.wait(timeout=15)
                    except subprocess.TimeoutExpired:
                        self.service.kill()
                        self.service.wait(timeout=10)
            except Exception as failure: self.report['serviceCleanupErrorType'] = type(failure).__name__
            self.report['ownedGatewayProcessAbsent'] = self.service.poll() is not None
            try:
                with socket.socket() as probe:
                    probe.settimeout(1)
                    self.report['gatewayListenerAbsenceVerified'] = self.gateway_port is not None and probe.connect_ex(('127.0.0.1', self.gateway_port)) != 0
            except Exception as failure: self.report['gatewayListenerCheckErrorType'] = type(failure).__name__
        if self.attempted:
            self.report['passed'] = self.report['passed'] and self.report.get('absenceVerified', False) and self.report.get('anrCleanup', {}).get('dialogAbsenceVerified', False)
        if self.reverse_ports:
            self.report['passed'] = self.report['passed'] and all(self.report.get('createdReverseAbsenceVerified', {}).values())
        if self.attempted:self.report['passed']=self.report['passed'] and self.report.get('remoteXmlAbsenceVerified',False)
        if self.service is not None and not (self.report.get('ownedGatewayProcessAbsent') and self.report.get('gatewayListenerAbsenceVerified')): self.report['passed'] = False
        (self.out / 'report.json').write_text(json.dumps(self.report, indent=2), encoding='utf8')
