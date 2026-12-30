// Source anchors: UsernameUtil, AccountIdFormat, AccountEntropyPool.
// These checks validate syntax only. The service owns uniqueness and verification.
const DIGITS = '0123456789';
const LETTERS = 'abcdefghijklmnopqrstuvwxyz';

function alphabet(value: string, valid: string): boolean {
  for (let i = 0; i < value.length; i++) {
    if (!valid.includes(value.charAt(i))) return false;
  }
  return true;
}

export function completeUsername(raw: string): string {
  let name = raw.trim();
  if (name.startsWith('@')) name = name.slice(1);
  const parts = name.split('.');
  const nick = parts[0];
  if (nick.length < 3 || nick.length > 32 || DIGITS.includes(nick.charAt(0)) ||
    !alphabet(nick, LETTERS + LETTERS.toUpperCase() + DIGITS + '_')) return '';
  if (parts.length !== 2) return '';
  const suffix = parts[1];
  if (suffix.length < 2 || suffix.length > 9 || !alphabet(suffix, DIGITS) ||
    Number(suffix) === 0 || (suffix.length > 2 && suffix.startsWith('0'))) return '';
  return name.toLowerCase();
}

function unformat(raw: string): string {
  let out = '';
  for (let i = 0; i < raw.length; i++) {
    const c = raw.charAt(i);
    if (c !== '-' && c.trim().length > 0) out += c;
  }
  return out.toLowerCase();
}

export function accountId(raw: string): string {
  const value = unformat(raw);
  return value.length === 32 && alphabet(value, DIGITS + 'abcdef') ? value : '';
}

export function recoveryKey(raw: string): string {
  const value = unformat(raw).split('#').join('o').split('=').join('0');
  return value.length === 64 && alphabet(value, DIGITS + LETTERS) ? value : '';
}

export class IdentityNotice extends Error {
  constructor(message: string) {
    super(message);
  }
}

export class IdentityRecord {
  draft: string = '';
  contacts: string[] = [];
  lockUntil: number = 0;
  consumed: string[] = [];
  owner: string = '';
  passkeys: number = 0;
  secondFactor: boolean = false;
  discoverable: boolean = false;
  credentialRecords: CredentialRecord[] = [];
}

export interface CredentialRecord {
  id: string;
  label: string;
  createdAt: number;
  lastUsedAt: number;
}

export interface IdentityVault {
  read(): Promise<IdentityRecord>;
  write(value: IdentityRecord): Promise<void>;
}

export interface AuthorityChallenge {
  id: string;
  account: string;
  action: string;
  expiresAt: number;
  relyingParty: string;
  methodLimitReached: boolean;
  credentialId?: string;
}

export interface AuthorityResult {
  challengeId: string;
  action: string;
  accepted: boolean;
  account: string;
  retryAt: number;
  passkeys: number;
  secondFactor: boolean;
  discoverable: boolean;
}

// Only a trusted, authenticated integration can provide this boundary. Never
// post recovery material or PINs to a user-supplied URL. The integration owns
// the native ceremony, redemption, encrypted session and remote validation.
export interface AccountAuthority {
  localOnly?: boolean;
  relyingParty: string;
  currentAccount(): string;
  available(): boolean;
  // A null reservation means the authority rejected an occupied username.
  prepare(username: string): Promise<LoginBundle | null>;
  lookup(username: string): Promise<string>;
  lookupNumber(number: string): Promise<string>;
  setNumber(account: string, number: string): Promise<void>;
  discardPending?(): void;
  signOut?(): Promise<void>;
  passkeyIds(account: string): string[];
  credentialRecords?(account: string): CredentialRecord[];
  begin(action: string, account: string, credentialId: string): Promise<AuthorityChallenge>;
  prove(request: AuthorityChallenge, secret: string): Promise<string>;
  finish(request: AuthorityChallenge, proof: string): Promise<AuthorityResult>;
}

export interface LoginBundle {
  id: string;
  key: string;
}

export class IdentityFlow {
  private static active: boolean = false;
  private vault: IdentityVault;
  private authority: AccountAuthority | null;
  private generation: number = 0;
  private pending: LoginBundle | null = null;
  private saved: boolean = false;
  private pendingName: string = '';

  constructor(vault: IdentityVault, authority: AccountAuthority | null) {
    this.vault = vault;
    this.authority = authority;
  }

  cancel(): void {
    this.generation++;
    this.authority?.discardPending?.();
    this.pending = null;
    this.saved = false;
    this.pendingName = '';
  }

  private check(ticket: number): void {
    if (ticket !== this.generation) throw new IdentityNotice('Operation cancelled.');
  }

  private provider(): AccountAuthority {
    if (!this.authority || !this.authority.available()) throw new IdentityNotice('Account service unavailable.');
    return this.authority;
  }

  private guard(ticket: number, challenge: AuthorityChallenge, owner: string): void {
    this.check(ticket);
    const provider = this.provider();
    if (provider.currentAccount() !== owner || !provider.relyingParty ||
      provider.relyingParty !== challenge.relyingParty || !Number.isSafeInteger(challenge.expiresAt) ||
      challenge.expiresAt <= Date.now()) throw new IdentityNotice('Account changed or request expired.');
  }

  async perform(action: string, raw: string, id: string, secret: string, repeat: string, credentialId: string = ''): Promise<string> {
    if (IdentityFlow.active) throw new IdentityNotice('Another identity operation is finishing.');
    IdentityFlow.active = true;
    const ticket = this.generation;
    try {
      const record = await this.vault.read();
      this.check(ticket);
      const name = completeUsername(raw);
      if (['save', 'find', 'bookmark', 'remove', 'create', 'lookup'].includes(action) && !name) {
        throw new IdentityNotice('Use 3–32 letters, digits or underscores, starting with a letter or underscore, then a dot and 2–9 digits.');
      }
      if (action === 'save' || action === 'clear') {
        record.draft = action === 'save' ? name : '';
        await this.vault.write(record);
        return record.draft ? 'Local draft saved. No username reserved.' : 'Draft cleared.';
      }
      if (action === 'find') return record.contacts.includes(name) ? 'Saved locally: ' + name : 'No exact local match.';
      if (action === 'bookmark' || action === 'remove') {
        record.contacts = record.contacts.filter((item: string) => item !== name);
        if (action === 'bookmark') {
          if (record.contacts.length >= 12) throw new IdentityNotice('Remove a saved name first.');
          record.contacts.unshift(name);
        }
        await this.vault.write(record);
        return action === 'bookmark' ? 'Username saved locally. Ownership unverified.' : 'Removed locally.';
      }
      if (['lookup', 'lookupNumber', 'setNumber'].includes(action) && record.lockUntil > Date.now()) {
        throw new IdentityNotice('Retry after the account lock expires.');
      }
      if (action === 'lookup') {
        const session = this.provider().currentAccount();
        if (!session || session !== record.owner) throw new IdentityNotice('Sign in first.');
        const found = await this.provider().lookup(name);
        this.check(ticket);
        if (session !== this.provider().currentAccount()) throw new IdentityNotice('Account changed.');
        return completeUsername(found) === name ? 'Exact match: ' + name : 'No matching username.';
      }
      if (action === 'lookupNumber') {
        const session = this.provider().currentAccount();
        if (!session || session !== record.owner) throw new IdentityNotice('Sign in first.');
        if (!/^\+[1-9][0-9]{7,14}$/.test(raw.trim())) throw new IdentityNotice('Enter an international phone number.');
        const found = completeUsername(await this.provider().lookupNumber(raw.trim()));
        this.check(ticket);
        if (session !== this.provider().currentAccount()) throw new IdentityNotice('Account changed.');
        return found ? 'Discoverable account: ' + found : 'No discoverable account.';
      }
      if (action === 'setNumber') {
        const session = this.provider().currentAccount();
        if (!session || session !== record.owner) throw new IdentityNotice('Sign in first.');
        const number = raw.trim();
        let valid = number.length >= 9 && number.length <= 16 && number.charAt(0) === '+';
        for (let i = 1; i < number.length; i++) if (!DIGITS.includes(number.charAt(i))) valid = false;
        if (!valid) throw new IdentityNotice('Enter an international phone number.');
        await this.provider().setNumber(session, number);
        this.check(ticket);
        return 'Phone discovery number saved.';
      }
      if (action === 'acknowledge' && this.pending) {
        this.saved = true;
        return 'Re-enter the saved account ID and key to confirm.';
      }
      if (!['create', 'register', 'recover', 'enroll', 'verify', 'rotate', 'revoke', 'enablePin',
        'verifyCode', 'hideNumber', 'allowNumber'].includes(action)) throw new IdentityNotice('Request unavailable.');
      const service = this.provider();
      const owner = service.currentAccount();
      if (record.lockUntil > Date.now() && (!owner || record.owner === owner)) {
        throw new IdentityNotice('Retry in ' + Math.ceil((record.lockUntil - Date.now()) / 1000) + ' seconds.');
      }
      if (action === 'create') {
        if (owner || this.pending) throw new IdentityNotice('Cancel the current account flow first.');
        const bundle = await service.prepare(name);
        this.check(ticket);
        if (bundle === null) throw new IdentityNotice('Username unavailable. Choose another name.');
        if (!accountId(bundle.id) || !recoveryKey(bundle.key) || this.provider().currentAccount() !== owner) {
          throw new IdentityNotice('Invalid registration details.');
        }
        this.pending = bundle;
        this.pendingName = name;
        return 'Save these details privately before continuing.';
      }
      const login = action === 'register' || action === 'recover';
      const account = login ? accountId(id) : owner;
      if (!login && owner !== record.owner) throw new IdentityNotice('Account changed.');
      if (!account || (login && owner && (action !== 'recover' || account !== owner))) throw new IdentityNotice('Check your account ID and current session.');
      if (login && !recoveryKey(secret)) throw new IdentityNotice('Enter the complete recovery key.');
      if (action === 'register' && (!this.pending || !this.saved || name !== this.pendingName ||
        accountId(this.pending.id) !== account || recoveryKey(this.pending.key) !== recoveryKey(secret))) {
        throw new IdentityNotice('Saved credentials do not match.');
      }
      if (action === 'enablePin' && (secret !== repeat || secret.length < 4 || !alphabet(secret, DIGITS))) {
        throw new IdentityNotice('Enter the same PIN of at least four digits twice.');
      }
      if (action === 'verifyCode' && (secret.length < 4 || !alphabet(secret, DIGITS))) {
        throw new IdentityNotice('Enter your two-step PIN.');
      }
      const targeted = action === 'revoke' || action === 'rotate' || (action === 'verify' && credentialId !== '');
      if (targeted && (!credentialId || !service.passkeyIds(account).includes(credentialId))) {
        throw new IdentityNotice('Select an active passkey.');
      }
      if (action === 'enroll' && service.passkeyIds(account).length >= 5) {
        throw new IdentityNotice('Verification method limit reached.');
      }
      const challenge = await service.begin(action, account, targeted ? credentialId : '');
      if (targeted && challenge.credentialId !== credentialId) throw new IdentityNotice('Selected passkey changed.');
      this.guard(ticket, challenge, owner);
      if (challenge.methodLimitReached && action === 'enroll') {
        throw new IdentityNotice('Verification method limit reached.');
      }
      if (!challenge.id || challenge.id.length > 128 || challenge.action !== action ||
        challenge.account !== account || record.consumed.includes(challenge.id)) throw new IdentityNotice('Invalid or repeated challenge.');
      const challengeId = challenge.id;
      const proof = await service.prove(challenge, login ? recoveryKey(secret) :
        (action === 'enablePin' || action === 'verifyCode' ? secret : ''));
      this.guard(ticket, challenge, owner);
      if (!proof || (targeted && challenge.credentialId !== credentialId) || challenge.id !== challengeId || challenge.account !== account || challenge.action !== action) {
        throw new IdentityNotice('Verification cancelled.');
      }
      // Consume before the network call. A lost reply requires a fresh challenge.
      record.consumed = [challengeId].concat(record.consumed).slice(0, 64);
      await this.vault.write(record);
      this.guard(ticket, challenge, owner);
      const result = await service.finish(challenge, proof);
      if (result.challengeId !== challengeId || result.account !== account || result.action !== action ||
        !Number.isSafeInteger(result.retryAt) || result.retryAt < 0) throw new IdentityNotice('Invalid service reply.');
      if (result.accepted !== true) {
        this.check(ticket);
        if (this.provider().currentAccount() !== owner) throw new IdentityNotice('Account changed.');
        if (result.retryAt > Date.now()) {
          record.lockUntil = result.retryAt;
          await this.vault.write(record);
        }
        throw new IdentityNotice('Verification rejected.');
      }
      this.check(ticket);
      if (this.provider().currentAccount() !== account || !Number.isSafeInteger(result.passkeys) ||
        (result.discoverable !== true && result.discoverable !== false) ||
        (result.secondFactor !== true && result.secondFactor !== false) ||
        result.passkeys < 0 || result.retryAt > Date.now()) throw new IdentityNotice('Refresh the account session.');
      record.lockUntil = 0;
      record.owner = account;
      record.passkeys = result.passkeys;
      record.credentialRecords = service.credentialRecords ? service.credentialRecords(account) : [];
      record.secondFactor = result.secondFactor;
      record.discoverable = result.discoverable;
      if (login) record.draft = '';
      await this.vault.write(record);
      this.cancel();
      return 'Confirmed by the account service.';
    } finally {
      IdentityFlow.active = false;
    }
  }

  bundle(): LoginBundle | null {
    return this.saved ? null : this.pending;
  }
}
