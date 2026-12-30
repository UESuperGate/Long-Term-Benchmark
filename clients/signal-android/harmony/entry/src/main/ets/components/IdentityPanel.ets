import { IdentityNotice, AccountAuthority, IdentityFlow, IdentityRecord, CredentialRecord, completeUsername, accountId, recoveryKey } from '../core/IdentityFlow';
import { DeviceIdentityVault } from '../platform/IdentityVault';

@Component
export struct IdentityPanel {
  @Prop mode: string = 'register';
  onBack: () => void = () => {};
  onLocal: () => void = () => {};
  // No service is inferred from the controlled phone-registration transport.
  authority: AccountAuthority | null = null;
  private vault: DeviceIdentityVault = new DeviceIdentityVault();
  private flow: IdentityFlow | null = null;
  private epoch: number = 0;
  private timer: number = -1;
  @State private record: IdentityRecord = new IdentityRecord();
  @State private page: string = '';
  @State private name: string = '';
  @State private loginId: string = '';
  @State private secret: string = '';
  @State private repeat: string = '';
  @State private bundleId: string = '';
  @State private bundleKey: string = '';
  @State private status: string = '';
  @State private busy: boolean = true;
  @State private ready: boolean = false;
  @State private online: boolean = false;
  @State private signedIn: boolean = false;
  @State private selectedKey: string = '';
  @State private keyIds: string[] = [];
  @State private numberQuery: string = '';
  @State private remaining: number = 0;

  aboutToAppear(): void {
    this.flow = new IdentityFlow(this.vault, this.authority);
    this.page = this.mode;
    this.refresh();
    this.timer = setInterval(() => this.capabilities(), 1000);
  }

  private capabilities(): void {
    const provider = this.authority;
    this.online = provider !== null && provider.available();
    if (!this.online && (this.page === 'save' || this.page === 'confirm')) {
      this.flow?.cancel();
      this.clearSecrets();
      this.page = 'register';
    }
    this.signedIn = this.online && provider !== null && provider.currentAccount() !== '' &&
      provider.currentAccount() === this.record.owner;
    const ids: string[] = this.signedIn && provider ? provider.passkeyIds(this.record.owner) : [];
    if (ids.join('|') !== this.keyIds.join('|')) this.keyIds = ids.slice();
    if (this.selectedKey && !ids.includes(this.selectedKey)) this.selectedKey = '';
    this.remaining = Math.max(0, Math.ceil((this.record.lockUntil - Date.now()) / 1000));
  }

  private clearSecrets(): void {
    this.loginId = '';
    this.secret = '';
    this.repeat = '';
    this.bundleId = '';
    this.bundleKey = '';
  }

  aboutToDisappear(): void {
    this.epoch++;
    clearInterval(this.timer);
    this.flow?.cancel();
    this.clearSecrets();
  }

  private async refresh(): Promise<void> {
    const ticket = ++this.epoch;
    this.busy = true;
    try {
      const snapshot = await this.vault.read();
      if (ticket !== this.epoch) return;
      this.record = snapshot;
      this.name = this.page === 'register' ? snapshot.draft : '';
      this.ready = true;
      this.capabilities();
      this.status = '';
    } catch (error) {
      if (ticket === this.epoch) this.status = 'Unlock the device to access saved usernames.';
    } finally {
      if (ticket === this.epoch) this.busy = false;
    }
  }

  private navigate(page: string): void {
    if (this.busy) return;
    this.flow?.cancel();
    this.clearSecrets();
    this.status = '';
    this.name = page === 'register' ? this.record.draft : '';
    this.page = page;
  }

  private async signOut(): Promise<void> {
    if (this.busy || !this.authority?.signOut) return;
    this.busy = true;
    try {
      await this.authority.signOut();
      this.flow?.cancel();
      this.clearSecrets();
      this.record = new IdentityRecord();
      await this.vault.write(this.record);
      this.numberQuery = '';
      this.name = '';
      this.page = 'register';
      this.status = 'Signed out. Recover with your account ID and recovery key.';
      this.capabilities();
    } catch (error) { this.status = 'Could not sign out.'; }
    finally { this.busy = false; }
  }

  private async run(action: string): Promise<void> {
    if (!this.flow || this.busy || !this.ready) return;
    const flow = this.flow;
    const ticket = ++this.epoch;
    this.busy = true;
    this.status = '';
    try {
      const reply = await flow.perform(action, action === 'lookupNumber' || action === 'setNumber' ? this.numberQuery : this.name,
        this.loginId, this.secret, this.repeat, this.selectedKey);
      if (ticket !== this.epoch) return;
      this.clearSecrets();
      if (action === 'clear') this.name = '';
      if (action === 'create') {
        const bundle = flow.bundle();
        if (bundle) {
          this.bundleKey = bundle.key;
          this.bundleId = bundle.id;
          this.page = 'save';
        }
      } else if (action === 'acknowledge') {
        this.page = 'confirm';
      } else if (action === 'register' || action === 'recover' || action === 'revoke' || action === 'enroll' || action === 'enablePin' || action === 'verifyCode') {
        this.page = 'security';
      }
      this.status = reply;
    } catch (error) {
      if (ticket === this.epoch) {
        this.secret = '';
        this.repeat = '';
        this.status = error instanceof IdentityNotice ? error.message : 'Could not complete this operation.';
      }
    } finally {
      if (ticket === this.epoch) {
        try {
          const snapshot = await this.vault.read();
          if (ticket === this.epoch) this.record = snapshot;
        } catch (error) {
          if (ticket === this.epoch) {
            this.ready = false;
            this.status = 'Unable to refresh secure storage. Reload before continuing.';
          }
        }
        if (ticket === this.epoch) {
          this.busy = false;
          this.capabilities();
        }
      }
    }
  }

  @Builder
  remote(title: string, action: string, allowed: boolean) {
    Button(title).width('100%').height(44).backgroundColor('#2558C4')
      .enabled(allowed && this.online && !this.busy && this.ready && this.remaining === 0)
      .onClick(() => { this.run(action); })
  }

  @Builder
  local(title: string, action: string) {
    Button(title).backgroundColor('#DCE5F9').fontColor('#151D2C').fontSize(14)
      .enabled(!this.busy && this.ready).onClick(() => { this.run(action); })
  }

  @Builder
  usernames() {
    Text('Use a full username with its numeric suffix. Your phone number stays private.').fontColor('#545863')
    TextInput({ text: this.name, placeholder: 'Username.01' }).id('identity-username')
      .maxLength(43).enabled(!this.busy).onChange((text: string) => {
        this.name = text;
        this.status = '';
      })
    if (this.name && !completeUsername(this.name)) {
      Text('Start with a letter or underscore. Use 3–32 characters and a nonzero 2–9 digit suffix.')
        .fontSize(14).fontColor('#A32A1D')
    }
    if (this.page === 'register') {
      Row({ space: 8 }) {
        this.local('Save draft', 'save')
        this.local('Clear draft', 'clear')
      }.justifyContent(FlexAlign.Start)
      this.remote('Create Signal login', 'create', completeUsername(this.name).length > 0)
      Button('Recover an account').onClick(() => this.navigate('recover'))
    } else {
      this.remote('Search Signal', 'lookup', this.signedIn && completeUsername(this.name).length > 0)
      TextInput({ text: this.numberQuery, placeholder: 'Phone number to discover' })
        .enabled(!this.busy).onChange((value: string) => { this.numberQuery = value; })
      this.remote('Search by phone number', 'lookupNumber', this.signedIn && this.numberQuery.trim().length > 0)
      Text('Saved on this device only · unverified').fontSize(14).fontColor('#545863')
      Row({ space: 8 }) {
        this.local('Find', 'find')
        this.local('Save', 'bookmark')
        this.local('Remove', 'remove')
      }.justifyContent(FlexAlign.Start)
      ForEach(this.record.contacts, (item: string) => {
        Text(item).width('100%').padding(12).backgroundColor('#EDF0F6').borderRadius(12)
          .enabled(!this.busy).onClick(() => {
            this.name = item;
            this.status = '';
          })
      }, (item: string) => item)
    }
  }

  @Builder
  credentials() {
    Text('Your account ID has 32 hexadecimal characters. The recovery key has 64 characters.')
      .fontColor('#545863')
    if (this.online) {
      TextInput({ text: this.loginId, placeholder: 'Account ID' }).enabled(!this.busy)
        .onChange((value: string) => { this.loginId = value; })
      TextInput({ text: this.secret, placeholder: 'Recovery key' }).type(InputType.Password).enabled(!this.busy)
        .onChange((value: string) => { this.secret = value; })
      if (this.loginId && !accountId(this.loginId)) { Text('Check the account ID.').fontColor('#A32A1D') }
      if (this.secret && !recoveryKey(this.secret)) { Text('Check the recovery key.').fontColor('#A32A1D') }
    }
    this.remote(this.page === 'confirm' ? 'Confirm saved credentials' : 'Recover account',
      this.page === 'confirm' ? 'register' : 'recover', accountId(this.loginId) !== '' && recoveryKey(this.secret) !== '')
    Button('Cancel').onClick(() => this.navigate('register'))
  }

  @Builder
  security() {
    if (this.signedIn) {
      Text('Confirmed passkeys: ' + this.record.passkeys.toString())
      Text(this.record.secondFactor ? 'Two-step verification enabled' : 'Two-step verification off')
      Text(this.record.discoverable ? 'Discoverable by phone number' : 'Phone discovery off')
      TextInput({ text: this.numberQuery, placeholder: 'Your international phone number' })
        .enabled(!this.busy).onChange((value: string) => { this.numberQuery = value; })
      this.remote('Save discovery number', 'setNumber', this.signedIn && this.numberQuery.trim().length > 0)
      this.remote(this.record.discoverable ? 'Disable phone discovery' : 'Allow phone discovery',
        this.record.discoverable ? 'hideNumber' : 'allowNumber', this.signedIn)
    } else {
      Text('Sign in to view or change verification methods.').fontColor('#545863')
    }
    Button('Add passkey').enabled(this.signedIn && !this.busy && this.remaining === 0)
      .onClick(() => this.navigate('enroll'))
    this.remote('Verify selected passkey', 'verify', this.signedIn && this.selectedKey !== '')
    ForEach(this.keyIds, (key: string) => {
      Button((this.selectedKey === key ? 'Selected ' : 'Select ') + key).enabled(!this.busy)
        .onClick(() => { this.selectedKey = key; })
    }, (key: string) => key)
    ForEach(this.record.credentialRecords || [], (credential: CredentialRecord) => {
      Text(credential.label + ' · ' + credential.id + ' · created ' +
        new Date(credential.createdAt).toLocaleDateString() +
        (credential.lastUsedAt ? ' · last used ' + new Date(credential.lastUsedAt).toLocaleDateString() : ''))
        .fontSize(13).fontColor('#545863')
    }, (credential: CredentialRecord) => credential.id + ':' + credential.lastUsedAt)
    this.remote('Rotate passkey', 'rotate', this.signedIn && this.selectedKey !== '')
    Button('Revoke passkey').enabled(this.signedIn && this.selectedKey !== '' && !this.busy)
      .onClick(() => this.navigate('revoke'))
    if (this.signedIn) {
      Button('Set two-step PIN').onClick(() => this.navigate('pin'))
      Button('Verify two-step PIN').onClick(() => this.navigate('code'))
      Button('Sign out').enabled(!this.busy).onClick(() => { void this.signOut(); })
    }
    Button('Account recovery').onClick(() => this.navigate('recover'))
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Button('Back').enabled(!this.busy).onClick(() => {
          if (this.page === this.mode) this.onBack();
          else this.navigate(this.mode);
        })
        Text(this.page === 'register' ? 'Set up without a phone number' :
          this.page === 'contacts' ? 'Find by username' : this.page === 'recover' ? 'Account recovery' :
          this.page === 'save' || this.page === 'confirm' ? 'Save your Signal login' : 'Account security')
          .fontSize(26).fontWeight(FontWeight.Medium).fontColor('#151D2C')
        if (this.authority?.localOnly) {
          Text('Controlled account on this device. Use separate credentials from your Signal account.')
            .fontColor('#545863').fontSize(14)
        }
        if (!this.online) {
          Text('Signal account services are unavailable in this build. Local changes stay on this device.')
            .fontColor('#545863').fontSize(14)
        }
        if (this.remaining > 0) { Text('Locked. Retry in ' + this.remaining.toString() + ' seconds.') }
        if (this.busy) { LoadingProgress().width(32).height(32) }
        if (this.status) { Text(this.status).id('identity-status').fontColor('#244977') }
        if (!this.ready && !this.busy) {
          Button('Reload').onClick(() => { this.refresh(); })
        } else if (this.page === 'register' || this.page === 'contacts') {
          this.usernames()
        } else if (this.page === 'security') {
          this.security()
        } else if (this.page === 'save') {
          Text(this.bundleId)
          Text(this.bundleKey)
          this.local('I saved both', 'acknowledge')
          Button('Cancel').onClick(() => this.navigate('register'))
        } else if (this.page === 'revoke') {
          Text('Revoke passkey ' + this.selectedKey + '?')
          this.remote('Confirm revocation', 'revoke', this.signedIn && this.selectedKey !== '')
          Button('Cancel').onClick(() => this.navigate('security'))
        } else if (this.page === 'enroll') {
          Text('Add a passkey for this account?')
          this.remote('Confirm enrollment', 'enroll', this.signedIn)
          Button('Cancel').onClick(() => this.navigate('security'))
        } else if (this.page === 'pin' || this.page === 'code') {
          TextInput({ text: this.secret, placeholder: this.page === 'pin' ? 'New PIN' : 'Two-step PIN' })
            .type(InputType.NUMBER_PASSWORD).enabled(!this.busy).onChange((value: string) => { this.secret = value; })
          if (this.page === 'pin') {
            TextInput({ text: this.repeat, placeholder: 'Confirm PIN' }).type(InputType.NUMBER_PASSWORD)
              .enabled(!this.busy).onChange((value: string) => { this.repeat = value; })
          }
          this.remote('Confirm', this.page === 'pin' ? 'enablePin' : 'verifyCode', this.signedIn)
        } else {
          this.credentials()
        }
        Divider()
        if (this.page !== 'contacts') {
          Button('Find by username').enabled(!this.busy).onClick(() => this.navigate('contacts'))
        }
        Button('Open local workspace').enabled(!this.busy).onClick(() => this.onLocal())
      }.width('100%').padding(22).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').backgroundColor('#FBFCFF')
  }
}
