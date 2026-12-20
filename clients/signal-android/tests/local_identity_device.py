"""Exercise libsignal identity creation and cold restoration through native UI."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import threading
import time
import traceback

ROOT = Path(__file__).resolve().parents[3]
EXECUTED_SOURCE = Path(__file__).read_bytes()
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from signal_backend_mock import SignalMockStore, STUB_VERIFY_CODE, make_handler
from ltb_http_server import ExclusiveThreadingHTTPServer as ThreadingHTTPServer

TEST_TEXT = 'Signal ciphertext fixture only'
ORDINARY_TEXT = 'Signal ordinary conversation text fixture only'
REPLY_TEXT = 'Signal reply fixture only'
ANDROID_REPLY_TEXT = 'Signal Android reply fixture only'
ANDROID_ATTACHMENT_TEXT = 'Signal native Android attachment fixture only'
ORDINARY_FILE_CAPTION = 'Signal ordinary file caption fixture only'


def system_picker_rows(layout):
    """Exclude the covered application's identically named messages."""
    def visit(node, in_picker=False):
        attributes = node.get('attributes', {})
        in_picker = in_picker or attributes.get('type') == 'UIExtensionComponent'
        if in_picker:
            yield attributes
        for child in node.get('children', []):
            yield from visit(child, in_picker)
    return list(visit(layout))


class LostFirstMessageResponse(SignalMockStore):
    """Deliver the envelope once, then simulate a lost acknowledgement."""

    def __init__(self):
        super().__init__()
        self.attempts = []

    def submit_envelope(self, credentials, destination, body):
        with self.lock:
            status, result = super().submit_envelope(credentials, destination, body)
            if status == 200:
                self.attempts.append(body)
                if len(self.attempts) == 1:
                    return 503, {'error': 'simulated_lost_acknowledgement'}
            return status, result


class LostFirstRefillResponse(LostFirstMessageResponse):
    def __init__(self):
        super().__init__()
        self.refill_attempts = []
        self.claimed_ec = []

    def publish_one_time_keys(self, credentials, namespace, body):
        with self.lock:
            status, result = super().publish_one_time_keys(credentials, namespace, body)
            if namespace == 'aci' and set(body) == {'preKeys'} and status == 200:
                self.refill_attempts.append(body)
                if len(self.refill_attempts) == 1:
                    return 503, {'error': 'simulated_lost_refill_acknowledgement'}
            return status, result

    def claim_pre_keys(self, credentials, destination, device):
        with self.lock:
            status, result = super().claim_pre_keys(credentials, destination, device)
            if status == 200 and result['devices'][0].get('preKey'):
                self.claimed_ec.append((destination, result['devices'][0]['preKey']['keyId']))
            return status, result


def registration_flow(binary, args, out, command, wait, bundle, store, report, *,
                      number='+12025550123', recipient=None, claim=True, publish=True, live_recipient=False,
                      upgrade_before_retry=None):
    def restart():
        command('shell', 'aa', 'force-stop', bundle)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')

    def act(control, step, text=None):
        wait(control, step + '-ready')
        options = {} if text is None else {'action_type': 'inputText', 'text_value': text,
                                           'replace_text': True, 'hide_keyboard': True}
        result = tap_control(binary, args.serial, control, step, out / (step + '-input.json'), **options)
        assert result['performed'], result
        if text is not None:
            # A fresh test VM may show the stock IME's privacy sheet after
            # focusing a field. Decline that specific third-party sheet; do
            # not accept its network/contact/camera/microphone consent.
            response=command('shell','uitest','dumpLayout')
            match=re.search(r'/data/\S+\.json',response)
            if match:
                remote=match.group()
                try:
                    payload=command('shell','cat',remote)
                    (out/(step+'-ime-check.json')).write_text(payload,encoding='utf8')
                    def walk(node):
                        yield node.get('attributes',{})
                        for child in node.get('children',[]):yield from walk(child)
                    controls=list(walk(json.loads(payload)))
                    ime=any(row.get('id')=='Paf.Permission.appName' and row.get('text')=='小艺输入法' for row in controls)
                    cancel=any(row.get('id')=='Paf.Permission.button_cancel' and row.get('text')=='取消' for row in controls)
                    if ime and cancel:
                        action=tap_control(binary,args.serial,'Paf.Permission.button_cancel',step+'-decline-ime',out/(step+'-decline-ime.json'))
                        assert action['performed'],action
                        report['stockImePrivacyDeclined']=True
                finally:command('shell','rm','-f',remote)

    with store.lock:
        previous_accounts = set(store.accounts)
        previous_sessions = set(store.sessions)
    act('signal-registration-open', 'open-registration')
    act('signal-registration-number-input', 'enter-test-number', number)
    act('signal-registration-start', 'start-registration')
    act('signal-registration-request-code', 'request-code')
    wait('signal-registration-code-input', 'code-requested')
    restart()
    act('signal-registration-open', 'resume-registration')
    act('signal-registration-code-input', 'enter-incorrect-code', '654321')
    act('signal-registration-verify', 'submit-incorrect-code')
    failure, _ = wait('signal-registration-error', 'incorrect-code-rejected')
    assert failure['text'] == 'Verification code rejected', failure
    with store.lock:
        new_sessions = set(store.sessions) - previous_sessions
        assert len(new_sessions) == 1 and set(store.accounts) == previous_accounts
        assert not store.sessions[new_sessions.pop()]['verified']
    report['checks']['verificationSessionResumedAndWrongCodeRejected'] = True

    act('signal-registration-code-input', 'enter-correct-code', STUB_VERIFY_CODE)
    act('signal-registration-verify', 'verify-phone')
    act('signal-registration-submit', 'register-account')
    aci, _ = wait('signal-registration-aci', 'registered-aci')
    pni, _ = wait('signal-registration-pni', 'registered-pni')
    with store.lock:
        assert set(store.accounts) - previous_accounts == {aci['text']}
        account = store.accounts[aci['text']]
        assert account['number'] == number and account['pni'] == pni['text'] != aci['text']
        posted = store.registration_bundles[aci['text']]
        assert len(posted) == 6
        for namespace in ('aci', 'pni'):
            for kind in ('SignedPreKey', 'PqLastResortPreKey'):
                assert set(posted[namespace + kind]) == {'keyId', 'publicKey', 'signature'}
    report['checks']['serverReadbackOfBothPublicRegistrationBundles'] = True
    if args.one_time_prekeys:
        act('signal-one-time-create', 'create-one-time-batches')
        count, _ = wait('signal-one-time-count', 'one-time-count-before-restart')
        assert count['text'] == '200 EC and 200 Kyber one-time pre-keys'
        generated_batches = []
        for namespace in ('aci', 'pni'):
            row, _ = wait(f'signal-{namespace}-one-time-batch', namespace + '-one-time-batch-generated')
            assert len(base64.b64decode(row['text'], validate=True)) == 32
            generated_batches.append(row['text'])
        assert len(set(generated_batches)) == 2
        report['checks']['bothOneTimePreKeyBatchesGenerated'] = True
    if args.upload_prekeys and publish:
        act('signal-one-time-upload', 'upload-pre-key-batches')
        wait('signal-one-time-uploaded', 'pre-key-batches-uploaded')
        for namespace, digest in zip(('aci', 'pni'), generated_batches):
            with store.lock:
                uploaded = store.one_time_keys[aci['text'], namespace]

            def padded(text):
                return text + '=' * (-len(text) % 4)

            batch = {
                'ec': [{'id': row['keyId'], 'publicKey': padded(row['publicKey']), 'signature': ''}
                       for row in uploaded['preKeys']],
                'kyber': [{'id': row['keyId'], 'publicKey': padded(row['publicKey']), 'signature': padded(row['signature'])}
                          for row in uploaded['pqPreKeys']],
            }
            assert len(batch['ec']) == len(batch['kyber']) == 100
            serialized = json.dumps(batch, separators=(',', ':')).encode('utf8')
            assert base64.b64decode(digest, validate=True) == hashlib.sha256(serialized).digest()
        report['checks']['allFourUploadedPublicKeyBatchesMatchDeviceKeys'] = True
    restart()
    act('signal-registration-open', 'restore-registration')
    cold_aci, _ = wait('signal-registration-aci', 'registered-aci-cold')
    cold_pni, _ = wait('signal-registration-pni', 'registered-pni-cold')
    assert cold_aci['text'] == aci['text'] and cold_pni['text'] == pni['text']
    with store.lock:
        assert set(store.accounts) - previous_accounts == {aci['text']} and store.registration_bundles[aci['text']] == posted
    report['checks']['sameAccountRestoredAfterColdRestart'] = True
    if args.one_time_prekeys:
        cold, _ = wait('signal-one-time-count', 'one-time-count-cold')
        assert cold['text'] == count['text']
        for namespace, digest in zip(('aci', 'pni'), generated_batches):
            row, _ = wait(f'signal-{namespace}-one-time-batch', namespace + '-one-time-batch-cold')
            assert row['text'] == digest
        report['checks']['bothOneTimePreKeyBatchesRestoredAfterColdRestart'] = True
        if args.upload_prekeys and publish:
            act('signal-one-time-upload', 'retry-batch-upload')
            wait('signal-one-time-uploaded', 'batch-upload-idempotent')
            with store.lock:
                assert all((aci['text'], namespace) in store.one_time_keys for namespace in ('aci', 'pni'))
            report['checks']['sameBatchesPublishedAfterColdRestart'] = True
            if args.refill_prekeys and (not args.recipient_project or not claim):
                with store.lock:
                    initial_aci = dict(store.one_time_keys[aci['text'], 'aci'])
                    initial_pni = dict(store.one_time_keys[aci['text'], 'pni'])
                    ec_keys, _ = store.remaining_keys[aci['text'], 'aci']
                    for _ in range(91):
                        ec_keys.popleft()
                act('signal-one-time-refill', 'refill-only-low-aci-ec')
                error, _ = wait('signal-registration-error', 'refill-acknowledgement-lost')
                assert '503' in error['text']
                with store.lock:
                    replacement = dict(store.one_time_keys[aci['text'], 'aci'])
                    assert replacement['pqPreKeys'] == initial_aci['pqPreKeys']
                    assert set(row['keyId'] for row in replacement['preKeys']).isdisjoint(
                        row['keyId'] for row in initial_aci['preKeys'])
                    assert len(replacement['preKeys']) == 100
                    assert store.one_time_keys[aci['text'], 'pni'] == initial_pni
                if args.upgrade_refill_project:
                    assert upgrade_before_retry is not None
                    upgrade_before_retry()
                restart()
                act('signal-registration-open', 'restore-pending-pre-key-refill')
                act('signal-one-time-refill', 'retry-the-same-aci-ec-refill')
                result, _ = wait('signal-one-time-refill-result', 'refill-confirmed-after-restart')
                assert result['text'] == 'One-time pre-key supply replenished'
                with store.lock:
                    assert store.refill_attempts == [{'preKeys': replacement['preKeys']}] * 2
                act('signal-one-time-refill', 'preserve-sufficient-key-supply')
                result, _ = wait('signal-one-time-refill-result', 'sufficient-supply-no-write')
                assert result['text'] == 'One-time pre-key supply is sufficient'
                assert len(store.refill_attempts) == 2
                report['checks']['aciEcOnlyRefillRetriedAfterColdRestart'] = True
                report['checks']['healthyKyberAndPniSupplyUnchanged'] = True
                if args.upgrade_refill_project:
                    report['checks']['legacyPendingRefillSurvivedOverlayUpgrade'] = True
                    with store.lock:
                        available, _ = store.remaining_keys[aci['text'], 'aci']
                        for _ in range(91):
                            available.popleft()
                    act('signal-one-time-refill', 'write-refill-with-new-retention-format')
                    result, _ = wait('signal-one-time-refill-result', 'new-format-refill-succeeded')
                    assert result['text'] == 'One-time pre-key supply replenished'
                    with store.lock:
                        assert len(store.refill_attempts) == 3
                        fresh = store.refill_attempts[-1]['preKeys']
                        prior_ids = {row['keyId'] for row in initial_aci['preKeys'] + replacement['preKeys']}
                        assert len(fresh) == 100 and prior_ids.isdisjoint(row['keyId'] for row in fresh)
                    restart()
                    act('signal-registration-open', 'reopen-account-with-new-format-refill')
                    act('signal-one-time-refill', 'check-new-format-refill-after-restart')
                    result, _ = wait('signal-one-time-refill-result', 'new-format-refill-restored')
                    assert result['text'] == 'One-time pre-key supply is sufficient'
                    with store.lock:
                        assert len(store.refill_attempts) == 3
                    report['checks']['newRefillFormatRestoredWithoutResubmittingKeys'] = True
            if args.claim_prekeys and claim:
                target = recipient or aci['text']
                if recipient:
                    with store.lock:
                        assert recipient != aci['text']
                        assert store.registration_bundles[recipient]['aciIdentityKey'] != posted['aciIdentityKey']
                    report['checks']['separateRegisteredSenderAndRecipientIdentities'] = True
                act('signal-prekey-recipient', 'enter-test-bundle-id', target)
                act('signal-prekey-claim', 'claim-test-bundle')
                result, _ = wait('signal-prekey-claim-result', 'test-bundle-verified')
                assert result['text'] == 'Verified 1 recipient device key bundle'
                expected_aci = 0 if args.last_resort_recipient else 99
                expected_pni = 0 if args.last_resort_recipient else 100
                if not live_recipient:
                    with store.lock:
                        ec, pq = store.remaining_keys.get((target, 'aci'), ((), ()))
                        assert len(ec) == len(pq) == expected_aci
                        pni_ec, pni_pq = store.remaining_keys.get((target, 'pni'), ((), ()))
                        assert len(pni_ec) == len(pni_pq) == expected_pni
                        if recipient:
                            sender_ec, sender_pq = store.remaining_keys[(aci['text'], 'aci')]
                            assert len(sender_ec) == len(sender_pq) == 100
                report['checks']['claimedRecipientBundleVerifiedWithLibsignal'] = True
                if args.outgoing_session:
                    result, _ = wait('signal-outgoing-session-result', 'test-device-session-established')
                    assert result['text'] == 'Established 1 encrypted Signal device session'
                    report['checks']['libsignalCreatedOutgoingSession'] = True
                    if args.last_resort_recipient:
                        with store.lock:
                            assert (target, 'aci') not in store.one_time_keys
                        report['checks']['establishedWithLastResortKyberAndNoOneTimeEcKey'] = True
                    restart()
                    act('signal-registration-open', 'restore-for-device-session')
                    act('signal-prekey-recipient', 'enter-existing-session-id', target)
                    act('signal-prekey-claim', 'open-existing-session')
                    result, _ = wait('signal-outgoing-session-result', 'test-device-session-restored')
                    assert result['text'] == 'Restored 1 encrypted Signal device session'
                    if not live_recipient:
                        with store.lock:
                            remaining_ec, remaining_pq = store.remaining_keys.get((target, 'aci'), ((), ()))
                            assert len(remaining_ec) == len(remaining_pq) == expected_aci
                        report['checks']['encryptedSessionRestoredWithoutClaimingMoreKeys'] = True
                    if live_recipient:
                        act('signal-outbox-text', 'enter-message-for-android', TEST_TEXT)
                        act('signal-outbox-send', 'send-message-for-android')
                        result, _ = wait('signal-outbox-result', 'harmonys-encrypted-message-sent')
                        assert result['text'] == 'Encrypted test message sent'
                        with store.lock:
                            frames = [value for (source, destination, _), value in store.received_envelopes.items()
                                      if source == aci['text'] and destination == target]
                            assert len(frames) == 1 and len(frames[0]['messages']) == 1
                            envelope = frames[0]['messages'][0]
                            assert envelope['type'] == 3
                            assert TEST_TEXT.encode() not in base64.b64decode(envelope['content'], validate=True)
                        report['checks']['harmonySubmittedLibsignalCiphertextForAndroid'] = True
                    elif args.encrypted_outbox:
                        message = TEST_TEXT
                        act('signal-outbox-text', 'enter-encrypted-test-message', message)
                        act('signal-outbox-send', 'send-encrypted-test-message')
                        error, _ = wait('signal-registration-error', 'first-message-result-lost')
                        assert error['text'] == 'Could not send encrypted Signal message (503)'
                        with store.lock:
                            first = store.attempts[0]
                            assert first['destination'] == target and len(first['messages']) == 1
                            assert first['messages'][0]['type'] == 3
                            assert message.encode() not in base64.b64decode(first['messages'][0]['content'], validate=True)
                            assert len(store.inbox[target]) == 1
                        report['checks']['sourceShapedTransportReceivedLibsignalPreKeyCiphertext'] = True
                        if upgrade_before_retry:
                            upgrade_before_retry()
                        restart()
                        act('signal-registration-open', 'restore-for-outbox')
                        act('signal-prekey-recipient', 'enter-outbox-recipient', target)
                        act('signal-prekey-claim', 'load-encrypted-outbox')
                        retry, _ = wait('signal-outbox-send', 'cold-outbox-retry')
                        assert retry['text'] == 'Retry encrypted message'
                        act('signal-outbox-send', 'retry-same-encrypted-envelope')
                        result, _ = wait('signal-outbox-result', 'encrypted-outbox-sent')
                        assert result['text'] == 'Encrypted test message sent'
                        with store.lock:
                            assert store.attempts == [first, first] and len(store.inbox[target]) == 1
                        report['checks']['coldRetryResentSameCiphertextWithoutDuplicateDelivery'] = True
                        if upgrade_before_retry:
                            report['checks']['samePendingEnvelopeAfterNativeStoreUpgrade'] = True
    act('signal-registration-back', 'leave-registration')
    for namespace, identity_control in (('aci', 'signal-identity-public-key'), ('pni', 'signal-pni-public-key')):
        identity, _ = wait(identity_control, namespace + '-public-key-bound')
        signed, _ = wait(f'signal-{namespace}-signed-prekey', namespace + '-signed-prekey-bound')
        kyber, _ = wait(f'signal-{namespace}-kyber-prekey', namespace + '-kyber-prekey-bound')
        assert identity['text'].rstrip('=') == posted[namespace + 'IdentityKey']
        assert signed['text'].rstrip('=') == posted[namespace + 'SignedPreKey']['publicKey']
        record = posted[namespace + 'PqLastResortPreKey']
        public_key = record['publicKey'] + '=' * (-len(record['publicKey']) % 4)
        signature = record['signature'] + '=' * (-len(record['signature']) % 4)
        fingerprint = hashlib.sha256(f"{record['keyId']}:{public_key}:{signature}".encode()).digest()
        assert base64.b64decode(kyber['text'], validate=True) == fingerprint
    report['checks']['serverPublicBundlesMatchColdRestoredDeviceKeys'] = True
    return aci['text']


def main(argv=None, *, shared_store=None, android_recipient=None, reply_from_android=None,
         file_reply=False, verify_attachment_cache=False, return_attachment=None, attachment_fixture=None,
         preview_image=False, preview_audio=False, frozen_sender=None, held_device_leases=None,
         verify_android_conversation=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--signed-prekeys', action='store_true')
    parser.add_argument('--kyber-prekeys', action='store_true')
    parser.add_argument('--registration-project', type=Path)
    parser.add_argument('--registration-port', type=int, default=18783)
    parser.add_argument('--one-time-prekeys', action='store_true')
    parser.add_argument('--upload-prekeys', action='store_true')
    parser.add_argument('--refill-prekeys', action='store_true')
    parser.add_argument('--claim-prekeys', action='store_true')
    parser.add_argument('--outgoing-session', action='store_true')
    parser.add_argument('--independent-recipient', action='store_true')
    parser.add_argument('--encrypted-outbox', action='store_true')
    parser.add_argument('--last-resort-recipient', action='store_true')
    parser.add_argument('--recipient-project', type=Path, help='Isolated second bundle for native message receipt')
    parser.add_argument('--reply-roundtrip', action='store_true', help='Send a reply over the same native session')
    parser.add_argument('--conversation-history', action='store_true', help='Verify actual sent/received history, pin, archive and cold restore in Chats')
    parser.add_argument('--conversation-media', action='store_true', help='Play real Android audio inside the ordinary conversation UI')
    parser.add_argument('--conversation-compose', action='store_true', help='Return the real file through Chats with a caption and cold-restored draft')
    parser.add_argument('--conversation-text', action='store_true', help='Receive the actual Android reply in ordinary Chats, send a same-session text and verify history/pin/archive cold restore')
    parser.add_argument('--deny-recording-permission', action='store_true', help='Exercise actual microphone denial without recording ambient audio')
    parser.add_argument('--expect-server-delivery-receipts', action='store_true', help='Observe the actual Android delivery acknowledgement in ordinary chat and after a cold restart')
    upgrades = parser.add_mutually_exclusive_group()
    upgrades.add_argument('--upgrade-sender-project', type=Path, help='Upgrade the sender with a pending encrypted envelope')
    upgrades.add_argument('--upgrade-refill-project', type=Path, help='Upgrade the isolated app with a pending key refill')
    args = parser.parse_args(argv)
    if args.conversation_text and not (android_recipient and reply_from_android and verify_android_conversation and not file_reply):
        parser.error('--conversation-text requires live Android text-only bidirectional verification')
    if args.conversation_media and not (android_recipient and preview_audio and verify_attachment_cache):
        parser.error('--conversation-media requires the live Android audio/cache integration')
    if args.conversation_compose and not (android_recipient and return_attachment and file_reply):
        parser.error('--conversation-compose requires the live Android return-file integration')
    if args.deny_recording_permission and not args.conversation_compose:
        parser.error('--deny-recording-permission requires --conversation-compose')
    if args.expect_server_delivery_receipts and not args.conversation_compose:
        parser.error('--expect-server-delivery-receipts requires --conversation-compose')
    if args.conversation_history and not args.reply_roundtrip:
        parser.error('--conversation-history requires the real two-client reply roundtrip')
    if args.upload_prekeys and not args.one_time_prekeys:
        parser.error('--upload-prekeys requires --one-time-prekeys')
    if args.refill_prekeys and (not args.upload_prekeys or not args.registration_project or args.claim_prekeys):
        if not (args.upload_prekeys and args.registration_project and args.recipient_project and
                args.encrypted_outbox and not args.last_resort_recipient):
            parser.error('--refill-prekeys requires an isolated uploader or the encrypted two-client recipient flow')
    if args.claim_prekeys and not args.upload_prekeys:
        parser.error('--claim-prekeys requires --upload-prekeys')
    if args.outgoing_session and not args.claim_prekeys:
        parser.error('--outgoing-session requires --claim-prekeys')
    if args.independent_recipient and not (args.outgoing_session and args.registration_project):
        parser.error('--independent-recipient requires --outgoing-session and --registration-project')
    if args.encrypted_outbox and not args.independent_recipient:
        parser.error('--encrypted-outbox requires --independent-recipient')
    if args.last_resort_recipient and not args.independent_recipient:
        parser.error('--last-resort-recipient requires --independent-recipient')
    if args.recipient_project and not args.encrypted_outbox:
        parser.error('--recipient-project requires --encrypted-outbox')
    if args.reply_roundtrip and not args.recipient_project:
        parser.error('--reply-roundtrip requires two independent installed bundles')
    if args.upgrade_sender_project and not args.reply_roundtrip:
        parser.error('--upgrade-sender-project requires the native reply roundtrip')
    if args.upgrade_refill_project and (not args.refill_prekeys or args.recipient_project):
        parser.error('--upgrade-refill-project requires the single-device refill flow')
    if android_recipient and (shared_store is None or not args.outgoing_session or args.independent_recipient):
        parser.error('Live Android recipient requires a shared store and the outgoing-session flow')
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    (out/'executed-script.py').write_bytes(EXECUTED_SOURCE)
    project = args.registration_project.resolve() if args.registration_project else ROOT / 'clients/signal-android/harmony'
    bundle = 'org.thoughtcrime.securesms.harmony.baseline'
    if args.refill_prekeys:
        bundle = json.loads((project / 'AppScope/app.json5').read_text(encoding='utf8'))['app']['bundleName']
        assert bundle == 'org.thoughtcrime.securesms.harmony.refilltest'
    receive_bundle = 'org.thoughtcrime.securesms.harmony.recipient'
    if args.refill_prekeys and args.recipient_project:
        receive_bundle = json.loads((args.recipient_project / 'AppScope/app.json5').read_text(encoding='utf8'))['app']['bundleName']
        assert receive_bundle == 'org.thoughtcrime.securesms.harmony.refillrecipient'
    binary = str(hdc_bin())
    report = {'passed': False, 'platform': 'harmony', 'agentResult': False,
              'feature': 'libsignal-local-identity', 'checks': {},
              'executedScriptSha256':hashlib.sha256(EXECUTED_SOURCE).hexdigest(),
              'ordinaryConversationTextRequested':args.conversation_text}

    def phase(value):
        try:
            (out/'progress.json').write_text(json.dumps(dict(phase=value,
                timeUtc=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()))),encoding='utf8')
        except OSError as error:report['progressWriteWarning']=type(error).__name__

    def command(*argv):
        result = subprocess.run([binary, '-t', args.serial, *argv], capture_output=True,
                                encoding='utf8', errors='replace', timeout=90)
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        if argv[:3] == ('shell', 'aa', 'start'):
            report.setdefault('launchResults', []).append({'success': 'start ability successfully.' in result.stdout.lower(),
                                                           'output': result.stdout.strip()})
            assert 'start ability successfully.' in result.stdout.lower(), 'Harmony ability did not launch'
        return result.stdout

    def installed_bundles():
        lines=[line.strip() for line in command('shell','bm','dump','-a').splitlines() if line.strip()]
        assert lines and re.fullmatch(r'ID: \d+:',lines[0]),'Bundle Manager must return its full installation list'
        packages=set()
        for line in lines:
            if re.fullmatch(r'ID: \d+:',line):continue
            assert re.fullmatch(r'[A-Za-z0-9_]+(?:\.[A-Za-z0-9_-]+)+',line),'Unexpected Bundle Manager list row'
            packages.add(line)
        assert 'com.ohos.permissionmanager' in packages,'Missing independent system-package anchor'
        return packages

    def cleanup_owned_bundle(name,prefix=''):
        try:command('shell','aa','force-stop',name)
        except Exception as error:report[prefix+'ForceStopCleanupError']=type(error).__name__
        # An earlier package query/force-stop failure must not skip uninstall.
        try:command('uninstall',name)
        except Exception as error:report[prefix+'UninstallResponseError']=type(error).__name__
        try:
            absent=name not in installed_bundles()
            report['recipientAbsenceVerified' if prefix else 'absenceVerified']=absent
            report['recipientUninstalled' if prefix else 'uninstalled']=absent
            assert absent,'The owned test package remains installed'
        except Exception as error:report['recipientCleanupError' if prefix else 'cleanupError']=str(error)

    def upgrade_before_retry():
        upgrade = args.upgrade_sender_project or args.upgrade_refill_project
        if upgrade is None:
            raise AssertionError('Missing Signal upgrade project')
        replacement = upgrade.resolve()
        profile = json.loads((replacement / 'AppScope/app.json5').read_text(encoding='utf8'))
        assert profile['app']['bundleName'] == bundle, 'The upgrade must preserve the installed app identity'
        receipt, artifact, replacement_hap = frozen_projects[replacement]
        assert artifact['sha256'] != report['artifact']['sha256'], 'The upgrade must install a different build'
        assert hashlib.sha256(replacement_hap.read_bytes()).hexdigest() == artifact['sha256']
        command('shell', 'aa', 'force-stop', bundle)
        command('install', '-r', str(replacement_hap))
        label = 'refill' if args.upgrade_refill_project else 'sender'
        report[label + 'UpgradeArtifact'] = artifact
        (out / (label + '-upgrade-build-receipt.json')).write_text(json.dumps(receipt, indent=2), encoding='utf8')

    def nodes(node):
        yield node.get('attributes', {})
        for child in node.get('children', []):
            yield from nodes(child)

    def wait(control, label, *, picker_labels=(), timeout=60, predicate=None):
        phase('waiting-'+label)
        if timeout == 60 and control in ('signal-registration-open', 'signal-one-time-count'):
            timeout = 180
        deadline = time.monotonic() + timeout
        raw = ''
        while time.monotonic() < deadline:
            result = command('shell', 'uitest', 'dumpLayout')
            path = re.search(r'/data/\S+\.json', result)
            if not path:
                raise AssertionError('No UI hierarchy file')
            try:
                raw = command('shell', 'cat', path.group())
            finally:
                command('shell', 'rm', '-f', path.group())
            layout = json.loads(raw)
            rows = list(nodes(layout))
            error = next((row['text'] for row in rows if row.get('id') == 'signal-identity-error'), '')
            if control.startswith('signal-chat'):
                error = error or next((row.get('text','') for row in rows if row.get('id') == 'signal-chats-error'), '')
            if control.startswith('signal-chat-attachment-'):
                error = error or next((row.get('text','') for row in rows if
                  row.get('id','').startswith('signal-chat-attachment-') and row.get('id','').endswith('-error')), '')
            if args.one_time_prekeys and control.startswith(('signal-one-time', 'signal-outgoing-session', 'signal-outbox-',
                                                             'signal-inbox-', 'signal-attachment-', 'signal-audio-')):
                error = error or next((row['text'] for row in rows if row.get('id') == 'signal-registration-error'), '')
            if error:
                (out / (label + '-error.json')).write_text(raw, encoding='utf8')
                raise AssertionError(error)
            candidates = system_picker_rows(layout) if picker_labels else rows
            match = next((row for row in candidates if (row.get('id') == control if not picker_labels else row.get('text') in picker_labels)
                          and row.get('visible') == 'true'
                          and row.get('enabled') != 'false'), None)
            if match and (predicate is None or predicate(match,rows)):
                (out / (label + '.json')).write_text(raw, encoding='utf8')
                return match, rows
            if args.encrypted_outbox or android_recipient or args.refill_prekeys:
                target = next((row for row in rows if row.get('id') == control), None)
                scroll = next((row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true'), None)
                if control.startswith('signal-chat-attachment-'):
                    scroll = next((row for row in rows if row.get('id') == 'signal-chat-messages' and row.get('visible') == 'true'), scroll)
                prefixes = ('signal-outbox-', 'signal-outgoing-session', 'signal-inbox-', 'signal-attachment-', 'signal-audio-',
                            'signal-prekey-', 'signal-one-time-refill', 'signal-chat-attachment-')
                at_top = control == 'signal-registration-back'
                if scroll and (target or at_top or control.startswith(prefixes)):
                    left, top, right, bottom = map(int, re.findall(r'\d+', scroll['bounds']))
                    original = re.findall(r'-?\d+', target.get('origBounds', '')) if target else []
                    downward = int(original[1]) >= top if len(original) >= 4 else not at_top
                    x = str((left + right) // 2)
                    start, end = (bottom - 100, top + 100) if downward else (top + 100, bottom - 100)
                    command('shell', 'uitest', 'uiInput', 'swipe', x, str(start), x, str(end), '450')
            time.sleep(1)
        if raw:
            (out / (label + '-timeout.json')).write_text(raw, encoding='utf8')
        raise AssertionError('Timed out waiting for ' + control)

    def tap_picker_row(row):
        left, top, right, bottom = map(int, re.findall(r'\d+', row['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((left + right) // 2), str((top + bottom) // 2))

    def select_saved_document(name):
        browse, _ = wait('file-picker-browse', 'browse-for-saved-document', picker_labels=('浏览', 'Browse'), timeout=20)
        tap_picker_row(browse)
        level, _ = wait('file-picker-location', 'find-download-location',
                        picker_labels=(name, 'Download', 'Downloads', '下载', '我的手机', 'My phone', 'Internal storage'), timeout=25)
        if level['text'] in ('我的手机', 'My phone', 'Internal storage'):
            tap_picker_row(level)
            level, _ = wait('file-picker-downloads', 'open-system-downloads',
                            picker_labels=(name, 'Download', 'Downloads', '下载'), timeout=25)
        if level['text'] != name:
            tap_picker_row(level)
            level, _ = wait(name, 'choose-the-saved-document', picker_labels=(name,), timeout=35)
        assert level['text'] == name
        tap_picker_row(level)
        # Some system picker versions require Done even in single-file mode.
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            result = command('shell', 'uitest', 'dumpLayout')
            path = re.search(r'/data/\S+\.json', result)
            if not path:
                raise AssertionError('No UI hierarchy after native file selection')
            raw = command('shell', 'cat', path.group())
            picker_rows = system_picker_rows(json.loads(raw))
            if not picker_rows:
                return
            done = next((row for row in picker_rows if row.get('text') in ('完成', 'Done')
                         and row.get('visible') == 'true' and row.get('enabled') != 'false'), None)
            if done:
                (out / 'native-file-selection-confirm.json').write_text(raw, encoding='utf8')
                tap_picker_row(done)
                return
            time.sleep(0.5)
        raise AssertionError('The native file picker did not finish selecting the document')

    def fixture_exists(path):
        output = command('shell', 'ls', '-l', path).strip()
        if 'No such file or directory' in output:
            return False
        if not output.endswith(' ' + path):
            raise AssertionError(f'Could not stat the exact native Download fixture: {output}')
        return True

    def save_received_document(name, target, label, expected_digest):
        assert not fixture_exists(target), 'The Harmony attachment test filename is already in use'
        wait('signal-attachment-save-0', label + '-ready')
        action = tap_control(binary, args.serial, 'signal-attachment-save-0', label, out / (label + '-input.json'))
        assert action['performed'], action
        confirm, picker = wait('dialog_confirm', label + '-confirm', timeout=40)
        assert any(row.get('type') == 'TextInput' and row.get('text') == name for row in picker), (
            'The system save picker did not show the expected fixture name')
        tap_picker_row(confirm)
        saved, _ = wait('signal-attachment-status', label + '-saved')
        assert saved['text'] == 'Attachment saved'
        assert fixture_exists(target), 'The system picker did not create the expected file in Download'
        assert command('shell', 'sha256sum', target).split()[0] == expected_digest

    # Validate and freeze every package before taking the scarce device lease.
    # Never wait for a build while preventing other projects from using the UI.
    frozen_projects = {}
    prepared = [project, args.recipient_project, args.upgrade_sender_project, args.upgrade_refill_project]
    if frozen_sender is not None:
        assert not any(prepared[1:]), 'External freeze supports only the single sender'
        assert Path(frozen_sender['project']).resolve() == project
        receipt = frozen_sender['receipt']
        artifact = frozen_sender['artifact']
        assert receipt['passed'] and artifact == receipt['artifacts'][0]
        source_package = Path(frozen_sender['package'])
        assert source_package.resolve().is_relative_to(ROOT)
        assert hashlib.sha256(source_package.read_bytes()).hexdigest() == artifact['sha256']
        frozen = out/'subject-0.hap'
        shutil.copy2(source_package, frozen)
        assert hashlib.sha256(frozen.read_bytes()).hexdigest() == artifact['sha256']
        frozen_projects[project] = (receipt, artifact, frozen)
        report['frozenBeforeAndroidDeviceLease'] = True
        report['externalReceiptSha256'] = frozen_sender['receiptSha256']
    else:
        with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
            flock(build_lock, LOCK_EX)
            for candidate in prepared:
                if candidate is None or candidate.resolve() in frozen_projects:
                    continue
                candidate = candidate.resolve()
                receipt = json.loads((candidate / '.benchmark-build-receipt.json').read_bytes())
                artifact = receipt['artifacts'][0]
                original = candidate / artifact['path']
                assert hashlib.sha256(original.read_bytes()).hexdigest() == artifact['sha256']
                for source in receipt['sources']:
                    assert hashlib.sha256((candidate/source['path']).read_bytes()).hexdigest() == source['sha256'], source['path']
                frozen = out / ('subject-' + str(len(frozen_projects)) + '.hap')
                shutil.copy2(original, frozen)
                assert hashlib.sha256(frozen.read_bytes()).hexdigest() == artifact['sha256']
                frozen_projects[candidate] = (receipt, artifact, frozen)

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    installed = False
    receiver_installed = False
    server = None
    forwarded = False
    saved_document = None
    document_root = '/storage/media/100/local/files/Docs/Download'
    port = 'tcp:' + str(args.registration_port)
    with (held_device_leases.borrow(lease) if held_device_leases is not None else lease.open('a+')) as lock:
        if held_device_leases is None: flock(lock, LOCK_EX)
        report['deviceReservedBeforeAndroidInstall'] = held_device_leases is not None
        try:
            bundles = installed_bundles()
            if bundle in bundles or (args.recipient_project and receive_bundle in bundles):
                raise RuntimeError('This device already has a Signal baseline installation')
            if args.registration_project:
                assert port not in command('fport', 'ls'), 'Registration port is already forwarded'
                store = shared_store
                if store is None:
                    if args.refill_prekeys:
                        store = LostFirstRefillResponse()
                    else:
                        store = LostFirstMessageResponse() if args.encrypted_outbox else SignalMockStore()
                    binding_path=args.registration_project/'native-source-binding.json'
                    if binding_path.is_file():
                        sdk_tag=json.loads(binding_path.read_text(encoding='utf8')).get('libsignalTag')
                        if sdk_tag in ('v0.102.2','v0.103.0'):
                            store.registration_prekey_id_limit=0x7FFFFFFF
                            report['fixtureRegistrationPrekeyLimitBoundToSdk']=sdk_tag
                server = ThreadingHTTPServer(('127.0.0.1', args.registration_port), make_handler(store))
                threading.Thread(target=server.serve_forever, daemon=True).start()
                command('rport', port, port)
                forwarded = True
                report['feature'] = 'signal-controlled-registration'
                report['controlledService'] = True
            receipt, artifact, hap = frozen_projects[project]
            report['artifact'] = artifact
            (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')
            installed = True
            assert 'install bundle successfully' in command('install', str(hap)).lower(), 'Harmony installation did not succeed'
            if args.recipient_project:
                receiver_receipt, receiver_artifact, receiver_hap = frozen_projects[args.recipient_project.resolve()]
                report['recipientArtifact'] = receiver_artifact
                (out / 'recipient-build-receipt.json').write_text(json.dumps(receiver_receipt, indent=2), encoding='utf8')
                receiver_installed = True
                assert 'install bundle successfully' in command('install', str(receiver_hap)).lower(), 'Harmony recipient installation did not succeed'
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            if args.registration_project:
                recipient = android_recipient
                if args.independent_recipient:
                    recipient_out = out / 'recipient-registration'
                    recipient_out.mkdir()
                    recipient_report = {'checks': {}}
                    registration_bundle = receive_bundle if args.recipient_project else bundle
                    command('shell', 'aa', 'start', '-b', registration_bundle, '-a', 'EntryAbility')
                    recipient = registration_flow(binary, args, recipient_out, command,
                                                  lambda control, label: wait(control, 'recipient-' + label),
                                                  registration_bundle, store, recipient_report, number='+12025550124', claim=False,
                                                  publish=not args.last_resort_recipient)
                    report['recipientRegistrationChecks'] = recipient_report['checks']
                    command('shell', 'aa', 'force-stop', registration_bundle)
                    if not args.recipient_project:
                        command('uninstall', bundle)
                        installed = False
                        assert hashlib.sha256(hap.read_bytes()).hexdigest() == artifact['sha256']
                        command('install', str(hap))
                        installed = True
                    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                sender = registration_flow(binary, args, out, command, wait, bundle, store, report, recipient=recipient,
                                           live_recipient=android_recipient is not None,
                                           upgrade_before_retry=upgrade_before_retry if (
                                               args.upgrade_sender_project or args.upgrade_refill_project) else None)
                if reply_from_android:
                    with store.lock:
                        sender_keys = tuple(len(batch) for batch in store.remaining_keys[(sender, 'aci')])
                    reply_from_android(sender)
                    command('shell', 'aa', 'force-stop', bundle)
                    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                    if args.conversation_text:
                        def conversation_action(control,label,text=None):
                            wait(control,label+'-ready')
                            options={} if text is None else dict(action_type='inputText',text_value=text)
                            action=tap_control(binary,args.serial,control,label,out/(label+'-input.json'),**options)
                            assert action['performed'],action
                        def conversation_open(label,pinned=False):
                            conversation_action('signal-chats-open',label+'-open')
                            conversation_action('signal-chats-refresh',label+'-receive')
                            if pinned:
                                _,list_rows=wait('signal-chats-list',label+'-pinned-list')
                                assert any(row.get('text','').startswith('Pinned · ') for row in list_rows)
                            conversation_action('signal-chats-recipient',label+'-recipient',android_recipient)
                            conversation_action('signal-chats-new',label+'-conversation')
                        conversation_open('ordinary-text-first-receipt')
                    for control in (() if args.conversation_text else ('signal-registration-open', 'signal-inbox-read')):
                        wait(control, 'android-reply-' + control + '-ready')
                        action = tap_control(binary, args.serial, control, 'android-reply-' + control,
                                             out / ('android-reply-' + control + '-input.json'))
                        assert action['performed'], action
                    if file_reply and preview_audio:
                        name = out.parent.name + '.m4a'

                        def check_audio_playback(label):
                            def click(control, step):
                                wait(control,step+'-ready')
                                action=tap_control(binary,args.serial,control,step,out/(step+'-input.json'))
                                assert action['performed'],action

                            def state(expected):
                                deadline=time.monotonic()+35
                                while time.monotonic()<deadline:
                                    row,_=wait('signal-audio-state',label+'-'+expected,timeout=15)
                                    if row['text']==expected:return
                                    time.sleep(.2)
                                raise AssertionError('Audio did not reach '+expected)

                            row,_=wait('signal-attachment-play-0',label+'-audio-ready')
                            assert row['text'] in ('Play '+name,'Play attachment'),row['text']
                            click('signal-attachment-play-0',label+'-play')
                            state('playing')
                            click('signal-audio-toggle',label+'-pause')
                            state('paused')
                            click('signal-audio-seek',label+'-seek-middle')
                            row,_=wait('signal-audio-position',label+'-seek-position')
                            match=re.fullmatch(r'(\d+) / (\d+) s',row['text'])
                            assert match and int(match[2])>=20 and 0.3<=int(match[1])/int(match[2])<=0.7,row['text']
                            click('signal-audio-toggle',label+'-resume')
                            state('playing')
                            click('signal-audio-close',label+'-close')
                            _,rows=wait('signal-attachment-play-0',label+'-closed')
                            assert not any(row.get('id')=='signal-audio-state' for row in rows)
                            click('signal-attachment-waveform-0',label+'-waveform')
                            wait('signal-attachment-waveform',label+'-waveform-visible')

                        check_audio_playback('android-audio-playback')
                        observed_digest=hashlib.sha256(attachment_fixture).hexdigest()
                        report['checks']['harmonyPlayedPausedSoughtAndResumedAuthenticatedAndroidAudio']=True
                        report['checks']['harmonyRenderedAndroidAudioWaveformInMessagePage']=True
                    elif file_reply and preview_image:
                        from io import BytesIO
                        from PIL import Image, ImageChops, ImageStat
                        name = out.parent.name + '.png'

                        def check_image_preview(label):
                            control, _ = wait('signal-attachment-preview-0', label + '-ready')
                            assert control['text'] in ('Preview ' + name, 'Preview attachment'), control['text']
                            action = tap_control(binary, args.serial, 'signal-attachment-preview-0', label,
                                                 out / (label + '-input.json'))
                            assert action['performed'], action
                            row, _ = wait('signal-attachment-preview-image', label + '-visible')
                            left, top, right, bottom = map(int, re.findall(r'\d+', row['bounds']))
                            remote = '/data/local/tmp/ltb-signal-preview-image.png'
                            local = out / (label + '.png')
                            try:
                                command('shell', 'uitest', 'screenCap', '-p', remote)
                                command('file', 'recv', remote, str(local))
                            finally:
                                command('shell', 'rm', '-f', remote)
                            with Image.open(BytesIO(attachment_fixture)) as expected, Image.open(local) as screen:
                                scale = min((right - left) / expected.width, (bottom - top) / expected.height)
                                width, height = round(expected.width * scale), round(expected.height * scale)
                                x = (left + right - width) // 2
                                y = (top + bottom - height) // 2
                                actual = screen.convert('RGB').crop((x, y, x + width, y + height)).resize((32, 24))
                                reference = expected.convert('RGB').resize((32, 24))
                                center = (3, 3, 29, 21)
                                difference = ImageStat.Stat(ImageChops.difference(actual.crop(center), reference.crop(center)))
                                error = sum(difference.mean) / 3
                                assert error < 24, f'Native PNG preview differs from sent fixture: {error:.1f}'
                                report.setdefault('imagePreviewPixelError', {})[label] = error

                        check_image_preview('android-attachment-image-preview')
                        observed_digest = hashlib.sha256(attachment_fixture).hexdigest()
                        report['checks']['harmonyDisplayedAuthenticatedAndroidImage'] = True
                    elif file_reply and attachment_fixture is not None:
                        name = out.parent.name + '.txt'
                        target = document_root + '/' + name
                        assert not fixture_exists(target), 'The Harmony attachment test filename is already in use'
                        saved_document = target
                        observed_digest = hashlib.sha256(attachment_fixture).hexdigest()
                        save_received_document(name, saved_document, 'save-large-received-file', observed_digest)
                        command('shell', 'rm', '-f', saved_document)
                        assert not fixture_exists(saved_document)
                    elif file_reply:
                        preview, _ = wait('signal-attachment-preview-0', 'native-attachment-visible')
                        assert preview['text'] == 'Preview ' + out.parent.name + '.txt'
                        action = tap_control(binary, args.serial, 'signal-attachment-preview-0', 'open-native-attachment',
                                             out / 'open-native-attachment-input.json')
                        assert action['performed'], action
                        preview, _ = wait('signal-attachment-preview-text', 'android-attachment-decrypted-by-harmony')
                        assert preview['text'] == ANDROID_ATTACHMENT_TEXT
                        observed_digest = hashlib.sha256(preview['text'].encode()).hexdigest()
                    else:
                        if args.conversation_text:
                            _,rows=wait('signal-chat-messages','ordinary-text-first-decrypted-reply',
                                predicate=lambda _,rows:{TEST_TEXT,ANDROID_REPLY_TEXT}.issubset({row.get('text','') for row in rows}))
                            assert 'Received' in {row.get('text','') for row in rows}
                        else:
                            plain, _ = wait('signal-inbox-text', 'android-reply-decrypted-by-harmony')
                            assert plain['text'] == ANDROID_REPLY_TEXT
                    with store.lock:
                        assert not store.inbox.get(sender)
                        replies = [value for (source, target, _), value in store.received_envelopes.items()
                                   if source == android_recipient and target == sender]
                        expected = ANDROID_ATTACHMENT_TEXT if file_reply else ANDROID_REPLY_TEXT
                        assert any(message['type'] == 1 and expected.encode() not in base64.b64decode(message['content'])
                                   for envelope in replies for message in envelope['messages'])
                        assert tuple(len(batch) for batch in store.remaining_keys[(sender, 'aci')]) == sender_keys
                        if file_reply:
                            assert sum(store.attachment_downloads.values()) == 1
                            key, = store.attachment_downloads
                            download = store.attachment_uploads[key]
                            report['attachmentTransfer'] = {
                                'ciphertextSha256': hashlib.sha256(download.data).hexdigest(),
                                'ciphertextBytes': len(download.data),
                                ('expectedPlaintextSha256' if preview_image or preview_audio else 'observedPlaintextSha256'): observed_digest,
                            }
                    if file_reply:
                        report['checks']['harmonyFetchedAndAuthenticatedAndroidAttachment'] = True
                    else:
                        report['checks']['harmonyDecryptedAndAcknowledgedAndroidReplyAfterRestart'] = True
                    report['checks']['androidUsedExistingHarmonySessionWithoutNewPrekeys'] = True
                    command('shell', 'aa', 'force-stop', bundle)
                    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                    wait('signal-registration-open', 'android-reply-cold-home')
                    action = tap_control(binary, args.serial, 'signal-registration-open', 'android-reply-restore-inbox',
                                         out / 'android-reply-restore-inbox-input.json')
                    assert action['performed'], action
                    if file_reply:
                        control = 'signal-attachment-play-0' if preview_audio else 'signal-attachment-preview-0' if attachment_fixture is None or preview_image else 'signal-attachment-save-0'
                        restored, _ = wait(control, 'android-attachment-pointer-restored-from-local-storage')
                        verb = 'Play' if preview_audio else 'Preview' if attachment_fixture is None or preview_image else 'Save'
                        expected_label = verb + ' ' + out.parent.name + ('.m4a' if preview_audio else '.png' if preview_image else '.txt')
                        valid_labels = (expected_label, verb+' attachment') if preview_image or preview_audio else (expected_label,)
                        assert restored['text'] in valid_labels, restored['text']
                        report['checks']['harmonyRestoredAndroidAttachmentPointerFromEncryptedStorage'] = True
                        if verify_attachment_cache and preview_audio:
                            check_audio_playback('android-audio-cold-cache')
                            with store.lock:
                                assert sum(store.attachment_downloads.values())==1
                            report['checks']['harmonyPlayedAudioAndRenderedWaveformFromEncryptedCacheAfterRestart']=True
                        elif verify_attachment_cache and preview_image:
                            check_image_preview('android-attachment-image-cold-cache')
                            with store.lock:
                                assert sum(store.attachment_downloads.values()) == 1
                            report['checks']['harmonyReopenedAttachmentFromEncryptedCacheWithoutRedownload'] = True
                        elif verify_attachment_cache and attachment_fixture is None:
                            action = tap_control(binary, args.serial, 'signal-attachment-preview-0', 'open-cached-attachment',
                                                 out / 'open-cached-attachment-input.json')
                            assert action['performed'], action
                            restored, _ = wait('signal-attachment-preview-text', 'android-attachment-preview-from-encrypted-cache')
                            assert restored['text'] == ANDROID_ATTACHMENT_TEXT
                            with store.lock:
                                assert sum(store.attachment_downloads.values()) == 1
                            report['checks']['harmonyReopenedAttachmentFromEncryptedCacheWithoutRedownload'] = True
                        if return_attachment:
                            name = out.parent.name + '.txt'
                            target = document_root + '/' + name
                            assert not fixture_exists(target), 'The Harmony attachment test filename is already in use'
                            saved_document = target
                            save_received_document(name, saved_document, 'save-received-attachment', observed_digest)
                            report['checks']['harmonySystemSaveConfirmed'] = True
                            report['attachmentTransfer']['savedFileSha256'] = observed_digest
                            report['checks']['harmonySystemSavePreservedOriginalBytes'] = True
                            if verify_attachment_cache and attachment_fixture is not None:
                                with store.lock:
                                    assert sum(store.attachment_downloads.values()) == 1
                                report['checks']['harmonyReopenedAttachmentFromEncryptedCacheWithoutRedownload'] = True
                            if args.conversation_compose:
                                def compose_act(control, label, value=None):
                                    wait(control,label+'-ready')
                                    options={} if value is None else {'action_type':'inputText','text_value':value}
                                    if control == 'signal-chat-compose' and value is not None:
                                        options.update(replace_text=True, hide_keyboard=True)
                                    action=tap_control(binary,args.serial,control,label,out/(label+'-input.json'),**options)
                                    assert action['performed'],action
                                def compose_open(label):
                                    compose_act('signal-chats-open',label+'-chats')
                                    compose_act('signal-chats-recipient',label+'-recipient',android_recipient)
                                    compose_act('signal-chats-new',label+'-conversation')
                                command('shell','aa','force-stop',bundle)
                                command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                                compose_open('ordinary-file')
                                compose_act('signal-chat-attach','ordinary-file-picker')
                                select_saved_document(name)
                                selected_file,_=wait('signal-chat-pending-file','ordinary-file-staged')
                                assert selected_file['text']==name
                                command('shell','aa','force-stop',bundle)
                                command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                                compose_open('ordinary-file-cold')
                                restored_file,_=wait('signal-chat-pending-file','ordinary-file-staged-cold')
                                assert restored_file['text']==name
                                report['checks']['ordinaryConversationEncryptedFileDraftColdRestored']=True
                                compose_act('signal-chat-compose','ordinary-file-caption',ORDINARY_FILE_CAPTION)
                                compose_act('signal-chat-send','ordinary-file-send')
                                deadline=time.monotonic()+90
                                while time.monotonic()<deadline:
                                    _,compose_rows=wait('signal-chat-messages','ordinary-file-sent-history')
                                    if any(row.get('text')==ORDINARY_FILE_CAPTION for row in compose_rows):break
                                    time.sleep(1)
                                else: raise AssertionError('Ordinary sent file caption did not appear')
                                assert not any(row.get('id')=='signal-chat-pending-file' for row in compose_rows)
                                report['checks']['ordinaryConversationSentNativeFileAndCaption']=True
                                if args.deny_recording_permission:
                                    compose_act('signal-chat-record','ordinary-voice-request-permission')
                                    deadline=time.monotonic()+45
                                    while time.monotonic()<deadline:
                                        result=command('shell','uitest','dumpLayout')
                                        path=re.search(r'/data/\S+\.json',result)
                                        if not path: raise AssertionError('No microphone permission hierarchy')
                                        raw=command('shell','cat',path.group())
                                        permission_rows=list(nodes(json.loads(raw)))
                                        permission_owner=any('permission' in row.get('bundleName','').lower()
                                                             for row in permission_rows)
                                        choices=[row for row in permission_rows if row.get('text') in
                                                 ('不允许','拒绝','禁止','Don’t allow',"Don't allow",'Deny')
                                                 and row.get('visible')=='true' and row.get('enabled')!='false']
                                        if permission_owner and len(choices)==1:
                                            (out/'ordinary-voice-native-permission-denial.json').write_text(raw,encoding='utf8')
                                            tap_picker_row(choices[0]);break
                                        time.sleep(0.5)
                                    else: raise AssertionError('No uniquely owned native microphone denial button')
                                    error,voice_rows=wait('signal-chats-error','ordinary-voice-denied-error')
                                    assert 'permission' in error['text'].lower() or 'cancelled' in error['text'].lower()
                                    wait('signal-chat-record','ordinary-voice-denied-no-recording')
                                    assert not any(row.get('id')=='signal-chat-pending-file' for row in voice_rows)
                                    report['checks']['nativeMicrophoneDeniedWithoutRecordingOrDraft']=True
                            else:
                                for control, label, value in (
                                    ('signal-prekey-recipient', 'return-document-recipient', android_recipient),
                                    ('signal-prekey-claim', 'open-return-session', None),
                                    ('signal-outbox-file', 'choose-native-return-file', None),
                                ):
                                    wait(control, label + '-ready')
                                    options = {'action_type': 'inputText', 'text_value': value} if value is not None else {}
                                    action = tap_control(binary, args.serial, control, label, out / (label + '-input.json'), **options)
                                    assert action['performed'], action
                                select_saved_document(name)
                                sent, _ = wait('signal-outbox-result', 'harmony-native-attachment-sent')
                                assert sent['text'] == 'Encrypted file sent'
                                report['checks']['harmonyReturnedFileThroughNativePicker'] = True
                            return_attachment(name, sender)
                            if args.expect_server_delivery_receipts:
                                with store.lock:
                                    timestamp=max(key[2] for key in store.received_envelopes if key[:2]==(sender,android_recipient))
                                    receipts=[row for row in store.messages.values() if row.get('type')==5 and
                                        row.get('sourceUuid')==android_recipient and row.get('destinationUuid')==sender and
                                        row.get('timestamp')==timestamp]
                                    assert len(receipts)==1, 'No unique actual recipient delivery receipt'
                                compose_act('signal-chats-refresh','ordinary-file-receipt-refresh')
                                identifier='signal-chat-message-status-out:'+android_recipient+':'+str(timestamp)
                                status,_=wait(identifier,'ordinary-file-delivery-status')
                                assert status['text'] in ('Delivered','Read'),status
                                report['checks']['ordinaryConversationActualDeliveryReceipt']=True
                                report['ordinaryReadReceiptObserved']=status['text']=='Read'
                                command('shell','aa','force-stop',bundle)
                                command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                                compose_open('ordinary-receipt-cold')
                                cold,_=wait(identifier,'ordinary-file-delivery-status-cold')
                                assert cold['text']==status['text']
                                report['checks']['ordinaryConversationDeliveryReceiptColdRestored']=True
                    else:
                        if args.conversation_text:
                            conversation_action('signal-registration-back','ordinary-text-leave-cold-registration')
                            conversation_open('ordinary-text')
                            _,history_rows=wait('signal-chat-messages','ordinary-text-decrypted-android-reply')
                            texts={row.get('text','') for row in history_rows}
                            assert TEST_TEXT in texts and ANDROID_REPLY_TEXT in texts,'Ordinary Chats must retain both actual texts'
                            outgoing_statuses=[row.get('text') for row in history_rows
                                if row.get('id','').startswith('signal-chat-message-status-out:')]
                            assert outgoing_statuses and all(status in ('Sent','Delivered','Read') for status in outgoing_statuses), \
                                'Actual outgoing message must have reached a sent-or-later state'
                            assert 'Received' in texts,'The actual Android reply must remain an incoming message'
                            report['ordinaryConversationOutgoingStatesBeforeCompose']=outgoing_statuses
                            with store.lock:
                                assert not store.inbox.get(sender),'Ordinary Chats must acknowledge actual decrypted reply'
                                before_frames=set(store.received_envelopes)
                                before_keys={owner:tuple(len(batch) for batch in store.remaining_keys[(owner,'aci')])
                                             for owner in (sender,android_recipient)}
                                packets=[dict(timestamp=key[2],types=[message['type'] for message in value['messages']],
                                    ciphertextSha256=[hashlib.sha256(base64.b64decode(message['content'],validate=True)).hexdigest()
                                        for message in value['messages']])
                                    for key,value in store.received_envelopes.items() if key[:2]==(android_recipient,sender)]
                                assert packets and all(kind in (1,3) for packet in packets for kind in packet['types']), \
                                    'Peer packets must remain original Android encrypted messages'
                                if 'Read' in outgoing_statuses:
                                    assert len(packets)>=2,'Read needs peer traffic beyond the one original Android text reply'
                                report['ordinaryConversationOriginalAndroidPackets']=packets
                            report['checks']['ordinaryConversationDecryptedAndAcknowledgedAndroidReply']=True
                            conversation_action('signal-chat-compose','ordinary-text-compose',ORDINARY_TEXT)
                            conversation_action('signal-chat-send','ordinary-text-send')
                            def ordinary_sent(_,rows):
                                return any(row.get('text')==ORDINARY_TEXT and
                                    row.get('id','').startswith('signal-chat-message-out:') and
                                    any(status.get('id')==row['id'].replace('signal-chat-message-','signal-chat-message-status-',1)
                                        and status.get('text') in ('Sent','Delivered','Read') for status in rows) for row in rows)
                            _,history_rows=wait('signal-chat-messages','ordinary-text-committed-history',
                                predicate=ordinary_sent)
                            texts={row.get('text','') for row in history_rows}
                            assert ORDINARY_TEXT in texts,'The new ordinary text must appear in its actual thread'
                            with store.lock:
                                frames=[value for key,value in store.received_envelopes.items()
                                        if key not in before_frames and key[:2]==(sender,android_recipient)]
                                assert len(frames)==1 and len(frames[0]['messages'])==1
                                encrypted=frames[0]['messages'][0]
                                assert encrypted['type']==1 and ORDINARY_TEXT.encode() not in base64.b64decode(encrypted['content'],validate=True)
                                assert before_keys=={owner:tuple(len(batch) for batch in store.remaining_keys[(owner,'aci')])
                                                     for owner in (sender,android_recipient)}
                                timestamp=frames[0]['timestamp']
                            status_id='signal-chat-message-status-out:'+android_recipient+':'+str(timestamp)
                            status,_=wait(status_id,'ordinary-text-own-send-ack',
                                predicate=lambda row,_:row.get('text') in ('Sent','Delivered','Read'))
                            report['ordinaryConversationNewTextState']=status['text']
                            verify_android_conversation(sender)
                            report['checks']['ordinaryConversationTextEncryptedAndDecryptedByOriginalAndroid']=True
                            conversation_action('signal-chat-pin','ordinary-text-pin')
                            conversation_action('signal-chats-back','ordinary-text-to-list')
                            _,history_rows=wait('signal-chats-list','ordinary-text-pinned-list')
                            assert any(row.get('text','').startswith('Pinned · ') for row in history_rows)
                            command('shell','aa','force-stop',bundle)
                            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                            conversation_open('ordinary-text-cold',pinned=True)
                            _,history_rows=wait('signal-chat-messages','ordinary-text-cold-history')
                            texts={row.get('text','') for row in history_rows}
                            assert {TEST_TEXT,ANDROID_REPLY_TEXT,ORDINARY_TEXT}.issubset(texts)
                            report['checks']['ordinaryConversationBidirectionalTextHistoryColdRestored']=True
                            conversation_action('signal-chat-archive','ordinary-text-archive')
                            wait('signal-chats-empty','ordinary-text-archived-out-of-main')
                            conversation_action('signal-chats-archived','ordinary-text-show-archive')
                            _,history_rows=wait('signal-chats-list','ordinary-text-archived-list')
                            assert any(android_recipient in row.get('text','') for row in history_rows)
                            report['checks']['ordinaryConversationPinArchiveScope']=True
                        else:
                            restored, _ = wait('signal-inbox-text', 'android-reply-restored-from-local-storage')
                            assert restored['text'] == ANDROID_REPLY_TEXT
                            report['checks']['harmonyRestoredAndroidReplyFromEncryptedStorage'] = True
                if args.recipient_project:
                    command('shell', 'aa', 'force-stop', bundle)
                    command('shell', 'aa', 'start', '-b', receive_bundle, '-a', 'EntryAbility')
                    for control in ('signal-registration-open', 'signal-inbox-read'):
                        wait(control, 'receiver-' + control + '-ready')
                        result = tap_control(binary, args.serial, control, 'receiver-' + control,
                                             out / ('receiver-' + control + '-input.json'))
                        assert result['performed'], result
                    received, _ = wait('signal-inbox-text', 'recipient-authenticated-plaintext')
                    assert received['text'] == TEST_TEXT
                    with store.lock:
                        assert not store.inbox.get(recipient)
                        if args.refill_prekeys:
                            refill_ids = {row['keyId'] for row in store.refill_attempts[0]['preKeys']}
                            claims = [key_id for target, key_id in store.claimed_ec if target == recipient]
                            assert len(claims) == 1 and claims[0] in refill_ids
                            report['checks']['recipientDecryptedUsingRefilledEcPreKey'] = True
                    report['checks']['independentRecipientDecryptedAndAcknowledgedCiphertext'] = True
                    command('shell', 'aa', 'force-stop', receive_bundle)
                    command('shell', 'aa', 'start', '-b', receive_bundle, '-a', 'EntryAbility')
                    wait('signal-registration-open', 'receiver-cold-home')
                    result = tap_control(binary, args.serial, 'signal-registration-open', 'receiver-cold-restore',
                                         out / 'receiver-cold-restore-input.json')
                    assert result['performed'], result
                    restored, _ = wait('signal-inbox-text', 'restored-recipient-plaintext')
                    assert restored['text'] == TEST_TEXT
                    report['checks']['recipientInboxRestoredAfterColdRestart'] = True
                    if args.reply_roundtrip:
                        with store.lock:
                            sender_counts = tuple(len(batch) for batch in store.remaining_keys[(sender, 'aci')])

                        def act_reply(control, label, text=None):
                            wait(control, label + '-ready')
                            options = {} if text is None else {'action_type': 'inputText', 'text_value': text}
                            result = tap_control(binary, args.serial, control, label, out / (label + '-input.json'), **options)
                            assert result['performed'], result

                        act_reply('signal-prekey-recipient', 'reply-use-existing-sender', sender)
                        act_reply('signal-prekey-claim', 'reply-open-shared-session')
                        session, _ = wait('signal-outgoing-session-result', 'reply-restored-shared-session')
                        assert session['text'] == 'Restored 1 encrypted Signal device session'
                        act_reply('signal-outbox-text', 'reply-enter-test-only-text', REPLY_TEXT)
                        act_reply('signal-outbox-send', 'reply-submit-encrypted-text')
                        reply_status, _ = wait('signal-outbox-result', 'reply-committed')
                        assert reply_status['text'] == 'Encrypted test message sent'
                        with store.lock:
                            assert tuple(len(batch) for batch in store.remaining_keys[(sender, 'aci')]) == sender_counts
                            replies = [value for (source, target, _), value in store.received_envelopes.items()
                                       if source == recipient and target == sender]
                            assert len(replies) == 1 and len(replies[0]['messages']) == 1
                            message = replies[0]['messages'][0]
                            assert message['type'] == 1 and REPLY_TEXT.encode() not in base64.b64decode(message['content'])
                        report['checks']['recipientRepliedOnSameRatchetWithoutNewPreKeys'] = True
                        command('shell', 'aa', 'force-stop', receive_bundle)
                        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                        act_reply('signal-registration-open', 'original-sender-open-account')
                        act_reply('signal-inbox-read', 'original-sender-read-reply')
                        reply, _ = wait('signal-inbox-text', 'original-sender-decrypted-reply')
                        assert reply['text'] == REPLY_TEXT
                        with store.lock:
                            assert not store.inbox.get(sender)
                        report['checks']['originalSenderDecryptedAndAcknowledgedReplyAfterRestart'] = True
                        if args.conversation_history:
                            act_reply('signal-registration-back', 'history-leave-registration')
                            act_reply('signal-chats-open', 'history-open-chats')
                            act_reply('signal-chats-recipient', 'history-select-known-recipient', recipient)
                            act_reply('signal-chats-new', 'history-open-conversation')
                            _, history_rows = wait('signal-chat-messages', 'history-sent-and-received')
                            texts = {row.get('text', '') for row in history_rows}
                            assert TEST_TEXT in texts and REPLY_TEXT in texts, 'Real encrypted sent/received history is incomplete'
                            assert 'Sent' in texts and 'Received' in texts
                            act_reply('signal-chat-pin', 'history-pin')
                            act_reply('signal-chats-back', 'history-return-to-list')
                            _, history_rows = wait('signal-chats-list', 'history-pinned-list')
                            assert any(row.get('text', '').startswith('Pinned · ') for row in history_rows)
                            command('shell', 'aa', 'force-stop', bundle)
                            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                            act_reply('signal-chats-open', 'history-cold-open')
                            _, history_rows = wait('signal-chats-list', 'history-cold-pinned-list')
                            assert any(row.get('text', '').startswith('Pinned · ') for row in history_rows)
                            act_reply('signal-chats-recipient', 'history-cold-select-recipient', recipient)
                            act_reply('signal-chats-new', 'history-cold-open-conversation')
                            _, history_rows = wait('signal-chat-messages', 'history-cold-messages')
                            texts = {row.get('text', '') for row in history_rows}
                            assert TEST_TEXT in texts and REPLY_TEXT in texts
                            act_reply('signal-chat-archive', 'history-archive')
                            wait('signal-chats-empty', 'history-archived-out-of-main-list')
                            act_reply('signal-chats-archived', 'history-show-archived')
                            _, history_rows = wait('signal-chats-list', 'history-archived-list')
                            assert any(recipient in row.get('text', '') for row in history_rows)
                            report['checks']['realConversationSentReceivedHistoryAndColdRestore'] = True
                            report['checks']['conversationPinArchiveAndScopePersisted'] = True
                if args.conversation_media:
                    def media_action(control, label, text=None):
                        wait(control,label+'-ready')
                        options = {} if text is None else {'action_type':'inputText','text_value':text}
                        action=tap_control(binary,args.serial,control,label,out/(label+'-input.json'),**options)
                        assert action['performed'],action

                    def open_media_chat(label):
                        media_action('signal-chats-open',label+'-open-chats')
                        media_action('signal-chats-recipient',label+'-recipient',android_recipient)
                        media_action('signal-chats-new',label+'-open-conversation')
                        deadline=time.monotonic()+45
                        while time.monotonic()<deadline:
                            _,rows=wait('signal-chat-messages',label+'-message-list')
                            matches=[row['id'] for row in rows if row.get('id','').startswith('signal-chat-attachment-')
                                     and row.get('id','').endswith('-play')]
                            if len(matches)==1:return matches[0][:-len('-play')]
                            assert len(matches)<=1,'The one-audio fixture produced multiple players'
                            parent=next((row for row in rows if row.get('id')=='signal-chat-messages'),None)
                            if parent:
                                left,top,right,bottom=map(int,re.findall(r'\d+',parent['bounds']))
                                command('shell','uitest','uiInput','swipe',str((left+right)//2),str(bottom-80),
                                        str((left+right)//2),str(top+80),'450')
                        raise AssertionError('The received audio was missing from the conversation')

                    def media_state(prefix, expected, label):
                        deadline=time.monotonic()+40
                        while time.monotonic()<deadline:
                            row,_=wait(prefix+'-state',label,timeout=15)
                            if row['text']==expected:return
                            time.sleep(.2)
                        raise AssertionError('Conversation player did not reach '+expected)

                    def exercise_media(prefix,label):
                        media_action(prefix+'-play',label+'-play')
                        media_state(prefix,'Playing',label+'-playing')
                        wait(prefix+'-waveform',label+'-waveform')
                        media_action('signal-chats-refresh',label+'-refresh-without-interruption')
                        wait('signal-chats-refresh',label+'-refresh-completed')
                        media_state(prefix,'Playing',label+'-still-playing-after-refresh')
                        media_action(prefix+'-toggle',label+'-pause')
                        media_state(prefix,'Paused',label+'-paused')
                        media_action(prefix+'-seek',label+'-seek')
                        row,_=wait(prefix+'-position',label+'-position')
                        match=re.fullmatch(r'(\d+) / (\d+) s',row['text'])
                        assert match and int(match[2])>=20 and .3<=int(match[1])/int(match[2])<=.7,row['text']
                        media_action(prefix+'-toggle',label+'-resume')
                        media_state(prefix,'Playing',label+'-resumed')
                        media_action(prefix+'-close',label+'-stop')
                        media_state(prefix,'Audio ready',label+'-stopped')

                    media_action('signal-registration-back','media-leave-registration')
                    prefix=open_media_chat('media')
                    exercise_media(prefix,'media')
                    command('shell','aa','force-stop',bundle)
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                    prefix=open_media_chat('media-cold')
                    exercise_media(prefix,'media-cold')
                    with store.lock: assert sum(store.attachment_downloads.values())==1
                    report['checks']['ordinaryConversationAuthenticatedAudioWaveformPlaybackSeek'] = True
                    report['checks']['ordinaryConversationAudioColdCiphertextCacheNoRedownload'] = True
                report['passed'] = True
            else:
                run_local_identity(binary, args, out, command, wait, bundle, report)
        except Exception as error:
            report['error'] = str(error)
            report['errorType']=type(error).__name__
            if installed:
                try:
                    # Keep raw platform logs private: SDK errors may contain
                    # registration metadata. Public evidence contains a digest.
                    private = ROOT/'work/signal-device-diagnostics'/out.name
                    private.mkdir(parents=True, exist_ok=True)
                    trace=private/'runner-failure-traceback.txt'
                    trace.write_text(traceback.format_exc(),encoding='utf8')
                    report['privateRunnerTracebackSha256']=hashlib.sha256(trace.read_bytes()).hexdigest()
                    log = command('shell', 'hilog', '-x', '-z', '100', '-L', 'E,F', '-e', re.escape(bundle))
                    target = private/'harmony-own-failure.log'
                    target.write_text(log, encoding='utf8')
                    report['privateFailureLogSha256'] = hashlib.sha256(target.read_bytes()).hexdigest()
                    report['failureProcessPresent'] = bool(command('shell', 'pidof', bundle).strip())
                except Exception as diagnostic_error:
                    report['failureDiagnosticError'] = str(diagnostic_error)
        finally:
            phase('cleaning-owned-packages-and-resources')
            if saved_document:
                try:
                    if fixture_exists(saved_document):
                        command('shell', 'rm', '-f', saved_document)
                    report['savedFixtureCleaned'] = not fixture_exists(saved_document)
                    if not report['savedFixtureCleaned']:
                        raise AssertionError('The generated native attachment was not removed')
                except Exception as error:
                    report['savedFixtureCleanupError'] = str(error)
            if installed:cleanup_owned_bundle(bundle)
            if receiver_installed:
                cleanup_owned_bundle(receive_bundle,'recipient')
            try:
                if forwarded:
                    command('fport', 'rm', port, port)
                    report['ownedPortMappingAbsent']=port not in command('fport','ls').split()
                    assert report['ownedPortMappingAbsent'],'Owned mapping remains after removal'
            except Exception as error:
                report['forwardCleanupError'] = str(error)
            if server:
                server.shutdown()
                server.server_close()
                report['serviceStopped']=server.socket.fileno()==-1
            report['cleanupCompleted']=bool(report.get('uninstalled') and
                (not receiver_installed or report.get('recipientUninstalled')) and
                not report.get('cleanupError') and not report.get('recipientCleanupError') and
                not report.get('forwardCleanupError') and not report.get('savedFixtureCleanupError') and
                report.get('serviceStopped',True))
            report['passed']=bool(report['passed'] and report['cleanupCompleted'])
            phase('finished')
            (out/'report.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf8')
    print(json.dumps(report))
    clean = report.get('uninstalled') and (not args.recipient_project or report.get('recipientUninstalled'))
    return 0 if report['passed'] and clean and not report.get('forwardCleanupError') and not report.get('savedFixtureCleanupError') else 1


def run_local_identity(binary, args, out, command, wait, bundle, report):
    wait('signal-identity-create', 'initial')
    result = tap_control(binary, args.serial, 'signal-identity-create', 'create-identity', out/'create-before.json')
    assert result['performed']
    initial, _ = wait('signal-identity-public-key', 'public-key-created')
    key = base64.b64decode(initial['text'], validate=True)
    assert len(key) == 33 and key[0] == 5, 'Expected a serialized libsignal Curve25519 public key'
    phone, _ = wait('signal-pni-public-key', 'pni-public-key-created')
    phone_key = base64.b64decode(phone['text'], validate=True)
    assert len(phone_key) == 33 and phone_key[0] == 5 and phone_key != key
    report['checks']['distinctAciAndPniKeysCreated'] = True
    report['checks']['libsignalKeyCreatedFromNativeUi'] = True
    if args.signed_prekeys or args.kyber_prekeys:
        aci_pre, _ = wait('signal-aci-signed-prekey', 'aci-signed-prekey-created')
        pni_pre, _ = wait('signal-pni-signed-prekey', 'pni-signed-prekey-created')
        aci_prekey = base64.b64decode(aci_pre['text'], validate=True)
        pni_prekey = base64.b64decode(pni_pre['text'], validate=True)
        assert len({key, phone_key, aci_prekey, pni_prekey}) == 4
        assert all(len(k) == 33 and k[0] == 5 for k in (aci_prekey, pni_prekey))
        report['checks']['separateSignedPreKeysVerifiedByAssociatedIdentity'] = True
    if args.kyber_prekeys:
        aci_kyber, _ = wait('signal-aci-kyber-prekey', 'aci-kyber-prekey-created')
        pni_kyber, _ = wait('signal-pni-kyber-prekey', 'pni-kyber-prekey-created')
        assert all(len(base64.b64decode(row['text'], validate=True)) == 32 for row in (aci_kyber, pni_kyber))
        assert aci_kyber['text'] != pni_kyber['text']
        report['checks']['distinctKyberPreKeysVerifiedByAssociatedIdentity'] = True
    command('shell', 'aa', 'force-stop', bundle)
    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
    cold, rows = wait('signal-identity-public-key', 'public-key-cold')
    assert cold['text'] == initial['text'], 'Identity changed after cold restart'
    phone_cold, _ = wait('signal-pni-public-key', 'pni-public-key-cold')
    assert phone_cold['text'] == phone['text'], 'Phone number identity changed after cold restart'
    assert not any(row.get('id') == 'signal-identity-create' and row.get('visible') == 'true' for row in rows)
    if args.signed_prekeys or args.kyber_prekeys:
        aci_pre_cold, _ = wait('signal-aci-signed-prekey', 'aci-signed-prekey-cold')
        pni_pre_cold, _ = wait('signal-pni-signed-prekey', 'pni-signed-prekey-cold')
        assert aci_pre_cold['text'] == aci_pre['text'] and pni_pre_cold['text'] == pni_pre['text']
        report['checks']['signedPreKeysVerifiedAgainAfterColdRestart'] = True
    if args.kyber_prekeys:
        aci_kyber_cold, _ = wait('signal-aci-kyber-prekey', 'aci-kyber-prekey-cold')
        pni_kyber_cold, _ = wait('signal-pni-kyber-prekey', 'pni-kyber-prekey-cold')
        assert aci_kyber_cold['text'] == aci_kyber['text'] and pni_kyber_cold['text'] == pni_kyber['text']
        report['checks']['encryptedKyberPreKeysRestoredAndVerifiedAfterColdRestart'] = True
    report['checks']['samePublicKeyAfterColdRestart'] = True
    report['publicKeySha256'] = hashlib.sha256(key).hexdigest()
    report['pniPublicKeySha256'] = hashlib.sha256(phone_key).hexdigest()
    report['passed'] = True


if __name__ == '__main__':
    raise SystemExit(main())
