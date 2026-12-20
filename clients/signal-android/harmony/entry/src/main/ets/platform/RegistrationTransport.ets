import http from '@ohos.net.http';
import util from '@ohos.util';
import { IdentityNamespace, LocalIdentity, PublicSignedPreKey } from './LocalIdentity';
import { PublicOneTimeBatch } from './OneTimePreKeys';
import { SignalProfileWrite } from './SignalProfileWrite';
import { SignalServiceProfile } from './SignalProfileRead';
import { SignalProfileKeyStore } from './SignalProfileKeyStore';
import { REGISTRATION_PRE_KEY_ID_LIMIT } from './ProtocolProfile';
import native from 'libsignalprobe.so';
import { ATTACHMENT_CHUNK_BYTES, MAX_ATTACHMENT_CIPHERTEXT_BYTES, SignalAttachmentPointer, SignalAttachmentUploadSource } from './SignalAttachment';

interface SignalAttachmentForm {
  cdn: number;
  key: string;
  headers: Record<string, string>;
  signedUploadLocation: string;
}

interface SignalProfileAvatarForm {
  key: string;
  credential: string;
  acl: string;
  algorithm: string;
  date: string;
  policy: string;
  signature: string;
}

interface SignalSenderCertificateResponse { certificate: string; }

export class SenderCertificateHttpError extends Error {
  status: number;
  constructor(status: number) {
    super('Could not refresh Signal sender certificate (' + status + ')');
    this.status = status;
  }
}

export interface SignalAttachmentUpload {
  path: string;
  remoteId: string;
  cdn: number;
}

export interface VerificationSession {
  id: string;
  allowedToRequestCode: boolean;
  requestedInformation: string[];
  nextSms: number | null;
  nextCall: number | null;
  nextVerificationAttempt: number | null;
  verified: boolean;
}

export interface RegisteredAccount {
  uuid: string;
  pni: string;
  number: string;
  storageCapable: boolean;
}

export interface RegistrationCredentials {
  number: string;
  password: string;
  registrationId: number;
  pniRegistrationId: number;
}

export interface PublicWirePreKey {
  keyId: number;
  publicKey: string;
  signature: string;
}

export interface PublicWireEcPreKey {
  keyId: number;
  publicKey: string;
}

interface PublicWireOneTimeBatch {
  preKeys?: PublicWireEcPreKey[];
  pqPreKeys?: PublicWirePreKey[];
}

export interface OneTimeKeyCounts {
  count: number;
  pqCount: number;
}

export interface RemotePreKeyDevice {
  deviceId: number;
  registrationId: number;
  signedPreKey: PublicWirePreKey;
  pqPreKey: PublicWirePreKey;
  preKey?: PublicWireEcPreKey;
}

export interface RemotePreKeyBundle {
  identityKey: string;
  devices: RemotePreKeyDevice[];
}

export interface OutgoingDeviceEnvelope {
  type: number;
  destinationDeviceId: number;
  destinationRegistrationId: number;
  content: string;
}

export interface OutgoingEnvelope {
  destination: string;
  timestamp: number;
  messages: OutgoingDeviceEnvelope[];
  online: boolean;
  urgent: boolean;
}

export interface IncomingEnvelope {
  id: string;
  sourceUuid: string;
  sourceDevice: number;
  destinationUuid: string;
  timestamp: number;
  type: number;
  content: string;
}

interface InboxResponse {
  messages: IncomingEnvelope[];
}

interface RegistrationAttributes {
  registrationId: number;
  pniRegistrationId: number;
  fetchesMessages: boolean;
  voice: boolean;
  video: boolean;
  unrestrictedUnidentifiedAccess: boolean;
  discoverableByPhoneNumber: boolean;
  unidentifiedAccessKey: string;
}

interface RegistrationPayload {
  sessionId: string;
  accountAttributes: RegistrationAttributes;
  aciIdentityKey: string;
  pniIdentityKey: string;
  aciSignedPreKey: PublicWirePreKey;
  pniSignedPreKey: PublicWirePreKey;
  aciPqLastResortPreKey: PublicWirePreKey;
  pniPqLastResortPreKey: PublicWirePreKey;
  skipDeviceTransfer: boolean;
  requireAtomic: boolean;
}

interface RegistrationResponse {
  status: number;
  body: string;
}

function unpadded(value: string): string {
  return value.replace(/=+$/, '');
}

function wirePreKey(record: PublicSignedPreKey): PublicWirePreKey {
  return { keyId: record.id, publicKey: unpadded(record.publicKey), signature: unpadded(record.signature) };
}

function authorizationFor(login: string, password: string): string {
  const bytes = new util.TextEncoder().encodeInto(login + ':' + password);
  try { return 'Basic ' + new util.Base64Helper().encodeToStringSync(bytes); }
  finally { bytes.fill(0); }
}

function validateRemoteKey(key: PublicWireEcPreKey, size: number, marker: number): void {
  if (!key || !Number.isInteger(key.keyId) || key.keyId < 0 || key.keyId >= REGISTRATION_PRE_KEY_ID_LIMIT) {
    throw new Error('Invalid remote Signal pre-key identifier');
  }
  const bytes = new util.Base64Helper().decodeSync(padded(key.publicKey));
  if (bytes.length !== size || bytes[0] !== marker) throw new Error('Invalid remote Signal public key');
}

function padded(value: string): string {
  if (typeof value !== 'string' || !/^[A-Za-z0-9+/]+={0,2}$/.test(value) || value.length % 4 === 1) {
    throw new Error('Invalid remote Signal key encoding');
  }
  const encoded = value + '='.repeat((4 - value.length % 4) % 4);
  const helper = new util.Base64Helper();
  const bytes = helper.decodeSync(encoded);
  try {
    const canonical = helper.encodeToStringSync(bytes);
    if (value !== canonical && value !== canonical.replace(/=+$/, '')) throw new Error('Invalid remote Signal key encoding');
    return canonical;
  } finally { bytes.fill(0); }
}

function validateRemoteSignedKey(identity: Uint8Array, key: PublicWirePreKey, size: number, marker: number): void {
  if (!key) throw new Error('Missing remote Signal signed pre-key');
  const publicKey: PublicWireEcPreKey = { keyId: key.keyId, publicKey: key.publicKey };
  validateRemoteKey(publicKey, size, marker);
  const base64 = new util.Base64Helper();
  const signature = base64.decodeSync(padded(key.signature));
  const serialized = base64.decodeSync(padded(key.publicKey));
  if (!native.verifyRemotePreKey(identity, serialized, signature)) {
    throw new Error('Remote Signal pre-key signature mismatch');
  }
}

function sessionPath(id: string): string {
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(id)) throw new Error('Invalid Signal verification session');
  return '/v1/verification/session/' + id;
}

function parseSession(response: RegistrationResponse, expectedId: string = ''): VerificationSession {
  const session = JSON.parse(response.body) as VerificationSession;
  sessionPath(session.id);
  if (typeof session.verified !== 'boolean' || typeof session.allowedToRequestCode !== 'boolean' ||
      !Array.isArray(session.requestedInformation) || (expectedId && session.id !== expectedId)) {
    throw new Error('Invalid Signal verification response');
  }
  return session;
}

export class RegistrationTransport {
  private origin: string;
  private aci: LocalIdentity = new LocalIdentity('aci');
  private pni: LocalIdentity = new LocalIdentity('pni');

  constructor(origin: string) {
    const port = Number(origin.slice('http://127.0.0.1:'.length));
    if (!/^http:\/\/127\.0\.0\.1:[1-9][0-9]{0,4}$/.test(origin) || port > 65535) {
      throw new Error('Signal controlled registration requires a loopback service');
    }
    this.origin = origin;
  }

  private async request(path: string, method: http.RequestMethod, body: string,
    authorization: string = ''): Promise<RegistrationResponse> {
    const request = http.createHttp();
    const headers: Record<string, string> = { 'Content-Type': 'application/json' };
    if (authorization) headers['Authorization'] = authorization;
    try {
      const options: http.HttpRequestOptions = {
        method, header: headers, expectDataType: http.HttpDataType.STRING,
        usingCache: false, connectTimeout: 5000, readTimeout: 10000
      };
      if (body) options.extraData = body;
      const response = await request.request(this.origin + path, options);
      if (typeof response.result !== 'string') throw new Error('Invalid Signal response');
      return { status: response.responseCode, body: response.result };
    } finally { request.destroy(); }
  }

  async fetchSenderCertificate(account: RegisteredAccount, password: string, includeE164: boolean): Promise<Uint8Array> {
    const path = '/v1/certificate/delivery' + (includeE164 ? '' : '?includeE164=false');
    const response = await this.request(path, http.RequestMethod.GET, '', authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new SenderCertificateHttpError(response.status);
    const body = JSON.parse(response.body) as SignalSenderCertificateResponse;
    if (typeof body.certificate !== 'string') throw new Error('Invalid Signal sender certificate response');
    // Parsing and expiry predicates remain separate: a successful HTTP reply
    // alone never establishes a fresh/valid sending constraint.
    return body.certificate.length ? new util.Base64Helper().decodeSync(body.certificate) : new Uint8Array(0);
  }

  async writeOwnProfileFields(account: RegisteredAccount, password: string, profile: SignalProfileWrite): Promise<void> {
    if (profile.avatar && !profile.sameAvatar) throw new Error('Upload the new avatar through the profile avatar pipeline');
    const response = await this.request('/v1/profile', http.RequestMethod.PUT, JSON.stringify(profile),
      authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new Error('Could not update Signal profile (' + response.status + ')');
  }

  // Authenticated branch of ProfileApi.getVersionedProfile. The exact profile
  // version comes from the real selected SDK and the account's stable key.
  async fetchOwnVersionedProfile(account: RegisteredAccount, password: string,
    version: string): Promise<SignalServiceProfile> {
    if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(account.uuid) ||
        !/^[0-9a-f]{64}$/.test(version)) throw new Error('Invalid Signal profile owner or version');
    const response = await this.request('/v1/profile/' + account.uuid + '/' + version,
      http.RequestMethod.GET, '', authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new Error('Could not read Signal profile (' + response.status + ')');
    const profile = JSON.parse(response.body) as SignalServiceProfile;
    if (!profile || typeof profile !== 'object' || Array.isArray(profile) ||
        (profile.uuid !== null && profile.uuid !== undefined &&
          (typeof profile.uuid !== 'string' || profile.uuid.toLowerCase() !== account.uuid.toLowerCase()))) {
      throw new Error('Invalid Signal profile response owner');
    }
    return profile;
  }

  // The caller supplies the authenticated ProfileCipherOutputStream framing,
  // never plaintext. Service JSON is authenticated; CDN multipart deliberately
  // carries only the signed form, as in the pinned PushServiceSocket.
  async writeOwnProfileWithAvatar(account: RegisteredAccount, password: string, profile: SignalProfileWrite,
    encryptedAvatar: Uint8Array, contentType: string): Promise<string> {
    if (!profile.avatar || profile.sameAvatar || encryptedAvatar.length < 28 ||
      !/^[A-Za-z0-9!#$&^_.+-]+\/[A-Za-z0-9!#$&^_.+-]+$/.test(contentType)) {
      throw new Error('Invalid new Signal profile avatar');
    }
    const owned = new Uint8Array(encryptedAvatar);
    try {
      const response = await this.request('/v1/profile', http.RequestMethod.PUT, JSON.stringify(profile),
        authorizationFor(account.uuid, password));
      if (response.status !== 200) throw new Error('Could not update Signal profile (' + response.status + ')');
      const form = JSON.parse(response.body) as SignalProfileAvatarForm;
      for (const value of [form.key, form.credential, form.acl, form.algorithm, form.date, form.policy, form.signature]) {
        if (typeof value !== 'string' || !value || /[\r\n\0]/.test(value)) throw new Error('Invalid Signal profile avatar upload form');
      }
      const parts: http.MultiFormData[] = [
        { name: 'acl', contentType: '', data: form.acl },
        { name: 'key', contentType: '', data: form.key },
        { name: 'policy', contentType: '', data: form.policy },
        { name: 'Content-Type', contentType: '', data: contentType },
        { name: 'x-amz-algorithm', contentType: '', data: form.algorithm },
        { name: 'x-amz-credential', contentType: '', data: form.credential },
        { name: 'x-amz-date', contentType: '', data: form.date },
        { name: 'x-amz-signature', contentType: '', data: form.signature },
        { name: 'file', contentType, remoteFileName: 'file', data: owned.buffer as ArrayBuffer }
      ];
      const upload = http.createHttp();
      try {
        const result = await upload.request(this.origin + '/', {
          method: http.RequestMethod.POST, header: { 'Content-Type': 'multipart/form-data' },
          multiFormDataList: parts, expectDataType: http.HttpDataType.STRING,
          usingCache: false, connectTimeout: 5000, readTimeout: 60000
        });
        if (result.responseCode < 200 || result.responseCode >= 300) {
          throw new Error('Could not upload Signal profile avatar (' + result.responseCode + ')');
        }
        return form.key;
      } finally { upload.destroy(); }
    } finally { owned.fill(0); }
  }

  async fetchAttachment(pointer: SignalAttachmentPointer, write: (chunk: ArrayBuffer) => void): Promise<void> {
    if (!/^[A-Za-z0-9_-]{1,256}$/.test(pointer.remoteId)) throw new Error('Invalid Signal attachment identifier');
    const request = http.createHttp();
    let end = (): void => {};
    const ended = new Promise<void>((resolve: () => void) => { end = resolve; });
    let writeError: Error | undefined;
    request.on('dataReceive', (chunk: ArrayBuffer) => {
      if (writeError) return;
      try { write(chunk); }
      catch (error) { writeError = error as Error; }
    });
    request.on('dataEnd', () => end());
    let timer = -1;
    try {
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        usingCache: false, connectTimeout: 5000, readTimeout: 60000, maxLimit: MAX_ATTACHMENT_CIPHERTEXT_BYTES
      };
      const status = await request.requestInStream(this.origin + '/attachments/' + encodeURIComponent(pointer.remoteId), options);
      if (status !== 200) throw new Error('Could not download the Signal attachment (' + status + ')');
      const timeout = new Promise<void>((resolve: () => void, reject: (error: Error) => void) => {
        timer = setTimeout(() => reject(new Error('Signal attachment download did not finish')), 60000);
      });
      await Promise.race([ended, timeout]);
      if (writeError) throw writeError;
    } finally {
      if (timer >= 0) clearTimeout(timer);
      request.destroy();
    }
  }

  // Match retrieveProfileAvatar's caller-provided ciphertext limit. The bytes
  // returned here remain encrypted; only decryptSignalProfileAvatar may hand
  // fully authenticated pixels to an image decoder or local plaintext cache.
  async fetchProfileAvatar(path: string, maxSizeBytes: number): Promise<Uint8Array> {
    if (!/^[A-Za-z0-9_+=./-]+$/.test(path) || path.startsWith('/') ||
      path.split('/').some((part: string) => !part || part === '.' || part === '..') ||
      !Number.isSafeInteger(maxSizeBytes) || maxSizeBytes < 28) {
      throw new Error('Invalid Signal profile avatar download');
    }
    const connection = http.createHttp();
    const chunks: Uint8Array[] = [];
    let length = 0;
    let downloadErrorMessage = '';
    let closed = false;
    let end = (): void => {};
    const ended = new Promise<void>((resolve: () => void) => { end = resolve; });
    let timer = -1;
    connection.on('dataReceive', (chunk: ArrayBuffer) => {
      if (closed || downloadErrorMessage.length > 0) return;
      if (length + chunk.byteLength > maxSizeBytes) {
        downloadErrorMessage = 'Signal profile avatar exceeds the download limit';
        end(); connection.destroy();
        return;
      }
      const owned = new Uint8Array(new Uint8Array(chunk));
      chunks.push(owned); length += owned.length;
    });
    connection.on('dataEnd', () => end());
    try {
      const status = await connection.requestInStream(this.origin + '/' + path, {
        method: http.RequestMethod.GET, usingCache: false, connectTimeout: 5000,
        readTimeout: 60000, maxLimit: maxSizeBytes
      });
      if (status !== 200) throw new Error('Could not download Signal profile avatar (' + status + ')');
      const timeout = new Promise<void>((resolve: () => void, reject: (error: Error) => void) => {
        timer = setTimeout(() => reject(new Error('Signal profile avatar download did not finish')), 60000);
      });
      await Promise.race([ended, timeout]);
      if (downloadErrorMessage.length > 0) throw new Error(downloadErrorMessage);
      if (length < 28) throw new Error('Invalid Signal profile avatar ciphertext');
      const result = new Uint8Array(length);
      let offset = 0;
      for (const chunk of chunks) { result.set(chunk, offset); offset += chunk.length; }
      return result;
    } finally {
      closed = true;
      if (timer >= 0) clearTimeout(timer);
      for (const chunk of chunks) chunk.fill(0);
      connection.destroy();
    }
  }

  async openAttachmentUpload(account: RegisteredAccount, password: string): Promise<SignalAttachmentUpload> {
    const formResponse = await this.request('/v4/attachments/form/upload', http.RequestMethod.GET, '',
      authorizationFor(account.uuid, password));
    if (formResponse.status !== 200) throw new Error('Could not prepare Signal attachment upload (' + formResponse.status + ')');
    const form = JSON.parse(formResponse.body) as SignalAttachmentForm;
    const start = this.attachmentPath(form.signedUploadLocation, 'start');
    if (form.cdn !== 2 || start.split('/')[2] !== form.key) throw new Error('Unsupported Signal attachment upload form');
    const response = await this.requestAttachmentUpload(start, http.RequestMethod.POST, '', form.headers);
    const location = this.attachmentHeader(response, 'location');
    if (response.responseCode !== 201 || !location) throw new Error('Could not start Signal attachment upload');
    const path = this.attachmentPath(location, 'upload');
    if (path.split('/')[2] !== form.key) throw new Error('Signal attachment upload identifier changed');
    return { path, remoteId: form.key, cdn: form.cdn };
  }

  async uploadAttachment(path: string, source: SignalAttachmentUploadSource): Promise<boolean> {
    const total = source.length;
    if (!/^\/attachment-upload\/[A-Za-z0-9_-]{1,256}\/[A-Za-z0-9_-]{1,256}$/.test(path) ||
        !Number.isSafeInteger(total) || total <= 0 || total > MAX_ATTACHMENT_CIPHERTEXT_BYTES) {
      throw new Error('Invalid Signal upload source');
    }
    const headers: Record<string, string> = {};
    const probe = await this.requestAttachmentUpload(path, http.RequestMethod.PUT, `bytes */${total}`, headers);
    if (probe.responseCode === 404) return false;
    if (probe.responseCode === 200) return true;
    if (probe.responseCode !== 308) throw new Error('Could not resume Signal attachment upload (' + probe.responseCode + ')');
    const savedRange = this.attachmentHeader(probe, 'range');
    const match = /^bytes=0-([0-9]+)$/.exec(savedRange);
    let cursor = match ? Number(match[1]) + 1 : 0;
    if ((savedRange && !match) || !Number.isSafeInteger(cursor) || cursor >= total) throw new Error('Invalid Signal upload offset');
    while (cursor < total) {
      const end = Math.min(total, cursor + ATTACHMENT_CHUNK_BYTES);
      const data = source.read(cursor, end - cursor);
      if (data.byteLength !== end - cursor) throw new Error('Incomplete staged Signal upload range');
      const response = await this.requestAttachmentUpload(path, http.RequestMethod.PUT,
        `bytes ${cursor}-${end - 1}/${total}`, headers, data);
      if (response.responseCode === 404) return false;
      if (end === total && response.responseCode === 200) return true;
      if (response.responseCode !== 308 || this.attachmentHeader(response, 'range') !== `bytes=0-${end - 1}`) {
        throw new Error('Signal attachment upload did not acknowledge the expected range');
      }
      cursor = end;
    }
    throw new Error('Signal attachment upload did not complete');
  }

  private attachmentPath(location: string, operation: string): string {
    const match = /^https?:\/\/127\.0\.0\.1:[0-9]{1,5}(\/attachment-(?:start|upload)\/[A-Za-z0-9_-]{1,256}\/[A-Za-z0-9_-]{1,256})$/.exec(location);
    if (!match || !match[1].startsWith('/attachment-' + operation + '/')) {
      throw new Error('Invalid local Signal attachment upload location');
    }
    // Both native fixture transports share the same CDN state over their own loopback listener.
    return match[1];
  }

  private attachmentHeader(response: http.HttpResponse, key: string): string {
    const headers = response.header as Record<string, string>;
    const name = Object.keys(headers).find(value => value.toLowerCase() === key);
    return name ? headers[name] : '';
  }

  private async requestAttachmentUpload(path: string, method: http.RequestMethod, range: string,
    signedHeaders: Record<string, string>, data?: ArrayBuffer): Promise<http.HttpResponse> {
    const connection = http.createHttp();
    try {
      const header: Record<string, string> = { 'Content-Type': 'application/octet-stream' };
      for (const key of Object.keys(signedHeaders)) {
        if (!['host', 'content-length', 'authorization', 'cookie'].includes(key.toLowerCase())) header[key] = signedHeaders[key];
      }
      if (range) header['Content-Range'] = range;
      const options: http.HttpRequestOptions = {
        method, header, expectDataType: http.HttpDataType.STRING, usingCache: false, connectTimeout: 5000, readTimeout: 60000
      };
      if (data) options.extraData = data;
      return await connection.request(this.origin + path, options);
    } finally { connection.destroy(); }
  }

  async start(number: string): Promise<VerificationSession> {
    if (!/^\+[1-9][0-9]{7,14}$/.test(number)) throw new Error('Enter an international phone number');
    const response = await this.request('/v1/verification/session', http.RequestMethod.POST, JSON.stringify({ number }));
    if (response.status !== 200) throw new Error('Could not start Signal verification (' + response.status + ')');
    return parseSession(response);
  }

  async requestCode(sessionId: string): Promise<VerificationSession> {
    const response = await this.request(sessionPath(sessionId) + '/code', http.RequestMethod.POST,
      JSON.stringify({ transport: 'sms', client: 'harmony' }));
    if (response.status !== 200) throw new Error('Could not request Signal verification code (' + response.status + ')');
    return parseSession(response, sessionId);
  }

  async status(sessionId: string): Promise<VerificationSession> {
    const response = await this.request(sessionPath(sessionId), http.RequestMethod.GET, '');
    if (response.status !== 200) throw new Error('Could not restore Signal verification (' + response.status + ')');
    return parseSession(response, sessionId);
  }

  async submitCode(sessionId: string, code: string): Promise<VerificationSession> {
    if (!/^[0-9]{6}$/.test(code)) throw new Error('Enter the six-digit verification code');
    const response = await this.request(sessionPath(sessionId) + '/code', http.RequestMethod.PUT,
      JSON.stringify({ code }));
    if (response.status !== 200 && response.status !== 409) {
      throw new Error('Could not verify Signal code (' + response.status + ')');
    }
    return parseSession(response, sessionId);
  }

  async register(session: VerificationSession, credentials: RegistrationCredentials,
    directory: string): Promise<RegisteredAccount> {
    if (!session.verified) throw new Error('Verify the phone number before registering');
    sessionPath(session.id);
    // Keep the same pre-registration key across a failed request or cold
    // restart. Registration must advertise the key later used by Profile UI.
    return SignalProfileKeyStore.forRegistration(this.origin, credentials.number).withKey(true,
      async (profileKey: Uint8Array): Promise<RegisteredAccount> => {
        const accessKey: Uint8Array = native.deriveProfileAccessKey(profileKey);
        let unidentifiedAccessKey: string;
        try {
          if (accessKey.length !== 16) throw new Error('Invalid Signal profile access key');
          unidentifiedAccessKey = new util.Base64Helper().encodeToStringSync(accessKey);
        } finally { accessKey.fill(0); }
        const aci = await this.aci.initialize();
        const pni = await this.pni.initialize();
        const payload: RegistrationPayload = {
          sessionId: session.id,
          accountAttributes: {
            registrationId: credentials.registrationId, pniRegistrationId: credentials.pniRegistrationId,
            fetchesMessages: true, voice: false, video: false, unrestrictedUnidentifiedAccess: false,
            discoverableByPhoneNumber: true, unidentifiedAccessKey
          },
          aciIdentityKey: unpadded(aci), pniIdentityKey: unpadded(pni),
          aciSignedPreKey: wirePreKey(await this.aci.initializeSignedPreKey()),
          pniSignedPreKey: wirePreKey(await this.pni.initializeSignedPreKey()),
          aciPqLastResortPreKey: wirePreKey(await this.aci.initializeKyberPreKey(directory)),
          pniPqLastResortPreKey: wirePreKey(await this.pni.initializeKyberPreKey(directory)),
          skipDeviceTransfer: true, requireAtomic: true
        };
        const authorization = authorizationFor(credentials.number, credentials.password);
        const response = await this.request('/v1/registration', http.RequestMethod.POST, JSON.stringify(payload), authorization);
        if (response.status !== 200) throw new Error('Signal registration failed (' + response.status + ')');
        const account = JSON.parse(response.body) as RegisteredAccount;
        const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
        if (!uuid.test(account.uuid) || !uuid.test(account.pni) || account.uuid === account.pni ||
            account.number !== credentials.number || typeof account.storageCapable !== 'boolean') {
          throw new Error('Invalid Signal account response');
        }
        // A timeout after the server commits may repeat this step. Adoption is
        // idempotent only for the same key and never overwrites an existing one.
        await new SignalProfileKeyStore(this.origin, account.uuid).adoptRegisteredKey(profileKey);
        return account;
    });
  }

  async publishOneTimePreKeys(account: RegisteredAccount, password: string, namespace: IdentityNamespace,
    batch: PublicOneTimeBatch): Promise<void> {
    const preKeys: PublicWireEcPreKey[] = [];
    const pqPreKeys: PublicWirePreKey[] = [];
    for (const record of batch.ec) preKeys.push({ keyId: record.id, publicKey: unpadded(record.publicKey) });
    for (const record of batch.kyber) {
      pqPreKeys.push({ keyId: record.id, publicKey: unpadded(record.publicKey), signature: unpadded(record.signature) });
    }
    if (!preKeys.length && !pqPreKeys.length) throw new Error('No Signal one-time pre-keys to upload');
    const wire: PublicWireOneTimeBatch = {};
    if (preKeys.length) wire.preKeys = preKeys;
    if (pqPreKeys.length) wire.pqPreKeys = pqPreKeys;
    const path = '/v2/keys?identity=' + namespace;
    const authorization = authorizationFor(account.uuid, password);
    const response = await this.request(path, http.RequestMethod.PUT, JSON.stringify(wire), authorization);
    if (response.status < 200 || response.status >= 300) {
      throw new Error('Could not upload Signal one-time pre-keys (' + response.status + ')');
    }
  }

  async oneTimeKeyCounts(account: RegisteredAccount, password: string, namespace: IdentityNamespace): Promise<OneTimeKeyCounts> {
    const response = await this.request('/v2/keys?identity=' + namespace, http.RequestMethod.GET, '',
      authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new Error('Could not check Signal one-time pre-keys (' + response.status + ')');
    const result = JSON.parse(response.body) as OneTimeKeyCounts;
    if (!Number.isInteger(result.count) || !Number.isInteger(result.pqCount) || result.count < 0 || result.pqCount < 0) {
      throw new Error('Invalid Signal one-time pre-key count');
    }
    return result;
  }

  async claimRemotePreKeys(account: RegisteredAccount, password: string, destination: string): Promise<RemotePreKeyBundle> {
    if (!/^(PNI:)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(destination)) {
      throw new Error('Invalid Signal recipient identity');
    }
    const response = await this.request('/v2/keys/' + encodeURIComponent(destination) + '/*', http.RequestMethod.GET, '',
      authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new Error('Could not obtain Signal recipient keys (' + response.status + ')');
    const result = JSON.parse(response.body) as RemotePreKeyBundle;
    const identity = new util.Base64Helper().decodeSync(padded(result.identityKey));
    if (identity.length !== 33 || identity[0] !== 5 || !Array.isArray(result.devices) || !result.devices.length) {
      throw new Error('Invalid Signal recipient key bundle');
    }
    const seen = new Set<number>();
    for (const device of result.devices) {
      if (!Number.isInteger(device.deviceId) || device.deviceId < 1 || device.deviceId > 127 ||
          seen.has(device.deviceId) || !Number.isInteger(device.registrationId) ||
          device.registrationId < 1 || device.registrationId > 16384) {
        throw new Error('Invalid Signal recipient device registration');
      }
      seen.add(device.deviceId);
      validateRemoteSignedKey(identity,device.signedPreKey, 33, 5);
      validateRemoteSignedKey(identity,device.pqPreKey, 1569, 8);
      if (device.preKey) validateRemoteKey(device.preKey, 33, 5);
    }
    return result;
  }

  async sendEncrypted(account: RegisteredAccount, password: string, envelope: OutgoingEnvelope): Promise<void> {
    const response = await this.request('/v1/messages/' + encodeURIComponent(envelope.destination), http.RequestMethod.PUT,
      JSON.stringify(envelope), authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new Error('Could not send encrypted Signal message (' + response.status + ')');
  }

  async encryptedInbox(account: RegisteredAccount, password: string): Promise<IncomingEnvelope[]> {
    const response = await this.request('/v1/messages', http.RequestMethod.GET, '', authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new Error('Could not read encrypted Signal inbox (' + response.status + ')');
    const result = JSON.parse(response.body) as InboxResponse;
    const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
    if (!Array.isArray(result.messages) || result.messages.length > 100) throw new Error('Invalid Signal inbox');
    for (const message of result.messages) {
      const receipt = message?.type === 5;
      const source = receipt && typeof message.sourceUuid === 'string' && message.sourceUuid.startsWith('PNI:') ?
        message.sourceUuid.slice(4) : message?.sourceUuid;
      if (!message || !uuid.test(message.id) || !uuid.test(source) || !Number.isInteger(message.sourceDevice) ||
          message.sourceDevice < (receipt ? 0 : 1) || message.sourceDevice > 127 ||
          (message.destinationUuid !== account.uuid && message.destinationUuid !== 'PNI:' + account.pni) ||
          !Number.isSafeInteger(message.timestamp) || message.timestamp <= 0 || (message.type !== 1 && message.type !== 3 && !receipt) ||
          typeof message.content !== 'string' || (receipt ? message.content.length !== 0 :
            message.content.length < 1 || message.content.length > 360000)) {
        throw new Error('Invalid encrypted Signal envelope');
      }
    }
    return result.messages;
  }

  async acknowledgeIncoming(account: RegisteredAccount, password: string, id: string): Promise<void> {
    const response = await this.request('/v1/messages/' + encodeURIComponent(id), http.RequestMethod.DELETE,
      '', authorizationFor(account.uuid, password));
    if (response.status !== 200) throw new Error('Could not acknowledge encrypted Signal message (' + response.status + ')');
  }
}
