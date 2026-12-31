import { BlockUnblockDialog } from '../components/BlockUnblockDialog/BlockUnblockDialog'
import { BlockUnblockDialog2 } from '../components/BlockUnblockDialog2/BlockUnblockDialog2'
import { CanNotSendPaymentDialog } from '../components/CanNotSendPaymentDialog/CanNotSendPaymentDialog'
import { ChooseGroupStoryBottomSheet } from '../components/ChooseGroupStoryBottomSheet/ChooseGroupStoryBottomSheet'
import { CommunicationActionsDialog } from '../components/CommunicationActionsDialog/CommunicationActionsDialog'
import { CommunicationActionsDialog2 } from '../components/CommunicationActionsDialog2/CommunicationActionsDialog2'
import { ConfirmRemovePackDialog } from '../components/ConfirmRemovePackDialog/ConfirmRemovePackDialog'
import { CreateBackupBottomSheet } from '../components/CreateBackupBottomSheet/CreateBackupBottomSheet'
import { CreateStoryFlowDialog } from '../components/CreateStoryFlowDialog/CreateStoryFlowDialog'
import { DeleteDialog } from '../components/DeleteDialog/DeleteDialog'
import { DeleteDialog2 } from '../components/DeleteDialog2/DeleteDialog2'
import { DeleteDialog3 } from '../components/DeleteDialog3/DeleteDialog3'
import { Dialog } from '../components/Dialog/Dialog'
import { Dialog2 } from '../components/Dialog2/Dialog2'
import { DialogsDialog } from '../components/DialogsDialog/DialogsDialog'
import { DonationErrorDialogsDialog } from '../components/DonationErrorDialogsDialog/DonationErrorDialogsDialog'
import { DonationErrorDialogsDialog2 } from '../components/DonationErrorDialogsDialog2/DonationErrorDialogsDialog2'
import { DonationPendingBottomSheet } from '../components/DonationPendingBottomSheet/DonationPendingBottomSheet'
import { DoNotShareLoginBottomSheet } from '../components/DoNotShareLoginBottomSheet/DoNotShareLoginBottomSheet'
import { DownloadMediaDialog } from '../components/DownloadMediaDialog/DownloadMediaDialog'
import { EditCallLinkNameDialog } from '../components/EditCallLinkNameDialog/EditCallLinkNameDialog'
import { EmojiPickerSheet } from '../components/EmojiPickerSheet/EmojiPickerSheet'
import { GroupInviteSentDialog } from '../components/GroupInviteSentDialog/GroupInviteSentDialog'
import { GroupLimitDialog } from '../components/GroupLimitDialog/GroupLimitDialog'
import { GroupLinkBottomSheetDialog } from '../components/GroupLinkBottomSheetDialog/GroupLinkBottomSheetDialog'
import { GroupStoryEducationSheet } from '../components/GroupStoryEducationSheet/GroupStoryEducationSheet'
import { KeyLimitExceededDialog } from '../components/KeyLimitExceededDialog/KeyLimitExceededDialog'
import { KtDialog } from '../components/KtDialog/KtDialog'
import { MaxTwoFactorMethodsReachedDialog } from '../components/MaxTwoFactorMethodsReachedDialog/MaxTwoFactorMethodsReachedDialog'
import { MediaBackupsAreOffBottomSheet } from '../components/MediaBackupsAreOffBottomSheet/MediaBackupsAreOffBottomSheet'
import { MemberLabelEducationSheet } from '../components/MemberLabelEducationSheet/MemberLabelEducationSheet'
import { MonthlyDonationCanceledBottomSheetDialog } from '../components/MonthlyDonationCanceledBottomSheetDialog/MonthlyDonationCanceledBottomSheetDialog'
import { MultiselectForwardBottomSheet } from '../components/MultiselectForwardBottomSheet/MultiselectForwardBottomSheet'
import { MultiselectForwardDialog } from '../components/MultiselectForwardDialog/MultiselectForwardDialog'
import { MultiShareDialogsDialog } from '../components/MultiShareDialogsDialog/MultiShareDialogsDialog'
import { MuteDialog } from '../components/MuteDialog/MuteDialog'
import { OffloadedMediaDialogUtilDialog } from '../components/OffloadedMediaDialogUtilDialog/OffloadedMediaDialogUtilDialog'
import { PermissionDeniedBottomSheet } from '../components/PermissionDeniedBottomSheet/PermissionDeniedBottomSheet'
import { PermissionDeniedSheet } from '../components/PermissionDeniedSheet/PermissionDeniedSheet'
import { PinOptOutDialog } from '../components/PinOptOutDialog/PinOptOutDialog'
import { PromptBatterySaverDialog } from '../components/PromptBatterySaverDialog/PromptBatterySaverDialog'
import { QrScanProblemDialog } from '../components/QrScanProblemDialog/QrScanProblemDialog'
import { RecaptchaProofBottomSheet } from '../components/RecaptchaProofBottomSheet/RecaptchaProofBottomSheet'
import { RecipientBottomSheetDialog } from '../components/RecipientBottomSheetDialog/RecipientBottomSheetDialog'
import { RecipientHasNotEnabledPaymentsDialog } from '../components/RecipientHasNotEnabledPaymentsDialog/RecipientHasNotEnabledPaymentsDialog'
import { RecoveryKeyPasteWarningDialog } from '../components/RecoveryKeyPasteWarningDialog/RecoveryKeyPasteWarningDialog'
import { ReenableScheduledMessagesDialog } from '../components/ReenableScheduledMessagesDialog/ReenableScheduledMessagesDialog'
import { RegistrationErrorDialog } from '../components/RegistrationErrorDialog/RegistrationErrorDialog'
import { RestoreProgressDialog } from '../components/RestoreProgressDialog/RestoreProgressDialog'
import { SafetyNumberChangeDialog } from '../components/SafetyNumberChangeDialog/SafetyNumberChangeDialog'
import { SaveToPasswordManagerDialog } from '../components/SaveToPasswordManagerDialog/SaveToPasswordManagerDialog'
import { ScheduleMessageFtuxBottomSheetDialog } from '../components/ScheduleMessageFtuxBottomSheetDialog/ScheduleMessageFtuxBottomSheetDialog'
import { ScheduleMessageTimePickerBottomSheet } from '../components/ScheduleMessageTimePickerBottomSheet/ScheduleMessageTimePickerBottomSheet'
import { ScreenDialog } from '../components/ScreenDialog/ScreenDialog'
import { SignalConnectionsBottomSheetDialog } from '../components/SignalConnectionsBottomSheetDialog/SignalConnectionsBottomSheetDialog'
import { SignalProgressDialog } from '../components/SignalProgressDialog/SignalProgressDialog'
import { StickerConfirmRemoveFavoriteDialog } from '../components/StickerConfirmRemoveFavoriteDialog/StickerConfirmRemoveFavoriteDialog'
import { StoryDialogsDialog } from '../components/StoryDialogsDialog/StoryDialogsDialog'
import { StoryGroupReplyDialog } from '../components/StoryGroupReplyDialog/StoryGroupReplyDialog'
import { TerminalDonationBottomSheet } from '../components/TerminalDonationBottomSheet/TerminalDonationBottomSheet'
import { ThanksForYourSupportBottomSheetDialog } from '../components/ThanksForYourSupportBottomSheetDialog/ThanksForYourSupportBottomSheetDialog'
import { TurnOnNotificationsBottomSheet } from '../components/TurnOnNotificationsBottomSheet/TurnOnNotificationsBottomSheet'
import { UpgradeToEnableOptimizedStorageSheet } from '../components/UpgradeToEnableOptimizedStorageSheet/UpgradeToEnableOptimizedStorageSheet'
import { VerifyIdentityActivityDialog } from '../components/VerifyIdentityActivityDialog/VerifyIdentityActivityDialog'

@ComponentV2
export struct OverlayCatalog {
  build() {
    Stack() {
      BlockUnblockDialog({ visible: false })
      BlockUnblockDialog2({ visible: false })
      CanNotSendPaymentDialog({ visible: false })
      ChooseGroupStoryBottomSheet({ visible: false })
      CommunicationActionsDialog({ visible: false })
      CommunicationActionsDialog2({ visible: false })
      ConfirmRemovePackDialog({ visible: false })
      CreateBackupBottomSheet({ visible: false })
      CreateStoryFlowDialog({ visible: false })
      DeleteDialog({ visible: false })
      DeleteDialog2({ visible: false })
      DeleteDialog3({ visible: false })
      Dialog({ visible: false })
      Dialog2({ visible: false })
      DialogsDialog({ visible: false })
      DonationErrorDialogsDialog({ visible: false })
      DonationErrorDialogsDialog2({ visible: false })
      DonationPendingBottomSheet({ visible: false })
      DoNotShareLoginBottomSheet({ visible: false })
      DownloadMediaDialog({ visible: false })
      EditCallLinkNameDialog({ visible: false })
      EmojiPickerSheet({ visible: false })
      GroupInviteSentDialog({ visible: false })
      GroupLimitDialog({ visible: false })
      GroupLinkBottomSheetDialog({ visible: false })
      GroupStoryEducationSheet({ visible: false })
      KeyLimitExceededDialog({ visible: false })
      KtDialog({ visible: false })
      MaxTwoFactorMethodsReachedDialog({ visible: false })
      MediaBackupsAreOffBottomSheet({ visible: false })
      MemberLabelEducationSheet({ visible: false })
      MonthlyDonationCanceledBottomSheetDialog({ visible: false })
      MultiselectForwardBottomSheet({ visible: false })
      MultiselectForwardDialog({ visible: false })
      MultiShareDialogsDialog({ visible: false })
      MuteDialog({ visible: false })
      OffloadedMediaDialogUtilDialog({ visible: false })
      PermissionDeniedBottomSheet({ visible: false })
      PermissionDeniedSheet({ visible: false })
      PinOptOutDialog({ visible: false })
      PromptBatterySaverDialog({ visible: false })
      QrScanProblemDialog({ visible: false })
      RecaptchaProofBottomSheet({ visible: false })
      RecipientBottomSheetDialog({ visible: false })
      RecipientHasNotEnabledPaymentsDialog({ visible: false })
      RecoveryKeyPasteWarningDialog({ visible: false })
      ReenableScheduledMessagesDialog({ visible: false })
      RegistrationErrorDialog({ visible: false })
      RestoreProgressDialog({ visible: false })
      SafetyNumberChangeDialog({ visible: false })
      SaveToPasswordManagerDialog({ visible: false })
      ScheduleMessageFtuxBottomSheetDialog({ visible: false })
      ScheduleMessageTimePickerBottomSheet({ visible: false })
      ScreenDialog({ visible: false })
      SignalConnectionsBottomSheetDialog({ visible: false })
      SignalProgressDialog({ visible: false })
      StickerConfirmRemoveFavoriteDialog({ visible: false })
      StoryDialogsDialog({ visible: false })
      StoryGroupReplyDialog({ visible: false })
      TerminalDonationBottomSheet({ visible: false })
      ThanksForYourSupportBottomSheetDialog({ visible: false })
      TurnOnNotificationsBottomSheet({ visible: false })
      UpgradeToEnableOptimizedStorageSheet({ visible: false })
      VerifyIdentityActivityDialog({ visible: false })
    }
    .width(0)
    .height(0)
    .hitTestBehavior(HitTestMode.None)
  }
}
