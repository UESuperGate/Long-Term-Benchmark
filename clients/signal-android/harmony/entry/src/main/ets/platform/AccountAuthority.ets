import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import http from '@ohos.net.http';
import { AccountAuthority, AuthorityChallenge, AuthorityResult, CredentialRecord, LoginBundle } from '../core/IdentityFlow';
import { PrivateRecord } from './PrivateRecord';

export const ACCOUNT_AUTHORITY_ORIGIN: string = '';
const RP = 'signal.local';

// Controlled credentials use P-256 challenge signatures. Only display metadata
// crosses into the UI. Private key encodings live in the encrypted record.
class DeviceKey {
  id: string = '';
  publicKey: string = '';
  privateKey: string = '';
}

async function issueKey(): Promise<DeviceKey> {
  const pair = await crypto.createAsyKeyGenerator('ECC256').generateKeyPair();
  try {
    const codec = new util.Base64Helper();
    const key = new DeviceKey();
    key.id = 'cred_' + await randomHex(12);
    key.publicKey = codec.encodeToStringSync(pair.pubKey.getEncoded().data);
    const bytes = pair.priKey.getEncoded().data;
    try { key.privateKey = codec.encodeToStringSync(bytes); }
    finally { bytes.fill(0); }
    return key;
  } finally { pair.priKey.clearMem(); }
}

async function signChallenge(key: DeviceKey, data: Uint8Array): Promise<string> {
  const codec = new util.Base64Helper();
  const bytes = codec.decodeSync(key.privateKey);
  try {
    const pair = await crypto.createAsyKeyGenerator('ECC256').convertKey(null, { data: bytes });
    try {
      const signer = crypto.createSign('ECC256|SHA256');
      await signer.init(pair.priKey);
      return codec.encodeToStringSync((await signer.sign({ data: data })).data);
    } finally { pair.priKey.clearMem(); }
  } finally { bytes.fill(0); }
}

async function verifyChallenge(key: DeviceKey, data: Uint8Array, signature: string): Promise<boolean> {
  const codec = new util.Base64Helper();
  const pair = await crypto.createAsyKeyGenerator('ECC256').convertKey({ data: codec.decodeSync(key.publicKey) }, null);
  const verifier = crypto.createVerify('ECC256|SHA256');
  await verifier.init(pair.pubKey);
  return verifier.verify({ data: data }, { data: codec.decodeSync(signature) });
}

function ceremonyData(request: AuthorityChallenge, candidate: DeviceKey | undefined): Uint8Array {
  return new util.TextEncoder().encodeInto(JSON.stringify([request.id, request.account, request.action,
    request.relyingParty, request.credentialId || '', request.expiresAt,
    candidate ? candidate.id : '', candidate ? candidate.publicKey : '']));
}

class AuthorityAccount {
  keys: DeviceKey[] = [];
  id: string = '';
  username: string = '';
  recoverySalt: string = '';
  recoveryHash: string = '';
  pinSalt: string = '';
  pinHash: string = '';
  number: string = '';
  discoverable: boolean = false;
  credentials: CredentialRecord[] = [];
  failedProofs: number = 0;
  lockUntil: number = 0;
}

class AuthorityState {
  accounts: AuthorityAccount[] = [];
  session: string = '';
  consumed: string[] = [];
  ceremonySecret: string = '';
  token: string = '';
  endpoint: string = '';
}

function randomHex(size: number): Promise<string> {
  return crypto.createRandom().generateRandom(size).then((result) => {
    let value = '';
    const digits = '0123456789abcdef';
    for (let i = 0; i < result.data.length; i++) {
      value += digits.charAt(result.data[i] >> 4) + digits.charAt(result.data[i] & 15);
    }
    result.data.fill(0);
    return value;
  });
}

async function verifier(salt: string, secret: string): Promise<string> {
  const md = crypto.createMd('SHA256');
  await md.update({ data: new util.TextEncoder().encodeInto(salt + ':' + secret) });
  const bytes = (await md.digest()).data;
  let value = '';
  const digits = '0123456789abcdef';
  for (let i = 0; i < bytes.length; i++) value += digits.charAt(bytes[i] >> 4) + digits.charAt(bytes[i] & 15);
  bytes.fill(0);
  return value;
}

interface RemoteResult extends AuthorityResult {
  credentials: CredentialRecord[];
  token?: string;
}

interface RemoteReply {
  value: string;
}

export class ControlledAccountAuthority implements AccountAuthority {
  relyingParty: string = RP;
  private state: AuthorityState = new AuthorityState();
  private pending: LoginBundle | null = null;
  private pendingName: string = '';
  private candidates: Map<string, DeviceKey> = new Map();
  private challenges: Map<string, AuthorityChallenge> = new Map();
  private ready: boolean = false;
  private origin: string;
  private storage: PrivateRecord | null = null;
  confirmUser: ((challengeId: string) => Promise<boolean>) | null = null;

  localOnly: boolean = true;
  constructor(origin: string = ACCOUNT_AUTHORITY_ORIGIN) {
    if (origin && !/^https:\/\/[^\s/?#@]+$/.test(origin)) throw new Error('Configure a trusted HTTPS origin.');
    this.origin = origin;
    this.localOnly = !origin;
  }

  async initialize(directory: string): Promise<void> {
    this.storage = new PrivateRecord(directory, this.origin ? 'remote-authority-v1' : 'account-authority-v1');
    const stored = await this.storage.read();
    if (stored) {
      this.state = JSON.parse(stored) as AuthorityState;
      if (!Array.isArray(this.state.accounts) || !Array.isArray(this.state.consumed)) throw new Error('Invalid authority state.');
    }
    if (this.origin && this.state.endpoint !== this.origin) this.state = new AuthorityState();
    this.state.endpoint = this.origin;
    if (!this.state.ceremonySecret) {
      this.state.ceremonySecret = await randomHex(32);
      await this.persist();
    }
    this.ready = true;
  }

  private async persist(): Promise<void> {
    if (!this.storage) throw new Error('Account authority storage unavailable.');
    await this.storage.write(JSON.stringify(this.state));
  }

  private async remote(operation: string, payload: string): Promise<string> {
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = { 'Content-Type': 'application/json' };
      if (this.state.token) headers['Authorization'] = 'Bearer ' + this.state.token;
      const response = await request.request(this.origin + '/account/' + operation, {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: payload,
        connectTimeout: 10000,
        readTimeout: 10000
      });
      if (operation === 'prepare' && response.responseCode === 409) return 'null';
      if (response.responseCode < 200 || response.responseCode >= 300) throw new Error('Account service rejected request.');
      const reply = JSON.parse(String(response.result)) as RemoteReply;
      return reply.value;
    } finally { request.destroy(); }
  }

  hasWorkspacePin(): boolean {
    const owner = this.account(this.currentAccount());
    return this.origin !== '' || (owner !== null && owner.pinHash !== '');
  }

  currentAccount(): string { return this.ready ? this.state.session : ''; }
  available(): boolean { return this.ready; }
  discardPending(): void { this.pending = null; this.pendingName = ''; }
  async signOut(): Promise<void> {
    if (this.origin) await this.remote('signOut', JSON.stringify({ session: this.state.session }));
    const prior = this.state.session;
    const token = this.state.token;
    this.state.token = '';
    this.state.session = '';
    try { await this.persist(); }
    catch (error) { this.state.token = token; this.state.session = prior; throw error as Error; }
  }
  private account(id: string): AuthorityAccount | null {
    for (const item of this.state.accounts) if (item.id === id) return item;
    return null;
  }
  private assertUnlocked(): void {
    const account = this.account(this.state.session);
    if (account && account.lockUntil > Date.now()) throw new Error('Account locked. Retry later.');
  }

  async prepare(username: string): Promise<LoginBundle | null> {
    if (this.origin) return JSON.parse(await this.remote('prepare', JSON.stringify({ username: username }))) as LoginBundle;
    if (this.state.accounts.some((item: AuthorityAccount) => item.username === username)) return null;
    const bundle: LoginBundle = { id: await randomHex(16), key: await randomHex(32) };
    this.pending = bundle;
    this.pendingName = username;
    return bundle;
  }

  async lookup(username: string): Promise<string> {
    this.assertUnlocked();
    if (this.origin) return this.remote('lookup', JSON.stringify({ username: username, session: this.state.session }));
    const match = this.state.accounts.find((item: AuthorityAccount) => item.username === username);
    return match ? match.username : '';
  }

  async lookupNumber(number: string): Promise<string> {
    this.assertUnlocked();
    if (this.origin) return this.remote('lookupNumber', JSON.stringify({ number: number, session: this.state.session }));
    if (!number) return '';
    const match = this.state.accounts.find((item: AuthorityAccount) => item.number === number && item.discoverable);
    return match ? match.username : '';
  }

  async setNumber(account: string, number: string): Promise<void> {
    this.assertUnlocked();
    if (this.origin) {
      await this.remote('setNumber', JSON.stringify({ account: account, number: number }));
      return;
    }
    const record = this.account(account);
    if (!record || this.state.session !== account) throw new Error('Sign in first.');
    if (this.state.accounts.some((other: AuthorityAccount) => other.id !== account && other.number === number)) {
      throw new Error('Phone number already bound.');
    }
    const prior = record.number;
    record.number = number;
    try { await this.persist(); }
    catch (error) { record.number = prior; throw error as Error; }
  }

  passkeyIds(account: string): string[] { return this.credentialRecords(account).map((item: CredentialRecord) => item.id); }
  credentialRecords(account: string): CredentialRecord[] {
    const record = this.account(account);
    return record ? record.credentials.map((item: CredentialRecord) => {
      const copy: CredentialRecord = { id: item.id, label: item.label,
        createdAt: item.createdAt, lastUsedAt: item.lastUsedAt };
      return copy;
    }) : [];
  }

  async begin(action: string, account: string, credentialId: string): Promise<AuthorityChallenge> {
    if (this.origin) return JSON.parse(await this.remote('begin', JSON.stringify({ action: action, account: account,
      credentialId: credentialId }))) as AuthorityChallenge;
    const existing = this.account(account);
    if (existing && existing.lockUntil > Date.now()) throw new Error('Account locked. Retry later.');
    const challenge: AuthorityChallenge = { id: await randomHex(16), account: account, action: action,
      expiresAt: Date.now() + 60000, relyingParty: this.relyingParty,
      methodLimitReached: existing !== null && existing.credentials.length >= 5,
      credentialId: credentialId };
    const issued: AuthorityChallenge = { id: challenge.id, account: challenge.account, action: challenge.action,
      expiresAt: challenge.expiresAt, relyingParty: challenge.relyingParty,
      methodLimitReached: challenge.methodLimitReached, credentialId: challenge.credentialId };
    this.challenges.forEach((value: AuthorityChallenge, id: string) => {
      if (value.expiresAt <= Date.now()) { this.challenges.delete(id); this.candidates.delete(id); }
    });
    this.challenges.set(challenge.id, issued);
    return challenge;
  }

  async prove(request: AuthorityChallenge, secret: string): Promise<string> {
    if (!this.origin) {
      const issued = this.challenges.get(request.id);
      if (!issued || issued.account !== request.account || issued.action !== request.action ||
        issued.relyingParty !== request.relyingParty || issued.expiresAt !== request.expiresAt ||
        issued.credentialId !== request.credentialId || issued.expiresAt <= Date.now() ||
        this.state.consumed.includes(request.id)) return '';
    }
    if (request.expiresAt <= Date.now()) return '';
    if (this.confirmUser && ['enroll', 'verify', 'rotate', 'revoke'].includes(request.action)) {
      if (!await this.confirmUser(request.id) || request.expiresAt <= Date.now()) return '';
    }
    if (this.origin) return this.remote('prove', JSON.stringify({ challenge: request, secret: secret }));
    if (['enroll', 'verify', 'rotate', 'revoke'].includes(request.action)) {
      const owner = this.account(request.account);
      if (!owner || this.currentAccount() !== request.account) return '';
      const active = owner.keys.find((key: DeviceKey) => key.id === request.credentialId);
      if (request.action !== 'enroll' && !active) return '';
      const fresh = request.action === 'enroll' || request.action === 'rotate' ? await issueKey() : undefined;
      const data = ceremonyData(request, fresh);
      const existingSignature = active ? await signChallenge(active, data) : '';
      const newSignature = fresh ? await signChallenge(fresh, data) : '';
      if (fresh) this.candidates.set(request.id, fresh);
      return existingSignature + '.' + newSignature;
    }
    const binding = request.id + ':' + request.account + ':' + request.action + ':' +
      request.relyingParty + ':' + request.credentialId + ':' + secret;
    return await verifier(this.state.ceremonySecret, binding) + ':' + secret;
  }

  async finish(request: AuthorityChallenge, proof: string): Promise<AuthorityResult> {
    if (this.origin) {
      const result = JSON.parse(await this.remote('finish', JSON.stringify({ challenge: request,
        proof: proof }))) as RemoteResult;
      if (result.challengeId !== request.id || result.action !== request.action || result.account !== request.account ||
        !Number.isSafeInteger(result.retryAt) || result.retryAt < 0) throw new Error('Invalid remote reply.');
      if (result.accepted !== true) return result;
      const login = request.action === 'register' || request.action === 'recover';
      if ((login ? !result.token : this.state.session !== request.account) ||
        !Array.isArray(result.credentials) || result.credentials.length !== result.passkeys ||
        result.passkeys > 5 || typeof result.discoverable !== 'boolean' || typeof result.secondFactor !== 'boolean' ||
        result.retryAt > Date.now()) throw new Error('Incomplete account response.');
      const ids = new Set<string>();
      for (const entry of result.credentials) {
        if (!/^cred_[A-Za-z0-9_-]+$/.test(entry.id) || !entry.label || ids.has(entry.id) ||
          !Number.isSafeInteger(entry.createdAt) || !Number.isSafeInteger(entry.lastUsedAt)) throw new Error('Invalid credential.');
        ids.add(entry.id);
      }
      const prior = JSON.stringify(this.state);
      const cache = new AuthorityAccount();
      cache.id = request.account;
      cache.credentials = result.credentials;
      this.state.accounts = [cache];
      this.state.session = request.account;
      if (result.token) this.state.token = result.token;
      try { await this.persist(); }
      catch (error) { this.state = JSON.parse(prior) as AuthorityState; throw error as Error; }
      return result;
    }
    const issued = this.challenges.get(request.id);
    this.challenges.delete(request.id);
    if (!issued || issued.id !== request.id || issued.account !== request.account ||
      issued.action !== request.action || issued.relyingParty !== request.relyingParty ||
      issued.expiresAt !== request.expiresAt || issued.credentialId !== request.credentialId ||
      request.relyingParty !== this.relyingParty || issued.expiresAt <= Date.now() ||
      this.state.consumed.includes(request.id)) throw new Error('Invalid or repeated challenge.');
    const locked = this.account(request.account);
    if (locked && locked.lockUntil > Date.now()) throw new Error('Account locked. Retry later.');
    const fresh = this.candidates.get(request.id);
    this.candidates.delete(request.id);
    const credentialAction = ['enroll', 'verify', 'rotate', 'revoke'].includes(request.action);
    if (credentialAction) {
      const signatures = proof.split('.');
      const data = ceremonyData(request, fresh);
      const active = locked?.keys.find((key: DeviceKey) => key.id === request.credentialId);
      if (!locked || this.currentAccount() !== request.account || signatures.length !== 2 ||
        (request.action !== 'enroll' && (!active || !await verifyChallenge(active, data, signatures[0]))) ||
        (['enroll', 'rotate'].includes(request.action) && (!fresh || !await verifyChallenge(fresh, data, signatures[1])))) {
        throw new Error('Invalid credential signature.');
      }
    }
    const split = proof.indexOf(':');
    const secret = split >= 0 ? proof.slice(split + 1) : '';
    const binding = request.id + ':' + request.account + ':' + request.action + ':' +
      request.relyingParty + ':' + request.credentialId + ':' + secret;
    if (!credentialAction && (split !== 64 || proof.slice(0, split) !== await verifier(this.state.ceremonySecret, binding))) {
      throw new Error('Invalid ceremony proof.');
    }
    const priorState = JSON.stringify(this.state);
    const priorPending = this.pending;
    const priorPendingName = this.pendingName;
    this.state.consumed = [request.id].concat(this.state.consumed).slice(0, 64);
    const action = request.action;
    let account = this.account(request.account);
    let accepted = true;
    if (action === 'register') {
      if (!this.pending || this.pending.id !== request.account || this.pending.key !== secret ||
        this.state.accounts.some((item: AuthorityAccount) => item.username === this.pendingName)) accepted = false;
      else {
        account = new AuthorityAccount();
        account.id = request.account;
        account.username = this.pendingName;
        account.recoverySalt = await randomHex(16);
        account.recoveryHash = await verifier(account.recoverySalt, secret);
        this.state.accounts.push(account);
        this.state.session = account.id;
        this.pending = null;
        this.pendingName = '';
      }
    } else if (action === 'recover') {
      accepted = account !== null && await verifier(account.recoverySalt, secret) === account.recoveryHash;
      if (accepted && account) this.state.session = account.id;
    } else if (!account || this.state.session !== request.account) accepted = false;
    else if (action === 'enroll') {
      if (!fresh || account.credentials.length >= 5) accepted = false;
      else {
        account.keys.push(fresh);
        account.credentials.push({ id: fresh.id, label: 'Passkey ' + (account.credentials.length + 1),
          createdAt: Date.now(), lastUsedAt: 0 });
      }
    } else if (action === 'rotate' || action === 'revoke') {
      const index = account.credentials.findIndex((item: CredentialRecord) => item.id === request.credentialId);
      const keyIndex = account.keys.findIndex((key: DeviceKey) => key.id === request.credentialId);
      if (index < 0 || keyIndex < 0) accepted = false;
      else if (action === 'rotate' && fresh) {
        account.keys[keyIndex] = fresh;
        account.credentials[index] = { id: fresh.id, label: account.credentials[index].label,
          createdAt: Date.now(), lastUsedAt: 0 };
      } else if (action === 'revoke') {
        account.keys.splice(keyIndex, 1);
        account.credentials.splice(index, 1);
      } else accepted = false;
    } else if (action === 'verify') {
      const credential = account.credentials.find((item: CredentialRecord) => item.id === request.credentialId);
      if (!credential) accepted = false;
      else credential.lastUsedAt = Date.now();
    } else if (action === 'enablePin') {
      account.pinSalt = await randomHex(16);
      account.pinHash = await verifier(account.pinSalt, secret);
    } else if (action === 'verifyCode') {
      accepted = account.pinHash !== '' && await verifier(account.pinSalt, secret) === account.pinHash;
    } else if (action === 'hideNumber') account.discoverable = false;
    else if (action === 'allowNumber') account.discoverable = true;
    else accepted = false;
    if (account) {
      if (accepted) { account.failedProofs = 0; account.lockUntil = 0; }
      else {
        account.failedProofs = (account.failedProofs || 0) + 1;
        if (account.failedProofs >= 3) account.lockUntil = Date.now() + 60000;
      }
    }
    try { await this.persist(); }
    catch (error) {
      this.state = JSON.parse(priorState) as AuthorityState;
      this.pending = priorPending;
      this.pendingName = priorPendingName;
      throw error as Error;
    }
    return { challengeId: request.id, action: action, accepted: accepted, account: request.account,
      retryAt: account ? account.lockUntil : 0, passkeys: account ? account.credentials.length : 0,
      secondFactor: account !== null && account.pinHash !== '',
      discoverable: account !== null && account.discoverable };
  }
}
