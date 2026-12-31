import {
  MessageBackupsFlowStage,
  MessageBackupsPaymentReadyState,
} from '../../backup/MessageBackupsFlowStage';
import { MessageBackupsCheckoutRepository } from '../../backup/MessageBackupsCheckoutRepository';
import { MessageBackupTier } from '../../preferences/SignalStoreNamespaces';

@ObservedV2
export class MessageBackupsCheckoutPageViewModel {
  @Trace stage: MessageBackupsFlowStage = MessageBackupsFlowStage.EDUCATION
  @Trace paymentReady: MessageBackupsPaymentReadyState = MessageBackupsPaymentReadyState.NOT_READY
  @Trace selectedTier: MessageBackupTier = MessageBackupTier.FREE
  @Trace incomingTier: MessageBackupTier | null = null
  @Trace showReservationFailedDialog: boolean = false
  @Trace showProgress: boolean = false
  private readonly repository: MessageBackupsCheckoutRepository = new MessageBackupsCheckoutRepository()
  private bootstrapped: boolean = false

  async onHostReady(currentBackupTier?: string): Promise<void> {
    if (this.bootstrapped) {
      return
    }
    this.bootstrapped = true
    if (currentBackupTier !== undefined && currentBackupTier.length > 0) {
      this.stage = MessageBackupsFlowStage.TYPE_SELECTION
    } else if (this.repository.hasPersistedTier()) {
      this.stage = MessageBackupsFlowStage.TYPE_SELECTION
    } else {
      this.stage = MessageBackupsFlowStage.EDUCATION
    }
    const reserve = await this.repository.reserveBackupId()
    if (reserve === 'ready') {
      this.paymentReady = MessageBackupsPaymentReadyState.READY
    } else if (reserve === 'server_rejection') {
      this.paymentReady = MessageBackupsPaymentReadyState.FAILED
      this.showReservationFailedDialog = true
    } else {
      this.paymentReady = MessageBackupsPaymentReadyState.NOT_READY
    }
  }

  initialChildRoute(): string {
    return this.stage === MessageBackupsFlowStage.TYPE_SELECTION ? 'TypeSelectionPage' : 'EducationPage'
  }

  continueFromEducation(): void {
    this.stage = MessageBackupsFlowStage.BACKUP_KEY_EDUCATION
  }

  continueFromBackupKeyEducation(): void {
    this.stage = MessageBackupsFlowStage.BACKUP_KEY_RECORD
  }

  continueFromBackupKeyRecord(): void {
    this.stage = MessageBackupsFlowStage.BACKUP_KEY_VERIFY
  }

  continueFromBackupKeyVerify(): void {
    this.stage = MessageBackupsFlowStage.TYPE_SELECTION
  }

  goToPreviousStage(): boolean {
    switch (this.stage) {
      case MessageBackupsFlowStage.BACKUP_KEY_VERIFY:
        this.stage = MessageBackupsFlowStage.BACKUP_KEY_RECORD
        return true
      case MessageBackupsFlowStage.BACKUP_KEY_RECORD:
        this.stage = MessageBackupsFlowStage.BACKUP_KEY_EDUCATION
        return true
      case MessageBackupsFlowStage.BACKUP_KEY_EDUCATION:
        this.stage = MessageBackupsFlowStage.EDUCATION
        return true
      case MessageBackupsFlowStage.TYPE_SELECTION:
        this.stage = MessageBackupsFlowStage.BACKUP_KEY_VERIFY
        return true
      case MessageBackupsFlowStage.EDUCATION:
        this.stage = MessageBackupsFlowStage.CANCEL
        return true
      default:
        return false
    }
  }

  shouldFinishHost(): boolean {
    return this.stage === MessageBackupsFlowStage.CANCEL || this.stage === MessageBackupsFlowStage.COMPLETED
  }

  selectTier(tier: MessageBackupTier): void {
    this.selectedTier = tier
  }

  canCommitSelection(): boolean {
    if (this.paymentReady !== MessageBackupsPaymentReadyState.READY) {
      return false
    }
    const current = this.repository.currentTier()
    return this.selectedTier !== current
  }

  async commitSelection(): Promise<'free_done' | 'paid_checkout' | 'blocked'> {
    if (!this.canCommitSelection()) {
      return 'blocked'
    }
    if (this.selectedTier === MessageBackupTier.FREE) {
      this.showProgress = true
      this.stage = MessageBackupsFlowStage.PROCESS_FREE
      this.repository.enableFreeTier()
      this.stage = MessageBackupsFlowStage.COMPLETED
      this.showProgress = false
      return 'free_done'
    }
    this.stage = MessageBackupsFlowStage.CREATING_IN_APP_PAYMENT
    this.showProgress = true
    this.stage = MessageBackupsFlowStage.CHECKOUT_SHEET
    this.showProgress = false
    return 'paid_checkout'
  }

  dismissReservationFailed(): void {
    this.showReservationFailedDialog = false
    this.stage = MessageBackupsFlowStage.CANCEL
  }
}