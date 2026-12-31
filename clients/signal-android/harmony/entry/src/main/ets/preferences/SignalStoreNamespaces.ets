import { PinKeyboardType } from '../pin/PinKeyboardType';
import { KeyValueStore } from './KeyValueStore';
import { SignalStoreValues } from './SignalStoreValues';

export enum MessageBackupTier {
  NONE = 0,
  FREE = 1,
  PAID = 2,
}

export class AccountEntropyPoolRef {
  private displayValueCache: string = '';

    readonly store: KeyValueStore;

  constructor(store: KeyValueStore) {
    this.store = store;
  }

  get displayValue(): string {
    if (this.displayValueCache.length === 0) {
      this.displayValueCache = this.store.getString('account.account_entropy_pool', '');
    }
    return this.displayValueCache;
  }

  set displayValue(value: string) {
    this.displayValueCache = value;
    this.store.putString('account.account_entropy_pool', value);
  }
}

export class AccountValues extends SignalStoreValues {
  readonly accountEntropyPool: AccountEntropyPoolRef;

  constructor(store: KeyValueStore) {
    super(store);
    this.accountEntropyPool = new AccountEntropyPoolRef(store);
  }

  get isRegistered(): boolean {
    return this.store.getBoolean('account.is_registered', false);
  }

  set isRegistered(value: boolean) {
    this.store.putBoolean('account.is_registered', value);
  }

  get isUnauthorizedReceived(): boolean {
    return this.store.getBoolean('account.is_unauthorized_received', false);
  }

  isLinkedDevice(): boolean {
    return !this.isPrimaryDevice();
  }

  isPrimaryDevice(): boolean {
    return this.store.getInteger('account.device_id', 1) === 1;
  }

  get username(): string {
    return this.store.getString('account.username', '');
  }

  get e164(): string {
    return this.store.getString('account.e164', '');
  }

  set e164(value: string) {
    this.store.putString('account.e164', value);
  }

  requireE164(): string {
    const value = this.e164;
    if (value.length === 0) {
      throw new Error('account.e164 is not set');
    }
    return value;
  }

  get verificationCodeRequestedAtMs(): number {
    return this.store.getLong('account.verification_code_requested_at', 0);
  }

  set verificationCodeRequestedAtMs(value: number) {
    this.store.putLong('account.verification_code_requested_at', value);
  }

  clearVerificationCodeRequestedAt(): void {
    this.store.putLong('account.verification_code_requested_at', 0);
  }

  getProfileGivenName(): string {
    return this.store.getString('account.profile.given_name', '');
  }

  setProfileGivenName(value: string): void {
    this.store.putString('account.profile.given_name', value);
  }

  getProfileFamilyName(): string {
    return this.store.getString('account.profile.family_name', '');
  }

  setProfileFamilyName(value: string): void {
    this.store.putString('account.profile.family_name', value);
  }

  async waitForPendingWrites(): Promise<void> {
    await this.store.waitForPendingWrites();
  }
}

export enum BackupFailureState {
  NONE = 0,
  OUT_OF_STORAGE_SPACE = 1,
  COULD_NOT_COMPLETE_BACKUP = 2,
  SUBSCRIPTION_STATE_MISMATCH = 3,
  ALREADY_REDEEMED = 4,
}

export class BackupValues extends SignalStoreValues {
  get backupTier(): MessageBackupTier {
    if (!this.store.containsKey('backup.backupTier')) {
      return MessageBackupTier.NONE;
    }
    return this.store.getInteger('backup.backupTier', 0) as MessageBackupTier;
  }

  set backupTier(tier: MessageBackupTier) {
    this.store.putInteger('backup.backupTier', tier);
  }

  get lastVerifyKeyTime(): number {
    return this.store.getLong('backup.lastVerifyKeyTime', 0);
  }

  set lastVerifyKeyTime(value: number) {
    this.store.putLong('backup.lastVerifyKeyTime', value);
  }

  get optimizeStorage(): boolean {
    return this.store.getBoolean('backup.optimizeStorage', false);
  }

  get newLocalBackupsEnabled(): boolean {
    return this.store.getBoolean('backup.localBackupsEnabled', false);
  }

  areBackupsEnabled(): boolean {
    return this.backupTier !== MessageBackupTier.NONE || this.newLocalBackupsEnabled;
  }

  get isNotEnoughRemoteStorageSpace(): boolean {
    return this.store.getBoolean('backup.not.enough.remote.storage.space', false);
  }

  get hasBackupCreationError(): boolean {
    return this.store.containsKey('backup.creationError');
  }

  get subscriptionStateMismatchDetected(): boolean {
    return this.store.getBoolean('backup.subscriptionStateMismatch', false);
  }

  get hasBackupAlreadyRedeemedError(): boolean {
    return this.store.getBoolean('backup.already.redeemed', false);
  }

  acknowledgeBackupCreationError(): void {
    const count = this.store.getInteger('backup.failed.acknowledged.snooze.count', 0) + 1;
    this.store.putInteger('backup.failed.acknowledged.snooze.count', count);
    const delayHours = count === 1 ? 48 : count === 2 ? 72 : 168;
    this.store.putLong('backup.failed.acknowledged.snooze.time', Date.now() + delayHours * 3600 * 1000);
  }

  resolveBackupFailureState(isRegistered: boolean): BackupFailureState {
    if (!isRegistered || !this.areBackupsEnabled()) {
      return BackupFailureState.NONE;
    }
    if (this.isNotEnoughRemoteStorageSpace) {
      return BackupFailureState.OUT_OF_STORAGE_SPACE;
    }
    if (this.hasBackupCreationError) {
      return BackupFailureState.COULD_NOT_COMPLETE_BACKUP;
    }
    if (this.subscriptionStateMismatchDetected) {
      return BackupFailureState.SUBSCRIPTION_STATE_MISMATCH;
    }
    if (this.hasBackupAlreadyRedeemedError) {
      return BackupFailureState.ALREADY_REDEEMED;
    }
    return BackupFailureState.NONE;
  }
}

export class RegistrationValues extends SignalStoreValues {
  getHasPromptedPushRegistration(): boolean {
    return this.store.getBoolean('registration.has_prompted_push_registration', false);
  }

  isRegistrationComplete(): boolean {
    return this.store.getBoolean('registration.is_complete', false);
  }

  markRegistrationComplete(): void {
    this.store.putBoolean('registration.is_complete', true);
  }

  get restoringOnNewDevice(): boolean {
    return this.store.getBoolean('registration.restoring_on_new_device', false);
  }

  getRegistrationStackJson(): string {
    return this.store.getString('registration.nav_stack_json', '');
  }

  setRegistrationStackJson(value: string): void {
    this.store.putString('registration.nav_stack_json', value);
  }
}

export class SvrValues extends SignalStoreValues {
  get isRegistrationLockEnabled(): boolean {
    return this.store.getBoolean('svr.registration_lock_enabled', false);
  }

  setRegistrationLockEnabled(enabled: boolean): void {
    this.store.putBoolean('svr.registration_lock_enabled', enabled);
  }

  get hasPin(): boolean {
    return this.store.getBoolean('svr.has_pin', false);
  }

  get hasOptedOut(): boolean {
    return this.store.getBoolean('svr.has_opted_out', false);
  }

  setHasOptedOut(value: boolean): void {
    this.store.putBoolean('svr.has_opted_out', value);
  }

  getLocalRegistrationPin(): string {
    return this.store.getString('svr.local_registration_pin', '');
  }

  setLocalRegistrationPin(pin: string): void {
    this.store.putString('svr.local_registration_pin', pin);
    this.store.putBoolean('svr.has_pin', pin.length > 0);
  }

  clearLocalRegistrationPin(): void {
    this.store.putString('svr.local_registration_pin', '');
    this.store.putBoolean('svr.has_pin', false);
  }

  getPinTriesRemaining(): number {
    return this.store.getInteger('svr.pin_tries_remaining', 10);
  }

  setPinTriesRemaining(value: number): void {
    this.store.putInteger('svr.pin_tries_remaining', value);
  }

  setPinHash(hash: string): void {
    this.store.putString('svr.pin_hash', hash);
  }

  setHasPin(value: boolean): void {
    this.store.putBoolean('svr.has_pin', value);
  }

  getKeyboardTypeNumeric(): boolean {
    return this.store.getBoolean('svr.pin_keyboard_numeric', true);
  }

  setKeyboardType(keyboard: PinKeyboardType): void {
    this.store.putBoolean('svr.pin_keyboard_numeric', keyboard === PinKeyboardType.NUMERIC);
  }

  getPinKeyboardType(): PinKeyboardType {
    return this.getKeyboardTypeNumeric() ? PinKeyboardType.NUMERIC : PinKeyboardType.ALPHANUMERIC;
  }
}

export class MiscellaneousValues extends SignalStoreValues {
  getCaptchaLastViewedAt(): number {
    return this.store.getLong('misc.captcha_last_viewed_at', 0);
  }

  setCaptchaLastViewedAt(value: number): void {
    this.store.putLong('misc.captcha_last_viewed_at', value);
  }

  get isClientDeprecated(): boolean {
    return this.store.getBoolean('misc.client_deprecated', false);
  }

  set isClientDeprecated(value: boolean) {
    this.store.putBoolean('misc.client_deprecated', value);
  }

  isOldDeviceTransferLocked(): boolean {
    return this.store.getBoolean('misc.old_device_transfer_locked', false);
  }

  setOldDeviceTransferLocked(locked: boolean): void {
    this.store.putBoolean('misc.old_device_transfer_locked', locked);
  }

  isChangeNumberLocked(): boolean {
    return this.store.getBoolean('misc.change_number_lock', false);
  }

  setChangeNumberLocked(locked: boolean): void {
    this.store.putBoolean('misc.change_number_lock', locked);
  }

  unlockChangeNumber(): void {
    this.setChangeNumberLocked(false);
  }

  getPendingChangeNumberMetadataJson(): string {
    return this.store.getString('misc.pending_change_number_metadata', '');
  }

  setPendingChangeNumberMetadataJson(value: string): void {
    if (value.length === 0) {
      this.store.putString('misc.pending_change_number_metadata', '');
    } else {
      this.store.putString('misc.pending_change_number_metadata', value);
    }
  }

  clearPendingChangeNumberMetadata(): void {
    this.setPendingChangeNumberMetadataJson('');
  }

  isClientDeprecatedFinished(): boolean {
    return this.store.getBoolean('misc.client_deprecated_finished', false);
  }

  markClientDeprecatedFinished(): void {
    this.store.putBoolean('misc.client_deprecated_finished', true);
  }

  isRemoteGiphySearchEnabled(): boolean {
    return this.store.getBoolean('misc.remote_giphy_search_enabled', true);
  }

  get shouldShowLinkedDevicesReminder(): boolean {
    return this.store.getBoolean('misc.should_show_linked_devices_reminder', false);
  }

  get cdsBlockedUtil(): number {
    return this.store.getLong('misc.cds_blocked_until', 0);
  }

  set cdsBlockedUtil(value: number) {
    this.store.putLong('misc.cds_blocked_until', value);
  }

  getGroupPendingSnapshotJson(groupId: string): string {
    return this.store.getString(`misc.group_pending.${groupId}`, '');
  }

  setGroupPendingSnapshotJson(groupId: string, json: string): void {
    this.store.putString(`misc.group_pending.${groupId}`, json);
  }

  schedulePostChangeNumberJobs(): void {
    this.store.putBoolean('misc.schedule_prekey_sync', true);
    this.store.putBoolean('misc.schedule_account_consistency_check', true);
  }
}

export class SettingsValues extends SignalStoreValues {
  get createGroupDisappearingTimer(): number {
    return this.store.getInteger('settings.disappearing_create_group', 0);
  }

  get storiesEnabled(): boolean {
    return this.store.getBoolean('settings.stories_enabled', true);
  }

  set storiesEnabled(enabled: boolean) {
    this.store.putBoolean('settings.stories_enabled', enabled);
  }

  get storyViewReceipts(): boolean {
    return this.store.getBoolean('settings.story_view_receipts', true);
  }

  set storyViewReceipts(value: boolean) {
    this.store.putBoolean('settings.story_view_receipts', value);
  }

  get storyArchiveEnabled(): boolean {
    return this.store.getBoolean('settings.story_archive_enabled', false);
  }

  set storyArchiveEnabled(value: boolean) {
    this.store.putBoolean('settings.story_archive_enabled', value);
  }

  getExpireTimerSeconds(recipientId: string): number {
    return this.store.getInteger(`settings.expire_timer.${recipientId}`, 0);
  }

  setExpireTimerSeconds(recipientId: string, seconds: number): void {
    this.store.putInteger(`settings.expire_timer.${recipientId}`, seconds);
  }

  getWallpaperIndex(recipientId: string): number {
    return this.store.getInteger(`settings.wallpaper_index.${recipientId}`, 0);
  }

  setWallpaperIndex(recipientId: string, index: number): void {
    this.store.putInteger(`settings.wallpaper_index.${recipientId}`, index);
  }

  get useCompactNavigationBar(): boolean {
    return this.store.getBoolean('settings.compact_navigation_bar', false);
  }

  get passphraseDisabled(): boolean {
    return this.store.getBoolean('settings.passphrase.disabled', false);
  }

  setPassphraseDisabled(disabled: boolean): void {
    this.store.putBoolean('settings.passphrase.disabled', disabled);
  }

  get notifyWhenContactJoinsSignal(): boolean {
    return this.store.getBoolean('settings.notify.when.contact.joins.signal', false);
  }

  setNotifyWhenContactJoinsSignal(enabled: boolean): void {
    this.store.putBoolean('settings.notify.when.contact.joins.signal', enabled);
  }

  get theme(): number {
    return this.store.getInteger('settings.theme', 0);
  }
}

export class LabsValues extends SignalStoreValues {
  get betterSearch(): boolean {
    return this.store.getBoolean('labs.better_search', false);
  }

  get starredMessages(): boolean {
    return this.store.getBoolean('labs.starred_messages', false);
  }

  get storyArchive(): boolean {
    return this.store.getBoolean('labs.story_archive', false);
  }
}

export class ProxyValues extends SignalStoreValues {
  isProxyEnabled(): boolean {
    return this.store.getBoolean('proxy.enabled', false);
  }

  setProxyEnabled(enabled: boolean): void {
    this.store.putBoolean('proxy.enabled', enabled);
  }

  getHost(): string {
    return this.store.getString('proxy.host', '');
  }

  setHost(host: string): void {
    this.store.putString('proxy.host', host);
  }

  getPort(): number {
    return this.store.getInteger('proxy.port', 443);
  }

  setPort(port: number): void {
    this.store.putInteger('proxy.port', port);
  }

  applySavedConfig(enabled: boolean, host: string, port: number): void {
    this.setProxyEnabled(enabled);
    if (enabled && host.length > 0) {
      this.setHost(host);
      this.setPort(port);
    }
  }
}

export class UiHintValues extends SignalStoreValues {
  get signalLoginLastVerifiedTime(): number {
    return this.store.getLong('uihints.signal_login_last_verified_time', 0);
  }

  setSignalLoginVerifiedNow(): void {
    const now = Date.now();
    this.store.putLong('uihints.signal_login_last_verified_time', now);
    this.store.putBoolean('uihints.has_verified_signal_login_before', true);
    this.store.putBoolean('uihints.has_snoozed_signal_login_reminder', false);
  }

  hasDismissedMemberLabelAboutOverrideWarning(): boolean {
    return this.store.getBoolean('uihints.has_dismissed_member_label_about_override_warning', false);
  }

  dismissMemberLabelAboutOverrideWarning(): void {
    this.store.putBoolean('uihints.has_dismissed_member_label_about_override_warning', true);
  }

  hasDismissedSaveStorageWarning(): boolean {
    return this.store.getBoolean('ui_hint.dismissed_save_storage_warning', false);
  }

  markDismissedSaveStorageWarning(): void {
    this.store.putBoolean('ui_hint.dismissed_save_storage_warning', true);
  }

  markHasEverEnabledRemoteBackups(): void {
    this.store.putBoolean('ui_hint.has_ever_enabled_remote_backups', true);
  }
}

export class RateLimitValues extends SignalStoreValues {
  needsRecaptcha(): boolean {
    return this.store.getBoolean('rate_limit.needs_recaptcha', false);
  }

  getChallenge(): string {
    return this.store.getString('ratelimit.token', '');
  }

  onProofAccepted(): void {
    this.store.putBoolean('rate_limit.needs_recaptcha', false);
    this.store.putString('ratelimit.token', '');
  }

  clearAfterEmptyChallenge(): void {
    this.onProofAccepted();
  }
}

export class EmojiValues extends SignalStoreValues {
  static readonly DEFAULT_REACTIONS: string[] = ['❤️', '👍', '👎', '😂', '😮', '😢'];

  private static readonly REACTIONS_KEY = 'emojiPref__reactions_list';

  get reactions(): string[] {
    return this.getReactions();
  }

  getReactions(): string[] {
    const raw = this.getRawReactions();
    const out: string[] = [];
    for (let i = 0; i < EmojiValues.DEFAULT_REACTIONS.length; i++) {
      out.push(raw.length > i && raw[i].length > 0 ? raw[i] : EmojiValues.DEFAULT_REACTIONS[i]);
    }
    return out;
  }

  getRawReactions(): string[] {
    const raw = this.store.getString(EmojiValues.REACTIONS_KEY, '');
    if (raw.length === 0) {
      return [];
    }
    return raw.split(',').filter((item) => item.length > 0);
  }

  setReactions(reactions: string[]): void {
    this.store.putString(EmojiValues.REACTIONS_KEY, reactions.join(','));
  }

  resetReactionsToDefault(): void {
    this.store.putString(EmojiValues.REACTIONS_KEY, '');
  }

  setPreferredVariation(canonical: string, variation: string): void {
    const key = `emojiPref__${canonical}`;
    if (canonical === variation) {
      this.store.putString(key, '');
    } else {
      this.store.putString(key, variation);
    }
  }
}

export class PaymentsValues extends SignalStoreValues {
  mobileCoinPaymentsEnabled(): boolean {
    return this.store.getBoolean('payments.mobile_coin_enabled', false);
  }

  enclaveFailure(): boolean {
    return this.store.getBoolean('payments.enclave_failure', false);
  }

  liveCurrentCurrency(): string {
    return this.store.getString('payments.current_currency', 'USD');
  }

  ledgerBalancePicoMob(): number {
    return this.store.getLong('payments.ledger_balance_pico', 0);
  }

  setLedgerBalancePicoMob(value: number): void {
    this.store.putLong('payments.ledger_balance_pico', value);
  }

  setMobileCoinPaymentsEnabled(enabled: boolean): void {
    this.store.putBoolean('payments.mobile_coin_enabled', enabled);
  }

  setEnclaveFailure(value: boolean): void {
    this.store.putBoolean('payments.enclave_failure', value);
  }

  setCurrentCurrency(code: string): void {
    this.store.putString('payments.current_currency', code);
  }

  lastExchangeRefreshMs(): number {
    return this.store.getLong('payments.last_exchange_refresh_ms', 0);
  }

  setLastExchangeRefreshMs(value: number): void {
    this.store.putLong('payments.last_exchange_refresh_ms', value);
  }

  cachedMobToUsdRate(): number {
    const raw = this.store.getString('payments.mob_usd_rate', '0');
    const parsed = Number.parseFloat(raw);
    return Number.isNaN(parsed) ? 0 : parsed;
  }

  setCachedMobToUsdRate(value: number): void {
    this.store.putString('payments.mob_usd_rate', `${value}`);
  }

  paymentLockSkipCount(): number {
    return this.store.getInteger('payments.payment_lock_skip_count', 0);
  }

  incrementPaymentLockSkipCount(): void {
    const next = this.paymentLockSkipCount() + 1;
    this.store.putInteger('payments.payment_lock_skip_count', next);
  }

  paymentLockPromptAfterMs(): number {
    return this.store.getLong('payments.payment_lock_prompt_after_ms', 0);
  }

  setPaymentLockPromptAfterMs(value: number): void {
    this.store.putLong('payments.payment_lock_prompt_after_ms', value);
  }
}

export class StorageServiceValues extends SignalStoreValues {
  getNeedsAccountRestore(): boolean {
    return this.store.getBoolean('storage_service.needs_account_restore', false);
  }

  clearNeedsAccountRestore(): void {
    this.store.putBoolean('storage_service.needs_account_restore', false);
  }
}

export class NotificationProfileValues extends SignalStoreValues {
  get hasSeenTooltip(): boolean {
    return this.store.getBoolean('notification_profile.seen_tooltip', false);
  }

  get lastProfilePopup(): number {
    return this.store.getLong('notification_profile.last_profile_popup', 0);
  }

  get lastProfilePopupTime(): number {
    return this.store.getLong('notification_profile.last_profile_popup_time', 0);
  }
}

export interface InternalAvatarSelectionEntry {
  kind: string;
  key?: string;
}

export class InternalValues extends SignalStoreValues {
  get groupCallingServer(): string {
    return this.store.getString('internal.group_calling_server', '');
  }

  isInternalUser(): boolean {
    return this.store.getBoolean('internal.remote_config_internal_user', false);
  }

  getStringList(key: string): string[] {
    const raw = this.store.getString(`internal.list.${key}`, '');
    if (raw.length === 0) {
      return [];
    }
    return raw.split('\u001f').filter((item) => item.length > 0);
  }

  appendAvatarSelection(avatar: InternalAvatarSelectionEntry): void {
    const entry = `${avatar.kind}:${avatar.key ?? ''}`;
    const existing = this.getStringList('avatar_selection');
    if (!existing.includes(entry)) {
      existing.push(entry);
    }
    this.store.putString('internal.list.avatar_selection', existing.join('\u001f'));
  }
}

export class InAppPaymentsValues extends SignalStoreValues {
  isLikelyASustainer(): boolean {
    return this.store.getBoolean('in_app_payments.likely_sustainer', false);
  }

  hasPaymentMethodAvailable(): boolean {
    return this.store.getBoolean('in_app_payments.has_payment_method', false);
  }

  getExpiredGiftBadge(): string | undefined {
    const value = this.store.getString('in_app_payments.expired_gift_badge', '');
    return value.length > 0 ? value : undefined;
  }

  showPaymentsMenu(): boolean {
    return this.store.getBoolean('in_app_payments.show_menu', false);
  }
}