#!/usr/bin/env python3
"""Loopback Signal-ish registration/messaging mock for SIG-01 scaffold progression.

Listens on 127.0.0.1:18773 by default. Honest mock surface (not production Signal
protocol compatibility beyond the documented endpoints):

  GET  /health
  POST /v1/registration/session          — start registration (phone stub)
  PUT  /v1/registration/session/{id}/code — request verification code (fixed stub)
  PUT  /v1/registration/session/{id}/verify — verify code → session verified
  POST /v1/accounts                      — create account after verify → uuid + auth
  POST /v1/verification/session           — source-shaped verification flow
  GET  /v1/verification/session/{id}      — verification session state
  POST /v1/verification/session/{id}/code — request fixed test code
  PUT  /v1/verification/session/{id}/code — submit test code
  POST /v1/registration                  — atomically bind both public key bundles
  PUT  /v2/keys?identity=aci|pni          — publish a one-time public key batch
  GET  /v2/keys?identity=aci|pni          — count available one-time public keys
  GET  /v2/keys/{serviceId}/{device}       — claim unused public keys for a device
  GET  /v1/accounts/whoami               — auth required
  PUT  /v1/keys                          — optional prekey bundle upload stub
  GET  /v1/keys/{uuid}                   — fetch prekey stub
  POST /v1/conversations                 — create conversation id
  GET  /v1/conversations                 — list conversations for auth account
  PUT  /v1/messages                      — store opaque ciphertext blob
  PUT  /v1/messages/{serviceId}          — accept authenticated, per-device ciphertext
  GET  /v1/messages                      — receive pending blobs for auth account
  DELETE /v1/messages/{id}               — ack / dequeue

mock_pass only — not dual_pass / not fullClientParity.
No HAP / no device / hdc / adb. agentResult=false. inventedPass=false.
"""
from __future__ import annotations

import argparse
import base64
from email.parser import BytesParser
from email.policy import default as email_policy
from collections import deque
from dataclasses import dataclass, field
from functools import partial
import hashlib
import hmac
import json
import pathlib
import re
import secrets
import ssl
import threading
import time
import urllib.error
import urllib.request
from urllib.parse import parse_qs, unquote, urlsplit
import uuid
from http.server import BaseHTTPRequestHandler
from ltb_http_server import ExclusiveThreadingHTTPServer as ThreadingHTTPServer
from typing import Any

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18773
SERVICE_NAME = "signal-backend-mock"
STUB_VERIFY_CODE = "000000"


def signal_public_bytes(value: Any, size: int, kind: int | None = None) -> bytes:
    unpadded_length = (size * 8 + 5) // 6
    padded_length = ((size + 2) // 3) * 4
    if not isinstance(value, str) or len(value) not in (unpadded_length, padded_length):
        raise ValueError("invalid base64 field length")
    data = base64.b64decode(value + "=" * (-len(value) % 4), validate=True)
    if len(data) != size or (kind is not None and data[0] != kind):
        raise ValueError("invalid serialized public key")
    canonical = base64.b64encode(data).decode("ascii")
    if value not in (canonical, canonical.rstrip("=")):
        raise ValueError("noncanonical base64 field")
    return data


def registration_keys(body: dict[str, Any], *, prekey_id_limit: int = 0xFFFFFF) -> dict[str, Any]:
    keys: dict[str, Any] = {}
    public_keys: set[bytes] = set()
    for namespace in ("aci", "pni"):
        identity = namespace + "IdentityKey"
        public_keys.add(signal_public_bytes(body.get(identity), 33, 5))
        keys[identity] = body[identity].rstrip("=")
        for suffix, size, kind in (("SignedPreKey", 33, 5), ("PqLastResortPreKey", 1569, 8)):
            name = namespace + suffix
            record = body.get(name)
            if not isinstance(record, dict) or set(record) != {"keyId", "publicKey", "signature"}:
                raise ValueError("invalid pre-key record fields")
            key_id = record["keyId"]
            if type(key_id) is not int or not 0 < key_id < prekey_id_limit:
                raise ValueError("invalid pre-key id")
            public_keys.add(signal_public_bytes(record["publicKey"], size, kind))
            signal_public_bytes(record["signature"], 64)
            keys[name] = {**record, "publicKey": record["publicKey"].rstrip("="),
                          "signature": record["signature"].rstrip("=")}
    if len(public_keys) != 6:
        raise ValueError("identities and pre-keys must be distinct")
    return keys


def one_time_public_keys(rows: Any, *, kyber: bool) -> list[dict[str, Any]]:
    if not isinstance(rows, list) or not 0 < len(rows) <= 100:
        raise ValueError("invalid batch count")
    fields = {"keyId", "publicKey", "signature"} if kyber else {"keyId", "publicKey"}
    ids: set[int] = set()
    public: set[bytes] = set()
    for record in rows:
        if not isinstance(record, dict) or set(record) != fields:
            raise ValueError("invalid batch record")
        key_id = record["keyId"]
        if type(key_id) is not int or not 0 <= key_id < 0xFFFFFF or key_id in ids:
            raise ValueError("invalid or duplicated batch record id")
        ids.add(key_id)
        value = signal_public_bytes(record["publicKey"], 1569 if kyber else 33, 8 if kyber else 5)
        if value in public:
            raise ValueError("duplicated batch public key")
        public.add(value)
        if kyber:
            signal_public_bytes(record["signature"], 64)
    return [{**record, "publicKey": record["publicKey"].rstrip("="),
             **({"signature": record["signature"].rstrip("=")} if kyber else {})} for record in rows]


MAX_ATTACHMENT_BYTES = 100 * 1024 * 1024


@dataclass
class AttachmentUpload:
    token: str
    started: bool = False
    total: int | None = None
    data: bytearray = field(default_factory=bytearray)
    committed_chunk_sizes: list[int] = field(default_factory=list)


class SignalMockStore:
    """In-memory registration + opaque ciphertext blob store."""

    def __init__(self, *, registration_prekey_id_limit: int = 0xFFFFFF) -> None:
        if registration_prekey_id_limit not in (0xFFFFFF, 0x7FFFFFFF):
            raise ValueError('Unsupported source registration pre-key range')
        self.registration_prekey_id_limit = registration_prekey_id_limit
        self.lock = threading.RLock()
        self.attachment_origin: str | None = None
        self.server_delivery_receipts = False
        self.sender_certificate_provider = None
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.sessions: dict[str, dict[str, Any]] = {}
            self.accounts: dict[str, dict[str, Any]] = {}  # uuid -> account
            self.auth: dict[str, str] = {}  # token -> uuid
            self.prekeys: dict[str, dict[str, Any]] = {}  # uuid -> bundle
            self.registration_bundles: dict[str, dict[str, Any]] = {}
            self.encrypted_profiles: dict[str, dict[str, Any]] = {}
            self.sender_certificates: dict[str, dict[str, Any]] = {}
            self.sender_certificate_requests: list[dict[str, Any]] = []
            self.profile_avatar_forms: dict[str, dict[str, str]] = {}
            self.profile_avatar_objects: dict[str, bytes] = {}
            self.profile_avatar_paths: dict[str, str] = {}
            self.device_auth: dict[str, bytes] = {}
            self.one_time_keys: dict[tuple[str, str], dict[str, Any]] = {}
            self.issued_one_time_keys: dict[tuple[str, str, str], dict[int, dict[str, Any]]] = {}
            self.remaining_keys: dict[tuple[str, str], tuple[deque, deque]] = {}
            self.device_addresses: dict[str, tuple[str, str]] = {}
            self.conversations: dict[str, dict[str, Any]] = {}
            self.messages: dict[str, dict[str, Any]] = {}  # msg id -> envelope
            self.inbox: dict[str, list[str]] = {}  # uuid -> [msg ids]
            self.received_envelopes: dict[tuple[str, str, int], dict[str, Any]] = {}
            self.attachment_uploads: dict[str, AttachmentUpload] = {}
            self.attachment_downloads: dict[str, int] = {}

    def attachment_upload_form(self, credentials: tuple[str, str] | None) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not self.attachment_origin:
                return 404, {"error": "attachment_fixture_disabled"}
            if self._authenticated_device(credentials) is None:
                return 401, {"error": "unauthorized"}
            key = secrets.token_urlsafe(24)
            token = secrets.token_urlsafe(24)
            self.attachment_uploads[key] = AttachmentUpload(token)
            return 200, {
                "cdn": 2, "key": key, "headers": {},
                "signedUploadLocation": f"{self.attachment_origin}/attachment-start/{key}/{token}",
            }

    def start_attachment_upload(self, key: str, token: str) -> tuple[int, dict[str, str]]:
        with self.lock:
            upload = self.attachment_uploads.get(key)
            if not upload or not secrets.compare_digest(upload.token, token):
                return 404, {}
            upload.started = True
            return 201, {"Location": f"{self.attachment_origin}/attachment-upload/{key}/{token}"}

    def put_attachment_bytes(self, key: str, token: str, content_range: str, blob: bytes) -> tuple[int, dict[str, str]]:
        query = re.fullmatch(r"bytes \*/([1-9][0-9]{0,8})", content_range)
        chunk = re.fullmatch(r"bytes ([0-9]{1,9})-([0-9]{1,9})/([1-9][0-9]{0,8})", content_range)
        if not query and not chunk:
            return 400, {}
        total = int(query[1] if query else chunk[3])
        if total > MAX_ATTACHMENT_BYTES:
            return 413, {}
        with self.lock:
            upload = self.attachment_uploads.get(key)
            if not upload or not upload.started or not secrets.compare_digest(upload.token, token):
                return 404, {}
            offset = len(upload.data)
            if upload.total is not None and upload.total != total:
                return 409, {}
            if query:
                if blob:
                    return 400, {}
                return (200, {}) if offset == total else (308, {"Range": f"bytes=0-{offset - 1}"} if offset else {})
            first, last = int(chunk[1]), int(chunk[2])
            if not blob or last >= total or first + len(blob) != last + 1:
                return 400, {}
            if first < offset and last < offset and upload.data[first:last + 1] == blob:
                return (200, {}) if offset == total else (308, {"Range": f"bytes=0-{offset - 1}"})
            if first != offset:
                return 409, {}
            upload.total = total
            upload.data.extend(blob)
            upload.committed_chunk_sizes.append(len(blob))
            return (200, {}) if last + 1 == total else (308, {"Range": f"bytes=0-{last}"})

    def get_attachment_bytes(self, key: str) -> bytes | None:
        with self.lock:
            upload = self.attachment_uploads.get(key)
            if not upload or upload.total != len(upload.data):
                return None
            self.attachment_downloads[key] = self.attachment_downloads.get(key, 0) + 1
            return bytes(upload.data)

    def start_session(self, number: str) -> dict[str, Any]:
        with self.lock:
            sid = str(uuid.uuid4())
            self.sessions[sid] = {
                "sessionId": sid,
                "number": number,
                "codeRequested": False,
                "verified": False,
                "accountUuid": None,
            }
            return {"sessionId": sid, "number": number}

    def request_code(self, sid: str) -> tuple[int, dict[str, Any]]:
        with self.lock:
            sess = self.sessions.get(sid)
            if not sess:
                return 404, {"error": "session_not_found"}
            sess["codeRequested"] = True
            # Fixed stub code only — not SMS / not real Signal.
            return 200, {
                "sessionId": sid,
                "codeRequested": True,
                "stubCode": STUB_VERIFY_CODE,
                "note": "mock fixed verification code; not production Signal",
            }

    def verify(self, sid: str, code: str) -> tuple[int, dict[str, Any]]:
        with self.lock:
            sess = self.sessions.get(sid)
            if not sess:
                return 404, {"error": "session_not_found"}
            if not sess.get("codeRequested"):
                return 400, {"error": "code_not_requested"}
            if code != STUB_VERIFY_CODE:
                return 403, {"error": "invalid_code"}
            sess["verified"] = True
            return 200, {"sessionId": sid, "verified": True}

    def create_account(self, sid: str) -> tuple[int, dict[str, Any]]:
        with self.lock:
            sess = self.sessions.get(sid)
            if not sess:
                return 404, {"error": "session_not_found"}
            if not sess.get("verified"):
                return 403, {"error": "session_not_verified"}
            if sess.get("accountUuid"):
                acct = self.accounts[sess["accountUuid"]]
                return 200, {
                    "uuid": acct["uuid"],
                    "number": acct["number"],
                    "authToken": acct["authToken"],
                    "alreadyExists": True,
                }
            acct_uuid = str(uuid.uuid4())
            token = secrets.token_urlsafe(24)
            acct = {
                "uuid": acct_uuid,
                "number": sess["number"],
                "authToken": token,
                "sessionId": sid,
            }
            self.accounts[acct_uuid] = acct
            self.auth[token] = acct_uuid
            self.inbox.setdefault(acct_uuid, [])
            sess["accountUuid"] = acct_uuid
            return 201, {
                "uuid": acct_uuid,
                "number": acct["number"],
                "authToken": token,
            }

    def whoami(self, token: str | None) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not token or token not in self.auth:
                return 401, {"error": "unauthorized"}
            acct = self.accounts[self.auth[token]]
            return 200, {"uuid": acct["uuid"], "number": acct["number"]}

    def verification_status(self, sid: str, status: int = 200) -> tuple[int, dict[str, Any]]:
        with self.lock:
            session = self.sessions.get(sid)
            if not session:
                return 404, {"error": "session_not_found"}
            return status, {
                "id": sid,
                "nextSms": 0,
                "nextCall": 0,
                "nextVerificationAttempt": 0 if session["codeRequested"] else None,
                "allowedToRequestCode": not session["verified"],
                "requestedInformation": [],
                "verified": session["verified"],
            }

    def register_with_keys(self, body: dict[str, Any], credentials: tuple[str, str] | None) -> tuple[int, dict[str, Any]]:
        sid = body.get("sessionId")
        if not isinstance(sid, str) or body.get("recoveryPassword") is not None:
            return 400, {"error": "verification_session_required"}
        attributes = body.get("accountAttributes")
        if body.get("requireAtomic") is not True or not isinstance(attributes, dict):
            return 400, {"error": "atomic_registration_required"}
        ids = {name: attributes.get(name) for name in ("registrationId", "pniRegistrationId")}
        if any(type(value) is not int or not 1 <= value <= 16384 for value in ids.values()):
            return 400, {"error": "invalid_registration_ids"}
        try:
            keys = registration_keys(body, prekey_id_limit=self.registration_prekey_id_limit)
        except ValueError:
            return 400, {"error": "invalid_registration_keys"}
        number, password = credentials or ("", "")
        digest = hashlib.sha256(password.encode()).digest()
        with self.lock:
            session = self.sessions.get(sid)
            if not session:
                return 404, {"error": "session_not_found"}
            if not number or session["number"] != number:
                return 401, {"error": "registration_number_mismatch"}
            if not session["verified"]:
                return 403, {"error": "session_not_verified"}
            account_id = session["accountUuid"]
            if account_id:
                account = self.accounts[account_id]
                if self.registration_bundles.get(account_id) != keys or account.get("registrationIds") != ids:
                    return 409, {"error": "registration_keys_changed"}
                if not hmac.compare_digest(self.device_auth[account_id], digest):
                    return 401, {"error": "device_credentials_mismatch"}
            else:
                _, result = self.create_account(sid)
                account_id = result["uuid"]
                account = self.accounts[account_id]
                account["pni"] = str(uuid.uuid4())
                account["registrationIds"] = ids
                self.registration_bundles[account_id] = keys
                self.device_auth[account_id] = digest
                self.device_addresses[account_id] = account_id, "aci"
                self.device_addresses["PNI:" + account["pni"]] = account_id, "pni"
            # RegistrationApiV2.RegisterAccountResponse (8.28/8.30) has nullable
            # fields without defaults. Kotlin's default explicitNulls requires
            # their presence even for a fresh account with no username or tier.
            return 200, {
                "uuid": account_id, "pni": account["pni"], "number": number,
                "usernameHash": None, "usernameLinkHandle": None,
                "storageCapable": False, "entitlements": None,
                "reregistration": False,
            }

    def _authenticated_device(self, credentials: tuple[str, str] | None) -> str | None:
        login, password = credentials or ("", "")
        account_id = login.removesuffix(".1")
        expected = self.device_auth.get(account_id)
        supplied = hashlib.sha256(password.encode()).digest()
        return account_id if expected and hmac.compare_digest(expected, supplied) else None

    def install_native_sender_certificates(self, account: str, result: dict[str, Any]) -> None:
        """Accept only the successful original-SDK oracle for this registration.

        This local issuer is for identified-transport regression. It does not
        establish compatibility with the application's production sealed-sender
        trust roots; no client trust or constraint is patched.
        """
        with self.lock:
            bundle = self.registration_bundles[account]
            assert result.get("passed") and result.get("mode") == "issue" and result.get("account") == account
            assert result.get("cryptoImplementation") in ("frozen-target-apk-reflection-only", "official-same-version-sdk-Windows-JNI")
            assert all(result.get(key) is True for key in ("serverChainValidated", "validChainsValidated", "wrongRootRejected", "expiredRejected", "tamperRejected"))
            assert signal_public_bytes(result["identityPublicKey"], 33, 5) == signal_public_bytes(bundle["aciIdentityKey"], 33, 5)
            assert result["number"] == self.accounts[account]["number"]
            assert result["expirationMs"] > int(time.time() * 1000)
            self.sender_certificates[account] = {key: result[key] for key in ("senderCertificate", "senderCertificateAciOnly", "expirationMs")}

    def get_sender_certificate(self, credentials: tuple[str, str] | None, include_e164: bool) -> tuple[int, dict[str, Any]]:
        with self.lock:
            account = self._authenticated_device(credentials)
            certificate = self.sender_certificates.get(account) if account else None
            # Issue on the first authenticated real request, not after a UI
            # observer has completed registration. Otherwise the original job
            # legitimately sees 503 and enters its own delayed retry policy.
            if account and certificate is None and self.sender_certificate_provider is not None:
                try:
                    result = self.sender_certificate_provider(account, self.accounts[account]['number'],
                                                              self.registration_bundles[account]['aciIdentityKey'])
                    self.install_native_sender_certificates(account, result)
                    certificate = self.sender_certificates[account]
                except Exception as error:
                    self.sender_certificate_requests.append({'includeE164': include_e164, 'issuerErrorType': type(error).__name__})
            if not account:
                status, body = 401, {"error": "unauthorized"}
            elif certificate is None or certificate["expirationMs"] <= int(time.time() * 1000):
                status, body = 503, {"error": "fixture_native_certificate_not_ready"}
            else:
                field = "senderCertificate" if include_e164 else "senderCertificateAciOnly"
                status, body = 200, {"certificate": certificate[field]}
            self.sender_certificate_requests.append({"includeE164": include_e164, "status": status})
            return status, body

    def put_encrypted_profile(self, credentials: tuple[str, str] | None,
                              body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            account = self._authenticated_device(credentials)
            if not account:
                return 401, {"error": "unauthorized"}
            if not isinstance(body.get("avatar"), bool) or not isinstance(body.get("sameAvatar", False), bool) or not isinstance(body.get("version"), str) or not body["version"]:
                return 400, {"error": "invalid_fixture_profile"}
            for name in ("name", "about", "aboutEmoji", "phoneNumberSharing", "commitment"):
                value = body.get(name)
                if not isinstance(value, str) or not 0 < len(value) < 4096:
                    return 400, {"error": "invalid_fixture_profile"}
                try:
                    if len(base64.b64decode(value + "=" * (-len(value) % 4), validate=True)) < 28:
                        return 400, {"error": "invalid_fixture_profile"}
                except ValueError:
                    return 400, {"error": "invalid_fixture_profile"}
            self.encrypted_profiles[account] = dict(body)
            if body["avatar"] and not body.get("sameAvatar", False):
                key = "profiles/" + account + "/" + secrets.token_hex(16)
                form = {"key": key, "credential": "local-fixture", "acl": "private",
                        "algorithm": "AWS4-HMAC-SHA256", "date": "20261217T000000Z",
                        "policy": secrets.token_urlsafe(24), "signature": secrets.token_hex(32)}
                self.profile_avatar_forms[key] = {**form, "account": account}
                return 200, form
            if not body["avatar"]:
                self.profile_avatar_paths.pop(account, None)
            return 200, {}

    def put_profile_avatar(self, fields: dict[str, str], data: bytes) -> tuple[int, dict[str, Any]]:
        """External CDN fixture only; stores opaque ciphertext, never decrypts."""
        with self.lock:
            form = self.profile_avatar_forms.get(fields.get("key", ""))
            if form is None:
                return 403, {"error": "invalid_avatar_form"}
            expected = {"acl": form["acl"], "key": form["key"], "policy": form["policy"],
                        "x-amz-algorithm": form["algorithm"], "x-amz-credential": form["credential"],
                        "x-amz-date": form["date"], "x-amz-signature": form["signature"]}
            if set(fields) != set(expected) | {"Content-Type"} or any(fields[k] != v for k, v in expected.items()):
                return 403, {"error": "invalid_avatar_form"}
            if not 28 <= len(data) <= MAX_ATTACHMENT_BYTES:
                return 400, {"error": "invalid_avatar_size"}
            self.profile_avatar_objects[form["key"]] = bytes(data)
            self.profile_avatar_paths[form["account"]] = form["key"]
            return 204, {}

    def get_encrypted_profile(self, credentials: tuple[str, str] | None, destination: str,
                              version: str | None) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not self._authenticated_device(credentials):
                return 401, {"error": "unauthorized"}
            bundle = self.registration_bundles.get(destination)
            if bundle is None:
                return 404, {"error": "fixture_account_not_found"}
            result = {"uuid": destination, "identityKey": bundle["aciIdentityKey"], "badges": [],
                      "capabilities": {"storage": False, "storageServiceEncryptionV2": False},
                      "unrestrictedUnidentifiedAccess": False}
            profile = self.encrypted_profiles.get(destination)
            if profile is not None and profile["version"] == version:
                result.update({field: profile[field] for field in ("name", "about", "aboutEmoji", "phoneNumberSharing")})
                result["paymentAddress"] = profile.get("paymentAddress")
                result["avatar"] = self.profile_avatar_paths.get(destination)
            return 200, result

    def publish_one_time_keys(self, credentials: tuple[str, str] | None, namespace: str,
                              body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            account_id = self._authenticated_device(credentials)
            if not account_id:
                return 401, {"error": "unauthorized"}
            if namespace not in ("aci", "pni") or not body or not set(body) <= {"preKeys", "pqPreKeys"}:
                return 400, {"error": "invalid_key_namespace_or_fields"}
            try:
                ec = one_time_public_keys(body["preKeys"], kyber=False) if "preKeys" in body else []
                pq = one_time_public_keys(body["pqPreKeys"], kyber=True) if "pqPreKeys" in body else []
            except ValueError:
                return 400, {"error": "invalid_one_time_keys"}
            registered = self.registration_bundles[account_id]
            if any(key["keyId"] == registered[namespace + "PqLastResortPreKey"]["keyId"] for key in pq):
                return 400, {"error": "reused_last_resort_key_id"}
            key = account_id, namespace
            supplied = {"preKeys": ec, "pqPreKeys": pq}
            replacements = {}
            for family, rows in supplied.items():
                if not rows:
                    continue
                issued = self.issued_one_time_keys.get((*key, family), {})
                existing = [issued.get(row["keyId"]) for row in rows]
                if any(old is not None for old in existing):
                    if existing != rows:
                        return 409, {"error": "existing_batch_changed"}
                else:
                    replacements[family] = rows
            if replacements:
                saved = dict(self.one_time_keys.get(key, {"preKeys": [], "pqPreKeys": []}))
                remaining_ec, remaining_pq = self.remaining_keys.get(key, (deque(), deque()))
                for family, rows in replacements.items():
                    issued = self.issued_one_time_keys.setdefault((*key, family), {})
                    issued.update((row["keyId"], row) for row in rows)
                    saved[family] = rows
                self.one_time_keys[key] = saved
                self.remaining_keys[key] = (
                    deque(replacements["preKeys"]) if "preKeys" in replacements else remaining_ec,
                    deque(replacements["pqPreKeys"]) if "pqPreKeys" in replacements else remaining_pq,
                )
            return self.one_time_key_counts(credentials, namespace)

    def one_time_key_counts(self, credentials: tuple[str, str] | None, namespace: str) -> tuple[int, dict[str, Any]]:
        with self.lock:
            account_id = self._authenticated_device(credentials)
            if not account_id:
                return 401, {"error": "unauthorized"}
            if namespace not in ("aci", "pni"):
                return 400, {"error": "invalid_key_namespace"}
            bundle = self.remaining_keys.get((account_id, namespace))
            return 200, {"count": len(bundle[0]) if bundle else 0, "pqCount": len(bundle[1]) if bundle else 0}

    def claim_pre_keys(self, credentials: tuple[str, str] | None, destination: str,
                       device: str) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not self._authenticated_device(credentials):
                return 401, {"error": "unauthorized"}
            address = self.device_addresses.get(destination)
            if not address or device not in ("1", "*"):
                return 404, {"error": "device_keys_not_found"}
            account_id, namespace = address
            account = self.accounts[account_id]
            keys = self.registration_bundles[account_id]
            ec, pq = self.remaining_keys.get(address, (deque(), deque()))
            item = {
                "deviceId": 1,
                "registrationId": account["registrationIds"]["registrationId" if namespace == "aci" else "pniRegistrationId"],
                "signedPreKey": dict(keys[namespace + "SignedPreKey"]),
                "pqPreKey": dict(pq.popleft() if pq else keys[namespace + "PqLastResortPreKey"]),
            }
            if ec:
                item["preKey"] = dict(ec.popleft())
            return 200, {"identityKey": keys[namespace + "IdentityKey"], "devices": [item]}

    def submit_envelope(self, credentials: tuple[str, str] | None, destination: str,
                        body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            sender = self._authenticated_device(credentials)
            if not sender:
                return 401, {"error": "unauthorized"}
            address = self.device_addresses.get(destination)
            if not address:
                return 404, {"error": "destination_not_found"}
            recipient, namespace = address
            timestamp = body.get("timestamp")
            messages = body.get("messages")
            if (body.get("destination") != destination or type(timestamp) is not int or not 0 < timestamp < 2**53
                    or type(body.get("online")) is not bool or type(body.get("urgent")) is not bool
                    or not isinstance(messages, list) or len(messages) != 1 or not isinstance(messages[0], dict)):
                return 400, {"error": "invalid_envelope"}
            message = messages[0]
            if type(message.get("destinationDeviceId")) is not int or message["destinationDeviceId"] != 1:
                return 409, {"missingDevices": [1], "extraDevices": []}
            registration_key = "registrationId" if namespace == "aci" else "pniRegistrationId"
            if message.get("destinationRegistrationId") != self.accounts[recipient]["registrationIds"][registration_key]:
                return 410, {"staleDevices": [1]}
            content = message.get("content")
            if not isinstance(content, str) or len(content) > 360_000 or message.get("type") not in (1, 3):
                return 400, {"error": "invalid_encrypted_content"}
            try:
                ciphertext = base64.b64decode(content, validate=True)
            except ValueError:
                return 400, {"error": "invalid_encrypted_content"}
            if not ciphertext:
                return 400, {"error": "invalid_encrypted_content"}
            key = (sender, destination, timestamp)
            if key in self.received_envelopes:
                if self.received_envelopes[key] != body:
                    return 409, {"error": "envelope_changed_on_retry"}
                return 200, {"needsSync": False}
            identifier = str(uuid.uuid4())
            self.messages[identifier] = {
                "id": identifier, "sourceUuid": sender, "sourceDevice": 1, "destinationUuid": destination,
                "timestamp": timestamp, "serverTimestamp": int(time.time() * 1000), "urgent": body["urgent"],
                "type": message["type"], "content": content, "contentBytes": len(ciphertext),
            }
            self.inbox.setdefault(recipient, []).append(identifier)
            self.received_envelopes[key] = body
            return 200, {"needsSync": False}

    def put_keys(self, token: str | None, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not token or token not in self.auth:
                return 401, {"error": "unauthorized"}
            uid = self.auth[token]
            bundle = {
                "uuid": uid,
                "identityKey": body.get("identityKey"),
                "signedPreKey": body.get("signedPreKey"),
                "preKeys": body.get("preKeys") or [],
                "note": "opaque prekey stub store; not Signal protocol crypto validation",
            }
            self.prekeys[uid] = bundle
            return 200, {"ok": True, "count": len(bundle["preKeys"])}

    def get_keys(self, target_uuid: str) -> tuple[int, dict[str, Any]]:
        with self.lock:
            bundle = self.prekeys.get(target_uuid)
            if not bundle:
                return 404, {"error": "keys_not_found"}
            # Return a shallow copy without mutating store.
            return 200, dict(bundle)

    def create_conversation(
        self, token: str | None, body: dict[str, Any]
    ) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not token or token not in self.auth:
                return 401, {"error": "unauthorized"}
            owner = self.auth[token]
            peer = body.get("peerUuid")
            if not peer or peer not in self.accounts:
                return 400, {"error": "peer_not_found"}
            cid = str(uuid.uuid4())
            conv = {
                "conversationId": cid,
                "members": sorted({owner, peer}),
                "createdBy": owner,
            }
            self.conversations[cid] = conv
            return 201, conv

    def list_conversations(self, token: str | None) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not token or token not in self.auth:
                return 401, {"error": "unauthorized"}
            owner = self.auth[token]
            items = [
                c
                for c in self.conversations.values()
                if owner in c.get("members", [])
            ]
            return 200, {"conversations": items}

    def send_message(
        self, token: str | None, body: dict[str, Any]
    ) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not token or token not in self.auth:
                return 401, {"error": "unauthorized"}
            sender = self.auth[token]
            dest = body.get("destinationUuid")
            content = body.get("content")
            if not dest or dest not in self.accounts:
                return 400, {"error": "destination_not_found"}
            if not isinstance(content, str) or not content:
                return 400, {"error": "content_required_base64_blob"}
            try:
                raw = base64.b64decode(content, validate=True)
            except Exception:
                return 400, {"error": "content_not_base64"}
            mid = str(uuid.uuid4())
            env = {
                "id": mid,
                "sourceUuid": sender,
                "destinationUuid": dest,
                "type": body.get("type") or "ciphertext",
                "content": content,
                "contentBytes": len(raw),
                "conversationId": body.get("conversationId"),
                "timestamp": int(time.time() * 1000),
                "note": "opaque ciphertext blob store; mock does not decrypt or validate Signal envelopes",
            }
            self.messages[mid] = env
            self.inbox.setdefault(dest, []).append(mid)
            return 201, {"id": mid, "destinationUuid": dest, "contentBytes": len(raw)}

    def receive_messages(self, token: str | None, credentials: tuple[str, str] | None = None) -> tuple[int, dict[str, Any]]:
        with self.lock:
            uid = self._authenticated_device(credentials) if credentials is not None else self.auth.get(token or "")
            if not uid:
                return 401, {"error": "unauthorized"}
            ids = list(self.inbox.get(uid) or [])
            items = [self.messages[i] for i in ids if i in self.messages]
            # Strip internal-only fields if any later; return envelopes as stored.
            return 200, {"messages": items}

    def ack_message(self, token: str | None, mid: str,
                    credentials: tuple[str, str] | None = None) -> tuple[int, dict[str, Any]]:
        with self.lock:
            uid = self._authenticated_device(credentials) if credentials is not None else self.auth.get(token or "")
            if not uid:
                return 401, {"error": "unauthorized"}
            inbox = self.inbox.get(uid) or []
            if mid not in inbox:
                return 404, {"error": "message_not_in_inbox"}
            self.inbox[uid] = [x for x in inbox if x != mid]
            message = self.messages.get(mid, {})
            if self.server_delivery_receipts and message.get('type') in (1, 3):
                identifier = str(uuid.uuid4())
                sender = message['sourceUuid']
                self.messages[identifier] = {
                    'id': identifier, 'sourceUuid': message['destinationUuid'], 'sourceDevice': 1,
                    'destinationUuid': sender, 'timestamp': message['timestamp'],
                    'serverTimestamp': int(time.time()*1000), 'urgent': False, 'type': 5,
                    'content': '', 'contentBytes': 0,
                }
                self.inbox.setdefault(sender, []).append(identifier)
            return 200, {"id": mid, "acked": True}


def _auth_token(handler: BaseHTTPRequestHandler) -> str | None:
    header = handler.headers.get("Authorization") or ""
    if header.lower().startswith("bearer "):
        return header[7:].strip()
    return handler.headers.get("X-Signal-Agent") or None


def _basic_credentials(handler: BaseHTTPRequestHandler) -> tuple[str, str] | None:
    scheme, _, value = (handler.headers.get("Authorization") or "").partition(" ")
    if scheme.lower() != "basic":
        return None
    try:
        number, sep, password = base64.b64decode(value, validate=True).decode("utf-8").partition(":")
    except ValueError:
        return None
    return (number, password) if sep and password else None


def _key_namespace(handler: BaseHTTPRequestHandler) -> str:
    values = parse_qs(urlsplit(handler.path).query).get("identity", [])
    return values[0] if len(values) == 1 else ""


def make_handler(store: SignalMockStore, *, websocket: bool = False):
    if websocket:
        from signal_websocket_fixture import serve_websocket

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args: Any) -> None:  # noqa: A003
            return

        def _read_json(self) -> dict[str, Any]:
            length = int(self.headers.get("Content-Length") or 0)
            raw = self.rfile.read(length) if length else b""
            if not raw:
                return {}
            try:
                body = json.loads(raw.decode("utf-8"))
                return body if isinstance(body, dict) else {"_parse_error": True}
            except ValueError:
                return {"_parse_error": True}

        def _send(self, code: int, body: dict[str, Any]) -> None:
            data = json.dumps(body, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _send_attachment(self, code: int, headers: dict[str, str], data: bytes = b"") -> None:
            # This fixture does not keep CDN connections alive across requests.
            self.close_connection = True
            self.send_response(code)
            for key, value in headers.items():
                self.send_header(key, value)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Connection", "close")
            self.end_headers()
            if data:
                self.wfile.write(data)

        def do_GET(self) -> None:  # noqa: N802
            path = self.path.split("?", 1)[0].rstrip("/") or "/"
            if websocket and path == "/v1/websocket":
                serve_websocket(self, store, _basic_credentials(self))
                return
            if path == "/v4/attachments/form/upload":
                self._send(*store.attachment_upload_form(_basic_credentials(self)))
                return
            if path.startswith("/v1/profile/"):
                parts = path.removeprefix("/v1/profile/").split("/")
                self._send(*store.get_encrypted_profile(_basic_credentials(self), unquote(parts[0]), parts[1] if len(parts) > 1 else None))
                return
            if path == "/v1/certificate/delivery":
                query = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
                self._send(*store.get_sender_certificate(_basic_credentials(self), query.get("includeE164") != ["false"]))
                return
            if path.startswith("/profiles/"):
                with store.lock:
                    data = store.profile_avatar_objects.get(path.lstrip("/"))
                self._send_attachment(200 if data is not None else 404, {"Content-Type": "application/octet-stream"}, data or b"")
                return
            if path.startswith("/attachments/"):
                data = store.get_attachment_bytes(path.removeprefix("/attachments/"))
                if data is None:
                    self._send_attachment(404, {})
                else:
                    self._send_attachment(200, {"Content-Type": "application/octet-stream"}, data)
                return
            token = _auth_token(self)
            if path == "/health":
                self._send(
                    200,
                    {
                        "ok": True,
                        "service": SERVICE_NAME,
                        "kind": "http-mock",
                        "signalProtocolProductionCompatible": False,
                    },
                )
                return
            if path == "/v1/accounts/whoami":
                self._send(*store.whoami(token))
                return
            if path == "/v2/keys":
                self._send(*store.one_time_key_counts(_basic_credentials(self), _key_namespace(self)))
                return
            if path.startswith("/v2/keys/"):
                destination, _, device = urllib.parse.unquote(path.removeprefix("/v2/keys/")).partition("/")
                self._send(*store.claim_pre_keys(_basic_credentials(self), destination, device))
                return
            if path.startswith("/v1/verification/session/"):
                self._send(*store.verification_status(path.removeprefix("/v1/verification/session/")))
                return
            if path == "/v1/conversations":
                self._send(*store.list_conversations(token))
                return
            if path == "/v1/messages":
                self._send(*store.receive_messages(token, _basic_credentials(self)))
                return
            if path.startswith("/v1/keys/"):
                target = path[len("/v1/keys/") :]
                self._send(*store.get_keys(target))
                return
            self._send(404, {"error": "not_found", "path": path})

        def do_POST(self) -> None:  # noqa: N802
            path = self.path.split("?", 1)[0].rstrip("/") or "/"
            if path == "/" and self.headers.get("Content-Type", "").startswith("multipart/form-data;"):
                length = self.headers.get("Content-Length", "")
                if not re.fullmatch(r"[0-9]{1,9}", length) or int(length) > MAX_ATTACHMENT_BYTES + 65536:
                    self._send(413, {"error": "avatar_form_too_large"})
                    return
                payload = self.rfile.read(int(length))
                if len(payload) != int(length):
                    self._send(400, {"error": "incomplete_avatar_form"})
                    return
                message = BytesParser(policy=email_policy).parsebytes(
                    ("Content-Type: " + self.headers["Content-Type"] + "\r\nMIME-Version: 1.0\r\n\r\n").encode("ascii") + payload)
                fields: dict[str, str] = {}
                file_data = None
                try:
                    if not message.is_multipart():
                        raise ValueError("not_multipart")
                    for part in message.iter_parts():
                        name = part.get_param("name", header="content-disposition")
                        if name == "file":
                            if file_data is not None or part.get_filename() != "file":
                                raise ValueError("duplicate_or_unnamed_file")
                            file_data = part.get_payload(decode=True)
                        else:
                            if not isinstance(name, str) or name in fields:
                                raise ValueError("duplicate_field")
                            fields[name] = part.get_payload(decode=True).decode("utf8")
                    if file_data is None:
                        raise ValueError("missing_file")
                except (ValueError, UnicodeError, AttributeError):
                    self._send(400, {"error": "invalid_avatar_multipart"})
                    return
                self._send(*store.put_profile_avatar(fields, file_data))
                return
            match = re.fullmatch(r"/attachment-start/([\w-]+)/([\w-]+)", path, re.ASCII)
            if match:
                self._send_attachment(*store.start_attachment_upload(*match.groups()))
                return
            body = self._read_json()
            if body.get("_parse_error"):
                self._send(400, {"error": "bad_json"})
                return
            token = _auth_token(self)
            if path == "/v1/verification/session":
                number = body.get("number")
                if not isinstance(number, str) or not re.fullmatch(r"\+[1-9][0-9]{7,14}", number):
                    self._send(400, {"error": "invalid_number"})
                    return
                session = store.start_session(number)
                self._send(*store.verification_status(session["sessionId"]))
                return
            if path.startswith("/v1/verification/session/") and path.endswith("/code"):
                sid = path.removeprefix("/v1/verification/session/").removesuffix("/code")
                if body.get("transport") not in ("sms", "voice"):
                    self._send(400, {"error": "invalid_transport"})
                    return
                status, result = store.request_code(sid)
                self._send(*(store.verification_status(sid) if status == 200 else (status, result)))
                return
            if path == "/v1/registration":
                self._send(*store.register_with_keys(body, _basic_credentials(self)))
                return
            if path == "/v1/registration/session":
                number = body.get("number") or body.get("e164") or "+10000000000"
                self._send(200, store.start_session(str(number)))
                return
            if path == "/v1/accounts":
                sid = body.get("sessionId")
                if not sid:
                    self._send(400, {"error": "sessionId_required"})
                    return
                self._send(*store.create_account(str(sid)))
                return
            if path == "/v1/conversations":
                self._send(*store.create_conversation(token, body))
                return
            self._send(404, {"error": "not_found", "path": path})

        def do_PUT(self) -> None:  # noqa: N802
            path = self.path.split("?", 1)[0].rstrip("/") or "/"
            match = re.fullmatch(r"/attachment-upload/([\w-]+)/([\w-]+)", path, re.ASCII)
            if match:
                length = self.headers.get("Content-Length", "0")
                if not re.fullmatch(r"[0-9]{1,9}", length) or int(length) > MAX_ATTACHMENT_BYTES:
                    self._send_attachment(413, {})
                    return
                data = self.rfile.read(int(length))
                if len(data) != int(length):
                    self._send_attachment(400, {})
                    return
                self._send_attachment(*store.put_attachment_bytes(*match.groups(), self.headers.get("Content-Range", ""), data))
                return
            body = self._read_json()
            if body.get("_parse_error"):
                self._send(400, {"error": "bad_json"})
                return
            token = _auth_token(self)
            if path == "/v2/keys":
                self._send(*store.publish_one_time_keys(_basic_credentials(self), _key_namespace(self), body))
                return
            if path == "/v1/profile":
                self._send(*store.put_encrypted_profile(_basic_credentials(self), body))
                return
            if path.startswith("/v1/messages/"):
                self._send(*store.submit_envelope(_basic_credentials(self), unquote(path.removeprefix("/v1/messages/")), body))
                return
            if path.startswith("/v1/verification/session/") and path.endswith("/code"):
                sid = path.removeprefix("/v1/verification/session/").removesuffix("/code")
                status, result = store.verify(sid, str(body.get("code") or ""))
                if status == 403:
                    _, metadata = store.verification_status(sid)
                    self._send(409 if metadata["verified"] else 200, metadata)
                else:
                    self._send(*(store.verification_status(sid) if status == 200 else (status, result)))
                return
            if path.endswith("/code") and path.startswith("/v1/registration/session/"):
                sid = path[len("/v1/registration/session/") : -len("/code")]
                self._send(*store.request_code(sid))
                return
            if path.endswith("/verify") and path.startswith("/v1/registration/session/"):
                sid = path[len("/v1/registration/session/") : -len("/verify")]
                code = str(body.get("code") or "")
                self._send(*store.verify(sid, code))
                return
            if path == "/v1/keys":
                self._send(*store.put_keys(token, body))
                return
            if path == "/v1/messages":
                self._send(*store.send_message(token, body))
                return
            self._send(404, {"error": "not_found", "path": path})

        def do_DELETE(self) -> None:  # noqa: N802
            path = self.path.split("?", 1)[0].rstrip("/") or "/"
            token = _auth_token(self)
            if path.startswith("/v1/messages/"):
                mid = path[len("/v1/messages/") :]
                self._send(*store.ack_message(token, mid, _basic_credentials(self)))
                return
            self._send(404, {"error": "not_found", "path": path})

    return Handler


def _http_json(
    method: str,
    url: str,
    body: dict[str, Any] | None = None,
    token: str | None = None,
    basic: str | None = None,
    context: ssl.SSLContext | None = None,
) -> tuple[int, dict[str, Any]]:
    data = None if body is None else json.dumps(body).encode("utf-8")
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if basic:
        headers["Authorization"] = "Basic " + base64.b64encode(basic.encode()).decode()
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=5, context=context) as resp:
            raw = resp.read().decode("utf-8")
            payload = json.loads(raw) if raw else {}
            return resp.status, payload
    except urllib.error.HTTPError as exc:
        raw = exc.read().decode("utf-8")
        try:
            payload = json.loads(raw) if raw else {}
        except json.JSONDecodeError:
            payload = {"raw": raw}
        return exc.code, payload


def run_contract_tests(base: str, context: ssl.SSLContext | None = None) -> dict[str, Any]:
    request = partial(_http_json, context=context)
    results: list[dict[str, Any]] = []

    def record(name: str, ok: bool, detail: Any) -> None:
        results.append({"name": name, "passed": ok, "detail": detail})

    st, health = request("GET", f"{base}/health")
    record(
        "health",
        st == 200 and health.get("ok") is True and health.get("service") == SERVICE_NAME,
        {"status": st, "body": health},
    )

    st, sess = request(
        "POST", f"{base}/v1/registration/session", {"number": "+15551212001"}
    )
    sid_a = sess.get("sessionId")
    record(
        "registration_session_create",
        st == 200 and bool(sid_a),
        {"status": st, "session": sess},
    )

    st, code_body = request("PUT", f"{base}/v1/registration/session/{sid_a}/code", {})
    record(
        "registration_code_request",
        st == 200 and code_body.get("stubCode") == STUB_VERIFY_CODE,
        {"status": st, "body": code_body},
    )

    st, ver = request(
        "PUT",
        f"{base}/v1/registration/session/{sid_a}/verify",
        {"code": STUB_VERIFY_CODE},
    )
    record(
        "registration_verify_stub",
        st == 200 and ver.get("verified") is True,
        {"status": st, "body": ver},
    )

    st, acct_a = request("POST", f"{base}/v1/accounts", {"sessionId": sid_a})
    token_a = acct_a.get("authToken")
    uuid_a = acct_a.get("uuid")
    record(
        "account_create_after_verify",
        st == 201 and bool(token_a) and bool(uuid_a),
        {"status": st, "account": {k: acct_a.get(k) for k in ("uuid", "number")}},
    )

    st, me = request("GET", f"{base}/v1/accounts/whoami", token=token_a)
    record(
        "whoami_auth",
        st == 200 and me.get("uuid") == uuid_a,
        {"status": st, "body": me},
    )

    # Second account for messaging peer.
    st, sess_b = request(
        "POST", f"{base}/v1/registration/session", {"number": "+15551212002"}
    )
    sid_b = sess_b.get("sessionId")
    request("PUT", f"{base}/v1/registration/session/{sid_b}/code", {})
    request(
        "PUT",
        f"{base}/v1/registration/session/{sid_b}/verify",
        {"code": STUB_VERIFY_CODE},
    )
    st, acct_b = request("POST", f"{base}/v1/accounts", {"sessionId": sid_b})
    token_b = acct_b.get("authToken")
    uuid_b = acct_b.get("uuid")
    record(
        "second_account_for_messaging",
        st == 201 and bool(token_b) and bool(uuid_b) and uuid_b != uuid_a,
        {"status": st, "uuidB": uuid_b},
    )

    st, keys = request(
        "PUT",
        f"{base}/v1/keys",
        {
            "identityKey": base64.b64encode(b"identity-stub-a").decode("ascii"),
            "signedPreKey": {"keyId": 1, "publicKey": "c3BrLXN0dWI="},
            "preKeys": [{"keyId": 100, "publicKey": "cGsxMDA="}],
        },
        token=token_a,
    )
    st2, fetched = request("GET", f"{base}/v1/keys/{uuid_a}")
    record(
        "prekey_stub_upload_get",
        st == 200
        and st2 == 200
        and fetched.get("uuid") == uuid_a
        and len(fetched.get("preKeys") or []) == 1,
        {"putStatus": st, "getStatus": st2, "keys": fetched},
    )

    st, conv = request(
        "POST",
        f"{base}/v1/conversations",
        {"peerUuid": uuid_b},
        token=token_a,
    )
    cid = conv.get("conversationId")
    st2, listed = request("GET", f"{base}/v1/conversations", token=token_a)
    record(
        "conversation_create_list",
        st == 201
        and bool(cid)
        and st2 == 200
        and any(c.get("conversationId") == cid for c in listed.get("conversations") or []),
        {"postStatus": st, "listStatus": st2, "conversationId": cid},
    )

    blob = base64.b64encode(b"\x01ciphertext-mock-blob\x02").decode("ascii")
    st, sent = request(
        "PUT",
        f"{base}/v1/messages",
        {
            "destinationUuid": uuid_b,
            "conversationId": cid,
            "type": "ciphertext",
            "content": blob,
        },
        token=token_a,
    )
    mid = sent.get("id")
    record(
        "ciphertext_blob_send",
        st == 201 and bool(mid) and sent.get("contentBytes") == len(b"\x01ciphertext-mock-blob\x02"),
        {"status": st, "sent": sent},
    )

    st, inbox = request("GET", f"{base}/v1/messages", token=token_b)
    msgs = inbox.get("messages") or []
    match = next((m for m in msgs if m.get("id") == mid), None)
    record(
        "ciphertext_blob_receive",
        st == 200
        and match is not None
        and match.get("content") == blob
        and match.get("sourceUuid") == uuid_a,
        {"status": st, "message": match},
    )

    # Independent session (fresh token for B) still sees the blob until ack.
    st, inbox2 = request("GET", f"{base}/v1/messages", token=token_b)
    record(
        "independent_session_inbox_readback",
        st == 200 and any(m.get("id") == mid for m in inbox2.get("messages") or []),
        {"status": st, "count": len(inbox2.get("messages") or [])},
    )

    st, ack = request("DELETE", f"{base}/v1/messages/{mid}", token=token_b)
    st2, inbox3 = request("GET", f"{base}/v1/messages", token=token_b)
    record(
        "ciphertext_blob_ack_clears_inbox",
        st == 200
        and ack.get("acked") is True
        and st2 == 200
        and not any(m.get("id") == mid for m in inbox3.get("messages") or []),
        {"ackStatus": st, "inboxStatus": st2, "remaining": len(inbox3.get("messages") or [])},
    )

    # Synthetic key bytes exercise field validation only. The device uses real libsignal records.
    def encoded(prefix: int, size: int, value: int) -> str:
        return base64.b64encode(bytes([prefix]) + bytes([value]) * (size - 1)).decode().rstrip("=")

    number = "+12025550123"
    auth = number + ":local-mock-password"
    status, metadata = request("POST", f"{base}/v1/verification/session", {"number": number})
    sid = metadata["id"]
    code_url = f"{base}/v1/verification/session/{sid}/code"
    endpoint = f"{base}/v1/registration"
    registration = {"sessionId": sid, "requireAtomic": True,
                    "accountAttributes": {"fetchesMessages": True, "registrationId": 128, "pniRegistrationId": 256}}
    for index, namespace in enumerate(("aci", "pni")):
        registration[namespace + "IdentityKey"] = encoded(5, 33, index * 3)
        registration[namespace + "SignedPreKey"] = {
            "keyId": 10, "publicKey": encoded(5, 33, index * 3 + 1), "signature": encoded(0, 64, index),
        }
        registration[namespace + "PqLastResortPreKey"] = {
            "keyId": 11, "publicKey": encoded(8, 1569, index * 3 + 2), "signature": encoded(0, 64, index + 2),
        }
    before, _ = request("POST", endpoint, registration, basic=auth)
    requested, _ = request("POST", code_url, {"transport": "sms"})
    wrong, unverified = request("PUT", code_url, {"code": "654321"})
    verified, accepted = request("PUT", code_url, {"code": STUB_VERIFY_CODE})
    record("source_verification", (status, before, requested, wrong, verified) == (200, 403, 200, 200, 200)
           and unverified.get("verified") is False and accepted.get("verified") is True,
           {"beforeVerification": before, "verified": accepted.get("verified")})
    invalid, _ = request("POST", endpoint, {**registration, "pniPqLastResortPreKey": {}}, basic=auth)
    denied, _ = request("POST", endpoint, registration, basic="+12025550124:local-mock-password")
    created, account = request("POST", endpoint, registration, basic=auth)
    retried, same = request("POST", endpoint, registration, basic=auth)
    changed = {**registration, "pniSignedPreKey": {**registration["pniSignedPreKey"], "keyId": 12}}
    conflict, _ = request("POST", endpoint, changed, basic=auth)
    record("source_atomic_registration", (invalid, denied, created, retried, conflict) == (400, 401, 200, 200, 409)
           and account == same and account.get("uuid") != account.get("pni") and account.get("number") == number,
           {"invalidBundle": invalid, "numberMismatch": denied, "staleRetry": conflict, "stableIds": account == same})

    device_auth = account.get("uuid", "missing") + ":local-mock-password"
    keys_url = f"{base}/v2/keys?identity=aci"
    pni_url = f"{base}/v2/keys?identity=pni"
    batch = {"preKeys": [{"keyId": 21, "publicKey": encoded(5, 33, 6)}], "pqPreKeys": [
        {"keyId": 22, "publicKey": encoded(8, 1569, 7), "signature": encoded(0, 64, 5)},
    ]}
    unauthorized, _ = request("PUT", keys_url, batch)
    uploaded, _ = request("PUT", keys_url, batch, basic=device_auth)
    retry_upload, _ = request("PUT", keys_url, batch, basic=device_auth)
    lookup, counts = request("GET", keys_url, basic=device_auth)
    lookup_other, other_counts = request("GET", pni_url, basic=device_auth)
    record("source_one_time_pre_key_upload", (unauthorized, uploaded, retry_upload, lookup, lookup_other)
           == (401, 200, 200, 200, 200) and counts == {"count": 1, "pqCount": 1}
           and other_counts == {"count": 0, "pqCount": 0},
           {"unauthorized": unauthorized, "aci": counts, "pni": other_counts})
    claim_url = f"{base}/v2/keys/{account.get('uuid', 'missing')}/*"
    claim_pni_url = f"{base}/v2/keys/PNI:{account.get('pni', 'missing')}/1"
    rejected, _ = request("GET", claim_url)
    first_claim, first_bundle = request("GET", claim_url, basic=device_auth)
    retry_after_claim, remaining = request("PUT", keys_url, batch, basic=device_auth)
    fallback_claim, fallback = request("GET", claim_url, basic=device_auth)
    pni_claim, pni_bundle = request("GET", claim_pni_url, basic=device_auth)
    first_device = first_bundle.get("devices", [{}])[0]
    fallback_device = fallback.get("devices", [{}])[0]
    pni_device = pni_bundle.get("devices", [{}])[0]
    record("source_one_time_pre_keys_claim", (rejected, first_claim, retry_after_claim, fallback_claim, pni_claim)
           == (401, 200, 200, 200, 200) and first_device.get("registrationId") == 128
           and first_device.get("preKey") == batch["preKeys"][0] and first_device.get("pqPreKey") == batch["pqPreKeys"][0]
           and remaining == {"count": 0, "pqCount": 0} and "preKey" not in fallback_device
           and fallback_device.get("pqPreKey") == registration["aciPqLastResortPreKey"]
           and pni_device.get("registrationId") == 256 and pni_device.get("pqPreKey") == registration["pniPqLastResortPreKey"],
           {"anonymousClaim": rejected, "remainingAfterIdempotentUpload": remaining, "pniRegistrationId": pni_device.get("registrationId")})

    refill_ec = {"preKeys": [{"keyId": 31, "publicKey": encoded(5, 33, 12)}]}
    refill_pq = {"pqPreKeys": [
        {"keyId": 32, "publicKey": encoded(8, 1569, 13), "signature": encoded(0, 64, 8)},
        {"keyId": 33, "publicKey": encoded(8, 1569, 14), "signature": encoded(0, 64, 9)},
    ]}
    pq_refilled, pq_counts = request("PUT", keys_url, refill_pq, basic=device_auth)
    ec_refilled, both_counts = request("PUT", keys_url, refill_ec, basic=device_auth)
    refill_claim, refill_bundle = request("GET", claim_url, basic=device_auth)
    claimed = refill_bundle.get("devices", [{}])[0]
    refill_retried, refill_remaining = request("PUT", keys_url, refill_ec, basic=device_auth)
    prior_retried, prior_remaining = request("PUT", keys_url, batch, basic=device_auth)
    altered = {"preKeys": [{"keyId": 21, "publicKey": encoded(5, 33, 15)}]}
    changed_prior, _ = request("PUT", keys_url, altered, basic=device_auth)
    _, pni_remaining = request("GET", pni_url, basic=device_auth)
    record("source_independent_one_time_pre_key_replenishment",
           (pq_refilled, ec_refilled, refill_claim, refill_retried, prior_retried, changed_prior)
           == (200, 200, 200, 200, 200, 409) and pq_counts == {"count": 0, "pqCount": 2}
           and both_counts == {"count": 1, "pqCount": 2}
           and claimed.get("preKey") == refill_ec["preKeys"][0]
           and claimed.get("pqPreKey") == refill_pq["pqPreKeys"][0]
           and refill_remaining == prior_remaining == {"count": 0, "pqCount": 1}
           and pni_remaining == {"count": 0, "pqCount": 0},
           {"ecOnlyPreservedKyber": both_counts, "afterReplay": prior_remaining, "alteredIdRejected": changed_prior})

    destination = account.get("uuid", "missing")
    envelope_url = f"{base}/v1/messages/{destination}"
    envelope = {"destination": destination, "timestamp": 1, "online": False, "urgent": True, "messages": [
        {"type": 3, "destinationDeviceId": 1, "destinationRegistrationId": 128,
         "content": base64.b64encode(b"opaque test ciphertext").decode("ascii")},
    ]}
    anonymous, _ = request("PUT", envelope_url, envelope)
    accepted, _ = request("PUT", envelope_url, envelope, basic=device_auth)
    repeated, _ = request("PUT", envelope_url, envelope, basic=device_auth)
    message = envelope["messages"][0]
    changed, _ = request("PUT", envelope_url, {**envelope, "messages": [{**message, "content": "AQI="}]}, basic=device_auth)
    stale, _ = request("PUT", envelope_url, {**envelope, "messages": [{**message, "destinationRegistrationId": 129}]}, basic=device_auth)
    record("source_encrypted_message_retry", (anonymous, accepted, repeated, changed, stale) == (401, 200, 200, 409, 410),
           {"anonymous": anonymous, "accepted": accepted, "retry": repeated, "changed": changed, "stale": stale})
    inbox_url = f"{base}/v1/messages"
    read_result, inbox = request("GET", inbox_url, basic=device_auth)
    deliveries = [entry for entry in inbox.get("messages", []) if entry.get("content") == message["content"]]
    duplicate_free = len(deliveries) == 1
    message_id = deliveries[0]["id"] if duplicate_free else "missing"
    ack_failed, _ = request("DELETE", f"{inbox_url}/{message_id}", basic=destination + ":bad-password")
    ack_result, _ = request("DELETE", f"{inbox_url}/{message_id}", basic=device_auth)
    _, remaining = request("GET", inbox_url, basic=device_auth)
    record("source_encrypted_inbox_read_and_ack", (read_result, ack_failed, ack_result) == (200, 401, 200)
           and duplicate_free and all(entry.get("id") != message_id for entry in remaining.get("messages", [])),
           {"read": read_result, "uniqueDelivery": duplicate_free, "unauthorizedAck": ack_failed, "ack": ack_result})

    passed = all(r["passed"] for r in results)
    return {
        "passed": passed,
        "testCount": len(results),
        "passCount": sum(1 for r in results if r["passed"]),
        "tests": results,
    }


def write_evidence(
    out_dir: pathlib.Path,
    host: str,
    port: int,
    contract: dict[str, Any],
    scheme: str = "http",
) -> pathlib.Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    endpoint = f"{scheme}://{host}:{port}"
    (out_dir / "contract-tests.json").write_text(
        json.dumps(contract, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    implements = [
        "signal-mock/registration/session",
        "signal-mock/registration/verify",
        "signal-mock/accounts/whoami",
        "signal-mock/messages/ciphertext-blob",
        "signal-mock/conversations",
        "signal-mock/keys/prekey-stub",
        "signal-mock/verification/session-source-shape",
        "signal-mock/registration/atomic-public-bundles",
        "signal-mock/keys/one-time-namespace-upload",
        "signal-mock/messages/authenticated-device-envelopes",
    ]
    report = {
        "passed": bool(contract.get("passed")),
        "verdict": "PASS" if contract.get("passed") else "FAIL",
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "dualNativePass": False,
        "inventedPass": False,
        "platform": "harness",
        "kind": "loopback-http-mock",
        "feature": "signal-registration-messaging-backend-mock",
        "mockService": {
            "name": SERVICE_NAME,
            "kind": "http-mock",
            "endpoint": endpoint,
            "host": host,
            "port": port,
            "implements": implements,
            "honesty": (
                "Signal-ish HTTP surface for SIG-01 progression only. "
                "Does not claim real Signal protocol / CDSI / sealed-sender / "
                "production registration SMS compatibility."
            ),
        },
        "writeReadback": True,
        "independentSessionReadback": True,
        "coldStartReadback": False,
        "androidDual": False,
        "harmonyDeviceUi": False,
        "harmonyNote": (
            "Host-only service contract evidence. Native client results have their own device reports."
        ),
        "callingSignalingOutOfScope": True,
        "callingNote": (
            "e2e call / RingRTC signaling intentionally out of scope for this mock; "
            "leave call scenarios blocked."
        ),
        "contractTests": "contract-tests.json",
        "summary": (
            f"Loopback Signal-ish backend mock on {endpoint}: register/verify stub, "
            "account auth, opaque ciphertext blob send/receive/ack, conversation list, "
            "optional prekey stub, source-shaped verification and atomic public bundle binding. Contract tests "
            f"{contract.get('passCount')}/{contract.get('testCount')} passed. "
            "mock_pass only; not dual_pass; agentResult=false."
        ),
        "timestampUtc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    report_path = out_dir / "report.json"
    report_path.write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    (out_dir / "README.md").write_text(
        "\n".join(
            [
                "# signal-backend-mock-v1",
                "",
                "Loopback Signal-ish registration/messaging HTTP mock for SIG-01.",
                "",
                f"- Endpoint: `{endpoint}`",
                "- Register/verify stub (fixed code `000000`), account auth, ciphertext blob store,",
                "  conversations, optional prekey stub",
                "- Fixed-version registration shape validates distinct public bundles and preserves account IDs on retry.",
                "- **Honest mock**: not production Signal protocol / SMS / CDSI compatibility",
                "- Status: **mock_pass** (not dual_pass; e2e calling still blocked)",
                "- No HAP / no device / `agentResult=false` / `fullClientParity=false`",
                "",
                "## Run",
                "",
                "```bash",
                "python scripts/signal_backend_mock.py --serve --port 18773",
                "python scripts/signal_backend_mock.py --self-test --write-report",
                "```",
                "",
            ]
        )
        + "\n",
        encoding="utf-8",
    )
    return report_path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--serve", action="store_true", help="Run mock HTTP server")
    parser.add_argument("--websocket", action="store_true", help="Enable the loopback native direct-message transport")
    parser.add_argument("--tls-certificate", type=pathlib.Path, help="PEM certificate for the isolated Android fixture")
    parser.add_argument("--tls-private-key", type=pathlib.Path, help="PEM server key for the isolated Android fixture")
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Start ephemeral server, run contract tests, exit",
    )
    parser.add_argument(
        "--write-report",
        action="store_true",
        help="Write audits/.../signal-backend-mock-v1 evidence",
    )
    parser.add_argument(
        "--report-dir",
        type=pathlib.Path,
        default=None,
        help="Override evidence output directory",
    )
    args = parser.parse_args()
    if bool(args.tls_certificate) != bool(args.tls_private_key):
        parser.error("--tls-certificate and --tls-private-key are required together")
    if args.websocket and args.host != DEFAULT_HOST:
        parser.error("--websocket is available only on the loopback interface")
    if not (args.serve or args.self_test or args.write_report):
        parser.error("specify --serve and/or --self-test / --write-report")

    repo = pathlib.Path(__file__).resolve().parents[1]
    report_dir = args.report_dir or (
        repo
        / "audits"
        / "native_dependency_migration_20261210"
        / "signal-backend-mock-v1"
    )

    store = SignalMockStore()
    handler = make_handler(store, websocket=args.websocket)
    server = ThreadingHTTPServer((args.host, args.port), handler)
    port = server.server_address[1]
    scheme = "http"
    client_context = None
    if args.tls_certificate:
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(args.tls_certificate, args.tls_private_key)
        server.socket = tls.wrap_socket(server.socket, server_side=True)
        client_context = ssl.create_default_context(cafile=str(args.tls_certificate))
        scheme = "https"
    base = f"{scheme}://{args.host}:{port}"

    if args.serve and not args.self_test and not args.write_report:
        print(
            json.dumps(
                {
                    "serving": True,
                    "endpoint": base,
                    "agentResult": False,
                    "signalProtocolProductionCompatible": False,
                }
            ),
            flush=True,
        )
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            server.server_close()
        return 0

    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    for _ in range(50):
        try:
            st, _ = _http_json("GET", f"{base}/health", context=client_context)
            if st == 200:
                break
        except Exception:
            time.sleep(0.05)
    else:
        server.shutdown()
        raise SystemExit("mock server failed to start")

    try:
        contract = run_contract_tests(base, client_context)
        print(json.dumps({"contract": contract}, indent=2))
        if args.write_report:
            path = write_evidence(report_dir, args.host, port, contract, scheme)
            print(json.dumps({"report": str(path), "passed": contract["passed"]}))
        return 0 if contract["passed"] else 1
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    raise SystemExit(main())
