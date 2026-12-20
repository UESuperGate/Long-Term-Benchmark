"""Lifecycle for one exclusive auxiliary HTTP listener owned by one test round."""
import hashlib
import json
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time
import urllib.request

ROOT = Path(__file__).resolve().parents[3]

class GatewaySession:
    def __init__(self, directory, metadata_title='', metadata_fault='none', delay_seconds=10, readinglists_contract='none', controlled_setup_401_once=False, readinglists_network_gate=False, cafe_variant_metadata=False, api_network_gate=False, readinglist_policy_gate=False):
        self.directory = Path(directory).resolve()
        assert self.directory.is_relative_to(ROOT / 'audits') and not self.directory.exists()
        self.metadata_title = metadata_title
        self.metadata_fault = metadata_fault
        self.delay_seconds = delay_seconds
        assert readinglists_contract in ['none','account-v1']
        self.readinglists_contract = readinglists_contract
        assert not controlled_setup_401_once or readinglists_contract=='account-v1'
        self.controlled_setup_401_once=controlled_setup_401_once
        assert not readinglists_network_gate or readinglists_contract=='account-v1'
        self.readinglists_network_gate=readinglists_network_gate
        self.cafe_variant_metadata=cafe_variant_metadata
        assert not api_network_gate or readinglists_contract=='account-v1'
        self.api_network_gate=api_network_gate
        assert not readinglist_policy_gate or readinglists_contract=='account-v1'
        self.readinglist_policy_gate=readinglist_policy_gate
        self.process = None
        self.port = None
        self.profile = None

    def start(self):
        script = Path(__file__).with_name('task04_service_gateway.py')
        self.directory.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(script, self.directory.parent / 'gateway-startup-source.py')
        shutil.copy2(__file__, self.directory.parent / 'gateway-lifecycle-startup-source.py')
        shutil.copy2(Path(__file__).with_name('exclusive_http_server.py'), self.directory.parent / 'gateway-exclusive-startup-source.py')
        if self.readinglists_contract != 'none':
            shutil.copy2(Path(__file__).with_name('task04_readinglist_accounts.py'), self.directory.parent / 'gateway-readinglists-account-source.py')
            shutil.copy2(ROOT/'scripts/serve_readinglists_mock.py', self.directory.parent / 'gateway-readinglists-contract-source.py')
        if self.cafe_variant_metadata:
            shutil.copy2(Path(__file__).with_name('task04_display_title_fixture.py'),self.directory.parent/'gateway-metadata-fixture-source.py')
        command = [sys.executable, str(script), '--evidence', str(self.directory), '--port', '0',
                   '--metadata-fault', self.metadata_fault, '--metadata-title', self.metadata_title,
                   '--metadata-delay-seconds', str(self.delay_seconds), '--readinglists-contract', self.readinglists_contract]
        if self.controlled_setup_401_once:command.append('--controlled-setup-401-once')
        if self.readinglists_network_gate:command.append('--readinglists-network-gate')
        if self.cafe_variant_metadata:command.append('--cafe-variant-metadata')
        if self.api_network_gate:command.append('--api-network-gate')
        if self.readinglist_policy_gate:command.append('--readinglist-policy-gate')
        try:
            with self.directory.with_suffix('.stdout.log').open('wb') as stdout, self.directory.with_suffix('.stderr.log').open('wb') as stderr:
                self.process = subprocess.Popen(command, cwd=ROOT, stdout=stdout, stderr=stderr,
                                                creationflags=subprocess.CREATE_NO_WINDOW)
            for _ in range(100):
                assert self.process.poll() is None, 'Owned gateway failed before binding'
                if (self.directory / 'service.json').exists(): break
                time.sleep(.05)
            self.profile = json.loads((self.directory / 'service.json').read_text(encoding='utf8'))
            self.port = int(self.profile['port'])
            opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with opener.open('http://127.0.0.1:' + str(self.port) + '/_ltb_gateway_health', timeout=10) as response:
                health = json.load(response)
            assert health['sourceSha256'] == hashlib.sha256(script.read_bytes()).hexdigest()
            assert health['exclusiveBind'] and health['metadataFault'] == self.metadata_fault
            assert health['readingListsContract'] == self.readinglists_contract
            assert health['controlledSetup401Once']==self.controlled_setup_401_once==self.profile['controlledSetup401Once']
            assert health['readingListsNetworkGateEnabled']==self.readinglists_network_gate==self.profile['readingListsNetworkGateEnabled']
            assert health['cafeVariantMetadata']==self.cafe_variant_metadata==self.profile['cafeVariantMetadata']
            assert health['apiNetworkGateEnabled']==self.api_network_gate==self.profile['apiNetworkGateEnabled']
            assert health['readingListPolicyGateEnabled']==self.readinglist_policy_gate==self.profile['readingListPolicyGateEnabled']
            metadata_sha=hashlib.sha256((self.directory.parent/'gateway-metadata-fixture-source.py').read_bytes()).hexdigest() if self.cafe_variant_metadata else None
            assert health['metadataFixtureSourceSha256']==self.profile['metadataFixtureSourceSha256']==metadata_sha
            expected_sources = None
            if self.readinglists_contract != 'none':
                expected_sources = {name:hashlib.sha256(path.read_bytes()).hexdigest() for name,path in [
                    ('accountBoundary',self.directory.parent/'gateway-readinglists-account-source.py'),
                    ('existingContract',self.directory.parent/'gateway-readinglists-contract-source.py')]}
            assert health['readingListsSources'] == self.profile['readingListsSources'] == expected_sources
            assert self.profile['networkMockOnly'] == (self.metadata_fault != 'none' or self.readinglists_contract != 'none' or self.cafe_variant_metadata)
            return self
        except BaseException:
            self.stop()
            raise

    def stop(self):
        result = {'createdChildThisInvocation': self.process is not None}
        if self.process is not None:
            try:
                if self.process.poll() is None:
                    self.process.terminate()
                    try: self.process.wait(timeout=15)
                    except subprocess.TimeoutExpired:
                        self.process.kill()
                        self.process.wait(timeout=10)
            except Exception as error: result['processCleanupErrorType'] = type(error).__name__
            result['ownedProcessAbsenceVerified'] = self.process.poll() is not None
        if self.port is not None:
            try:
                with socket.socket() as probe:
                    probe.settimeout(1)
                    result['listenerAbsenceVerified'] = probe.connect_ex(('127.0.0.1', self.port)) != 0
            except Exception as error: result['listenerCheckErrorType'] = type(error).__name__
            result['port'] = self.port
        result['passed'] = result.get('ownedProcessAbsenceVerified', self.process is None) and result.get('listenerAbsenceVerified', self.port is None)
        self.directory.parent.mkdir(parents=True, exist_ok=True)
        (self.directory.parent / 'gateway-cleanup.json').write_text(json.dumps(result, indent=2), encoding='utf8')
        return result
