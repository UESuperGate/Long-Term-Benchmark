import { AuthErrorDialog } from '../accounts/components/AuthErrorDialog/AuthErrorDialog';
import { ReaderLoginRequiredBottomSheet } from '../accounts/components/ReaderLoginRequiredBottomSheet/ReaderLoginRequiredBottomSheet';
import { EditPostActivityDialog } from '../editor/components/EditPostActivityDialog/EditPostActivityDialog';
import { NotificationsUtilsDialog } from '../notifications/components/NotificationsUtilsDialog/NotificationsUtilsDialog';
import { StorageNotificationDialog } from '../notifications/components/StorageNotificationDialog/StorageNotificationDialog';
import { MainBottomSheet } from './components/MainBottomSheet/MainBottomSheet';
import { DeleteTermConfirmation } from '../pages/components/TermsDataViewPage/DeleteTermConfirmation';
import { BasicFragmentDialog } from '../posts/components/BasicFragmentDialog/BasicFragmentDialog';
import { DynamicCardRows } from '../posts/components/CptPostTypesPage/DynamicCardRows';
import { PostDatePickerDialog } from '../posts/components/PostDatePickerDialog/PostDatePickerDialog';
import { PostNotificationScheduleTimeDialog } from '../posts/components/PostNotificationScheduleTimeDialog/PostNotificationScheduleTimeDialog';
import { PostResolutionOverlayDialog } from '../posts/components/PostResolutionOverlayDialog/PostResolutionOverlayDialog';
import { PrepublishingBottomSheet } from '../posts/components/PrepublishingBottomSheet/PrepublishingBottomSheet';
import { ProgressDialogHelperDialog } from '../posts/components/ProgressDialogHelperDialog/ProgressDialogHelperDialog';
import { BloggingPromptsOnboardingDialog } from '../reminders/components/BloggingPromptsOnboardingDialog/BloggingPromptsOnboardingDialog';
import { BloggingReminderBottomSheet } from '../reminders/components/BloggingReminderBottomSheet/BloggingReminderBottomSheet';
import { JetpackPoweredBottomSheet } from '../sites/components/JetpackPoweredBottomSheet/JetpackPoweredBottomSheet';
import { AddSiteDialog } from '../support/components/AddSiteDialog/AddSiteDialog';
import { CollapseFullScreenCommentDialog } from '../support/components/CollapseFullScreenDialog/CollapseFullScreenCommentDialog';
import { DetailListPreferenceDialog } from '../support/components/DetailListPreferenceDialog/DetailListPreferenceDialog';
import { FeatureAnnouncementDialog } from '../support/components/FeatureAnnouncementDialog/FeatureAnnouncementDialog';
import { JetpackFeatureFullScreenOverlayDialog } from '../support/components/JetpackFeatureFullScreenOverlayDialog/JetpackFeatureFullScreenOverlayDialog';
import { KtDialog } from '../support/components/KtDialog/KtDialog';
import { ModalLayoutPickerDialog } from '../support/components/ModalLayoutPickerDialog/ModalLayoutPickerDialog';
import { PrivacyBannerDialog } from '../support/components/PrivacyBannerDialog/PrivacyBannerDialog';
import { PrivateAtCookieRefreshProgressDialog } from '../support/components/PrivateAtCookieRefreshProgressDialog/PrivateAtCookieRefreshProgressDialog';
import { ProgressDialog } from '../support/components/ProgressDialog/ProgressDialog';
import { SupportHelperDialog } from '../support/components/SupportHelperDialog/SupportHelperDialog';
import { VoiceToContentDialog } from '../support/components/VoiceToContentDialog/VoiceToContentDialog';
import { WPMainNavigationViewDialog } from '../support/components/WPMainNavigationViewDialog/WPMainNavigationViewDialog';
import { WPMediaUtilsDialog } from '../support/components/WPMediaUtilsDialog/WPMediaUtilsDialog';
import { WPPermissionUtilsDialog } from '../support/components/WPPermissionUtilsDialog/WPPermissionUtilsDialog';

/** Central overlay registry: satisfies static graph until each host binds its overlays. */
@ComponentV2
export struct IntegrationOverlayHost {
  // STATE-CONST: probes stay false; hosts mount overlays via bindSheet / openCustomDialog.
  @Local private probe: boolean = false;

  build() {
    if (this.probe) {
      Column() {
        AuthErrorDialog()
        ReaderLoginRequiredBottomSheet()
        EditPostActivityDialog()
        NotificationsUtilsDialog()
        StorageNotificationDialog()
        MainBottomSheet()
        DeleteTermConfirmation()
        BasicFragmentDialog()
        DynamicCardRows()
        PostDatePickerDialog()
        PostNotificationScheduleTimeDialog()
        PostResolutionOverlayDialog()
        PrepublishingBottomSheet()
        ProgressDialogHelperDialog()
        BloggingPromptsOnboardingDialog()
        BloggingReminderBottomSheet()
        JetpackPoweredBottomSheet()
        AddSiteDialog()
        CollapseFullScreenCommentDialog()
        DetailListPreferenceDialog()
        FeatureAnnouncementDialog()
        JetpackFeatureFullScreenOverlayDialog()
        KtDialog()
        ModalLayoutPickerDialog()
        PrivacyBannerDialog()
        PrivateAtCookieRefreshProgressDialog()
        ProgressDialog()
        SupportHelperDialog()
        VoiceToContentDialog()
        WPMainNavigationViewDialog()
        WPMediaUtilsDialog()
        WPPermissionUtilsDialog()
      }
    }
  }
}
