# UI 迁移报告

- 鸿蒙工程：`c:\Users\xiexi\research\long-horizon\signal-hometrans-pro`
- 模式：全量
- 生成时间：2026-12-31T05:00:53.105Z

## 覆盖

| 项 | 数量 |
|---|---|
| UTG 节点 | 825 |
| shell（Infrastructure 实现） | 2 |
| 单元（页面 / 公共弹层） | 359（295 / 64） |
| 需要转换 | 359 |
| done / partial / failed / pending | 6 / 353 / 0 / 0 |
| 有截图的单元 | 0 |
| 跳过的节点 | 2 |

## 单元

| 单元 | 类型 | 动作 | 截图 | 状态 | 缺口数 | 证据漏读 |
|---|---|---|---|---|---|---|
| WebRtcCallPage | page | convert | 无 | partial | 6 | 无 |
| CalleeMustAcceptMessageRequestPage | page | convert | 无 | partial | 4 | 无 |
| DeviceProvisioningPage | page | convert | 无 | partial | 3 | 无 |
| ShareInterstitialPage | page | convert | 无 | partial | 6 | 无 |
| SharePage | page | convert | 无 | partial | 3 | 无 |
| StickerPackPreviewActivityV2Page | page | convert | 无 | partial | 5 | 无 |
| DeepLinkEntryPage | page | convert | 无 | partial | 2 | 无 |
| BubbleConversationPage | page | convert | 无 | partial | 2 | 无 |
| ConversationPopupPage | page | convert | 无 | partial | 3 | 无 |
| ManagePendingAndRequestingMembersPage | page | convert | 无 | partial | 3 | 无 |
| RecipientDisappearingMessagesPage | page | convert | 无 | partial | 3 | 无 |
| ApplicationMigrationPage | page | convert | 无 | partial | 2 | 无 |
| PassphraseCreatePage | page | convert | 无 | partial | 2 | 无 |
| PassphrasePromptPage | page | convert | 无 | partial | 6 | 无 |
| NewConversationPage | page | convert | 无 | partial | 3 | 无 |
| FindByPage | page | convert | 无 | partial | 4 | 无 |
| NewCallPage | page | convert | 无 | partial | 3 | 无 |
| SingleContactSelectionPage | page | convert | 无 | partial | 4 | 无 |
| GiphyPage | page | convert | 无 | partial | 3 | 无 |
| MediaSendV3Page | page | convert | 无 | partial | 3 | 无 |
| StoriesMultiselectForwardPage | page | convert | 无 | partial | 2 | 无 |
| PassphraseChangePage | page | convert | 无 | partial | 3 | 无 |
| VerifyIdentityPage | page | convert | 无 | partial | 2 | 无 |
| AppSettingsNavigationPage | page | convert | 无 | partial | 4 | 无 |
| EditProxyPage | page | convert | 无 | partial | 4 | 无 |
| MyStoriesPage | page | convert | 无 | partial | 3 | 无 |
| StorySettingsPage | page | convert | 无 | partial | 3 | 无 |
| StoryViewerPage | page | convert | 无 | partial | 2 | 无 |
| ChangeNumberLockPage | page | convert | 无 | partial | 4 | 无 |
| ConversationSettingsPage | page | convert | 无 | partial | 3 | 无 |
| CallInfoPage | page | convert | 无 | partial | 2 | 无 |
| ChatWallpaperPage | page | convert | 无 | partial | 3 | 无 |
| ChatWallpaperPreviewPage | page | convert | 无 | partial | 3 | 无 |
| OldDeviceTransferPage | page | convert | 无 | partial | 3 | 无 |
| QuickTransferOldDevicePage | page | convert | 无 | partial | 3 | 无 |
| ViewOnceMessagePage | page | convert | 无 | partial | 2 | 无 |
| StickerManagementPage | page | convert | 无 | partial | 1 | 无 |
| StickerSearchPage | page | convert | 无 | partial | 2 | 无 |
| SubmitDebugLogPage | page | convert | 无 | partial | 2 | 无 |
| MediaPreviewPage | page | convert | 无 | partial | 3 | 无 |
| MediaViewerPage | page | convert | 无 | partial | 3 | 无 |
| AvatarPreviewPage | page | convert | 无 | partial | 3 | 无 |
| PhotoEditorPage | page | convert | 无 | partial | 2 | 无 |
| StarredMessagesPage | page | convert | 无 | partial | 5 | 无 |
| MediaOverviewPage | page | convert | 无 | partial | 4 | 无 |
| BlockedUsersPage | page | convert | 无 | partial | 3 | 无 |
| CreateProfilePage | page | convert | 无 | partial | 4 | 无 |
| EditProfilePage | page | convert | 无 | partial | 3 | 无 |
| NicknamePage | page | convert | 无 | partial | 3 | 无 |
| PaymentsPage | page | convert | 无 | partial | 5 | 无 |
| CreateSvrPinPage | page | convert | 无 | partial | 5 | 无 |
| SvrMigrationPage | page | convert | 无 | partial | 3 | 无 |
| TurnOffContactJoinedNotificationsPage | page | convert | 无 | partial | 2 | 无 |
| ContactSharePage | page | convert | 无 | partial | 3 | 无 |
| SharedContactDetailsActivityV2Page | page | convert | 无 | partial | 3 | 无 |
| PlacePickerPage | page | convert | 无 | partial | 4 | 无 |
| MainPage | page | convert | 无 | partial | 4 | 无 |
| PinRestorePage | page | convert | 无 | partial | 4 | 无 |
| CreateGroupPage | page | convert | 无 | partial | 3 | 无 |
| AddToGroupsPage | page | convert | 无 | partial | 4 | 无 |
| AddMembersPage | page | convert | 无 | partial | 3 | 无 |
| AddGroupDetailsPage | page | convert | 无 | partial | 6 | 无 |
| ChooseNewAdminPage | page | convert | 无 | partial | 3 | 无 |
| ClientDeprecatedPage | page | convert | 无 | partial | 4 | 无 |
| ClockSkewPage | page | convert | 无 | partial | 4 | 无 |
| RecaptchaProofPage | page | convert | 无 | partial | 3 | 无 |
| WallpaperImageSelectionPage | page | convert | 无 | partial | 2 | 无 |
| WallpaperCropPage | page | convert | 无 | partial | 3 | 无 |
| QrImageSelectionPage | page | convert | 无 | partial | 2 | 无 |
| UsernameQrScannerPage | page | convert | 无 | partial | 2 | 无 |
| EditReactionsPage | page | convert | 无 | partial | 1 | 无 |
| CheckoutFlowPage | page | convert | 无 | partial | 5 | 无 |
| MessageBackupsCheckoutPage | page | convert | 无 | partial | 4 | 无 |
| VerifyBackupKeyPage | page | convert | 无 | partial | 3 | 无 |
| TwoFactorVerifyPage | page | convert | 无 | partial | 4 | 无 |
| SignalLoginVerifyPage | page | convert | 无 | partial | 3 | 无 |
| GroupsInCommonPage | page | convert | 无 | partial | 4 | 无 |
| MemberLabelPage | page | convert | 无 | partial | 1 | 无 |
| QuickstartRestorePage | page | convert | 无 | partial | 4 | 无 |
| RegistrationPage | page | convert | 无 | partial | 4 | 无 |
| InternalConversationSpringboardPage | page | convert | 无 | partial | 3 | 无 |
| InternalConversationTestPage | page | convert | 无 | partial | 4 | 无 |
| InvitePage | page（shell child） | convert | 无 | partial | 3 | 无 |
| AvatarPickerPage | page | convert | 无 | partial | 4 | 无 |
| TextAvatarCreationPage | page | convert | 无 | partial | 3 | 无 |
| VectorAvatarCreationPage | page | convert | 无 | done | 3 | 无 |
| ConfirmBackupKeyDisplayPage | page | convert | 无 | partial | 4 | 无 |
| ForgotBackupKeyPage | page | convert | 无 | partial | 5 | 无 |
| GiftFlowRecipientSelectionPage | page | convert | 无 | partial | 6 | 无 |
| SelectFeaturedBadgePage | page | convert | 无 | done | 5 | 无 |
| BadgesOverviewPage | page | convert | 无 | done | 2 | 无 |
| BlockedUsersPage2 | page | convert | 无 | done | 4 | 无 |
| AccountSettingsPage | page | convert | 无 | done | 5 | 无 |
| TotpCodeEntryPage | page | convert | 无 | partial | 1 | 无 |
| TotpSetupPage | page | convert | 无 | done | 2 | 无 |
| ExportAccountDataPage | page | convert | 无 | partial | 1 | 无 |
| LinkedDeviceAccountSettingsPage | page | convert | 无 | partial | 1 | 无 |
| PasskeySetupPage | page | convert | 无 | partial | 1 | 无 |
| SettingsSignalLoginDetailsPage | page | convert | 无 | partial | 1 | 无 |
| TwoFactorNameEntryPage | page | convert | 无 | partial | 1 | 无 |
| AppearanceSettingsPage | page | convert | 无 | partial | 1 | 无 |
| AppIconSelectionPage | page | convert | 无 | partial | 1 | 无 |
| AppIconTutorialPage | page | convert | 无 | partial | 1 | 无 |
| BackupsSettingsPage | page | convert | 无 | partial | 1 | 无 |
| LocalBackupsPage | page | convert | 无 | partial | 1 | 无 |
| BackupKeyDisplayPage | page | convert | 无 | partial | 1 | 无 |
| RemoteBackupsSettingsPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberAccountLockedPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberCaptchaPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberConfirmPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberCountryCodePage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberEnterCodePage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberEnterPhoneNumberPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberPinDiffersPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberRegistrationLockPage | page | convert | 无 | partial | 1 | 无 |
| ChangeNumberVerifyPage | page | convert | 无 | partial | 1 | 无 |
| ChatsSettingsPage | page | convert | 无 | partial | 1 | 无 |
| ChatFoldersPage | page | convert | 无 | partial | 1 | 无 |
| ChooseChatsPage | page | convert | 无 | partial | 1 | 无 |
| CreateFoldersPage | page | convert | 无 | partial | 1 | 无 |
| DataAndStorageSettingsPage | page | convert | 无 | partial | 1 | 无 |
| HelpSettingsPage | page | convert | 无 | partial | 1 | 无 |
| LicensePage | page | convert | 无 | partial | 1 | 无 |
| InternalBackupPlaygroundPage | page | convert | 无 | partial | 1 | 无 |
| DataSeedingPlaygroundPage | page | convert | 无 | partial | 1 | 无 |
| InternalDonorErrorConfigurationPage | page | convert | 无 | partial | 1 | 无 |
| InternalPendingOneTimeDonationConfigurationPage | page | convert | 无 | partial | 1 | 无 |
| InternalStoryDialogLauncherPage | page | convert | 无 | partial | 1 | 无 |
| InternalTerminalDonationConfigurationPage | page | convert | 无 | partial | 1 | 无 |
| InternalIssuesPage | page | convert | 无 | partial | 1 | 无 |
| InternalRemoteConfigPage | page | convert | 无 | partial | 1 | 无 |
| InternalSearchPage | page | convert | 无 | partial | 1 | 无 |
| InternalSqlitePlaygroundPage | page | convert | 无 | partial | 1 | 无 |
| InternalStorageServicePlaygroundPage | page | convert | 无 | partial | 1 | 无 |
| InternalSvrPlaygroundPage | page | convert | 无 | partial | 1 | 无 |
| LabsSettingsPage | page | convert | 无 | partial | 1 | 无 |
| GlobalMutedNotificationsPage | page | convert | 无 | partial | 1 | 无 |
| NotificationsSettingsPage | page | convert | 无 | partial | 1 | 无 |
| AddAllowedMembersPage | page | convert | 无 | partial | 1 | 无 |
| NotificationProfileCreatedPage | page | convert | 无 | partial | 1 | 无 |
| NotificationProfileDetailsPage | page | convert | 无 | partial | 1 | 无 |
| EditNotificationProfilePage | page | convert | 无 | partial | 1 | 无 |
| NotificationProfilesPage | page | convert | 无 | partial | 1 | 无 |
| EditNotificationProfileSchedulePage | page | convert | 无 | partial | 1 | 无 |
| SelectRecipientsPage | page | convert | 无 | partial | 1 | 无 |
| AdvancedPrivacySettingsPage | page | convert | 无 | partial | 1 | 无 |
| ExpireTimerSettingsPage | page | convert | 无 | partial | 1 | 无 |
| PhoneNumberPrivacySettingsPage | page | convert | 无 | partial | 1 | 无 |
| PrivacySettingsPage | page | convert | 无 | partial | 1 | 无 |
| ScreenLockSettingsPage | page | convert | 无 | partial | 1 | 无 |
| ManageStorageSettingsPage | page | convert | 无 | partial | 1 | 无 |
| CreditCardPage | page | convert | 无 | partial | 1 | 无 |
| BankTransferDetailsPage | page | convert | 无 | partial | 1 | 无 |
| IdealTransferDetailsPage | page | convert | 无 | partial | 1 | 无 |
| BankTransferMandatePage | page | convert | 无 | partial | 1 | 无 |
| DonationReceiptDetailPage | page | convert | 无 | partial | 1 | 无 |
| DonationReceiptListPage | page | convert | 无 | partial | 1 | 无 |
| AppUpdatesSettingsPage | page | convert | 无 | partial | 1 | 无 |
| UsernameLinkQrColorPickerPage | page | convert | 无 | partial | 1 | 无 |
| UsernameLinkSettingsPage | page | convert | 无 | partial | 1 | 无 |
| GroupPermissionsPage | page | convert | 无 | partial | 1 | 无 |
| InternalConversationSettingsPage | page | convert | 无 | partial | 1 | 无 |
| CustomNotificationsSettingsPage | page | convert | 无 | partial | 1 | 无 |
| MutedNotificationsPage | page | convert | 无 | partial | 1 | 无 |
| SoundsAndNotificationsSettingsPage | page | convert | 无 | partial | 1 | 无 |
| SharedContactDetailsPage | page | convert | 无 | partial | 1 | 无 |
| ChatColorSelectionPage | page | convert | 无 | partial | 1 | 无 |
| CustomChatColorCreatorPage | page | convert | 无 | partial | 1 | 无 |
| MultiselectForwardPage | page | convert | 无 | partial | 1 | 无 |
| MentionsPickerFragmentV2Page | page | convert | 无 | partial | 1 | 无 |
| DeleteAccountCountryCodePage | page | convert | 无 | partial | 1 | 无 |
| DeleteAccountPage | page | convert | 无 | partial | 1 | 无 |
| OldDeviceTransferCompletePage | page | convert | 无 | partial | 1 | 无 |
| OldDeviceTransferPage2 | page | convert | 无 | partial | 1 | 无 |
| OldDeviceTransferSetupPage | page | convert | 无 | partial | 1 | 无 |
| MemberLabelPage2 | page | convert | 无 | partial | 1 | 无 |
| MemberSearchPage | page | convert | 无 | partial | 1 | 无 |
| HelpPage | page（shell child） | convert | 无 | partial | 3 | 无 |
| AddLinkDevicePage | page | convert | 无 | partial | 1 | 无 |
| EditDeviceNamePage | page | convert | 无 | partial | 1 | 无 |
| LinkDevicePage | page（shell child） | convert | 无 | partial | 5 | 无 |
| MediaGalleryPage | page（shell child） | convert | 无 | partial | 1 | 无 |
| PaymentsRecoveryPhraseConfirmPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsRecoveryEntryPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsRecoveryPastePage | page | convert | 无 | partial | 1 | 无 |
| PaymentsRecoveryStartPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsRecoveryPhrasePage | page | convert | 无 | partial | 1 | 无 |
| CreatePaymentPage | page | convert | 无 | partial | 1 | 无 |
| EditNotePage | page | convert | 无 | partial | 1 | 无 |
| DeactivateWalletPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsAddMoneyPage | page | convert | 无 | partial | 1 | 无 |
| PaymentDetailsPage | page | convert | 无 | partial | 1 | 无 |
| PaymentRecipientSelectionPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsAllActivityPage | page | convert | 无 | partial | 1 | 无 |
| SetCurrencyPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsTransferPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsTransferQrScanPage | page | convert | 无 | partial | 1 | 无 |
| PaymentsSecuritySetupPage | page | convert | 无 | partial | 1 | 无 |
| PinRestoreLockedPage | page | convert | 无 | partial | 1 | 无 |
| AdvancedPinSettingsPage | page | convert | 无 | partial | 1 | 无 |
| BackupsPreferencePage | page | convert | 无 | partial | 1 | 无 |
| EditAboutPage | page | convert | 无 | partial | 1 | 无 |
| EditProfileNamePage | page | convert | 无 | partial | 1 | 无 |
| UsernameEditPage | page | convert | 无 | partial | 1 | 无 |
| EditReactionsPage2 | page | convert | 无 | partial | 1 | 无 |
| ShareableGroupLinkPage | page | convert | 无 | partial | 1 | 无 |
| ImageEditorPage | page（shell child） | convert | 无 | partial | 1 | 无 |
| ViewAllSignalConnectionsPage | page | convert | 无 | partial | 1 | 无 |
| CreateStoryViewerSelectionPage | page | convert | 无 | partial | 1 | 无 |
| EditStoryNamePage | page | convert | 无 | partial | 1 | 无 |
| PrivateStorySettingsPage | page | convert | 无 | partial | 1 | 无 |
| AddViewersPage | page | convert | 无 | partial | 1 | 无 |
| MyStorySettingsPage | page | convert | 无 | partial | 1 | 无 |
| AllExceptPage | page | convert | 无 | partial | 1 | 无 |
| OnlyShareWithPage | page | convert | 无 | partial | 1 | 无 |
| VerifyDisplayPage | page | convert | 无 | partial | 1 | 无 |
| VerifyIdentityPage2 | page | convert | 无 | partial | 1 | 无 |
| VerifyScanPage | page | convert | 无 | partial | 1 | 无 |
| ChatWallpaperPage2 | page | convert | 无 | partial | 1 | 无 |
| ChatWallpaperSelectionPage | page | convert | 无 | partial | 1 | 无 |
| CameraXPage | page（shell child） | convert | 无 | partial | 1 | 无 |
| VideoEditorPage | page | convert | 无 | partial | 1 | 无 |
| ManagePage | page | convert | 无 | partial | 1 | 无 |
| SetKeepMessagesPage | page | convert | 无 | partial | 1 | 无 |
| SetChatLengthLimitPage | page | convert | 无 | partial | 1 | 无 |
| FindByContentPage | page | convert | 无 | partial | 1 | 无 |
| SelectCountryPrefixPage | page | convert | 无 | partial | 1 | 无 |
| SelectContactPage | page | convert | 无 | partial | 1 | 无 |
| SharePage2 | page | convert | 无 | partial | 1 | 无 |
| EditNamePage | page | convert | 无 | partial | 1 | 无 |
| TransferPage | page | convert | 无 | partial | 1 | 无 |
| PrepareDevicePage | page | convert | 无 | partial | 1 | 无 |
| DonePage | page | convert | 无 | partial | 1 | 无 |
| WelcomePage | page | convert | 无 | partial | 1 | 无 |
| PermissionsPage | page | convert | 无 | partial | 1 | 无 |
| AllowNotificationsPage | page | convert | 无 | partial | 1 | 无 |
| LinkAccountPage | page | convert | 无 | partial | 1 | 无 |
| MessageSyncPage | page | convert | 无 | partial | 1 | 无 |
| PhoneNumberEntryPage | page | convert | 无 | partial | 1 | 无 |
| CountryCodePickerPage | page | convert | 无 | partial | 1 | 无 |
| CaptchaPage | page | convert | 无 | partial | 1 | 无 |
| VerificationCodeEntryPage | page | convert | 无 | partial | 1 | 无 |
| SignalLoginPaymentPage | page | convert | 无 | partial | 1 | 无 |
| SignalLoginInfoPage | page | convert | 无 | partial | 1 | 无 |
| SignalLoginViewDetailsPage | page | convert | 无 | partial | 1 | 无 |
| SignalLoginViewDetailsForManualSavePage | page | convert | 无 | partial | 1 | 无 |
| SignalLoginManualSaveConfirmationPage | page | convert | 无 | partial | 1 | 无 |
| SignalLoginCredentialEntryPage | page | convert | 无 | partial | 1 | 无 |
| TwoFactorSelectionPage | page | convert | 无 | partial | 1 | 无 |
| PasskeyVerificationPage | page | convert | 无 | partial | 1 | 无 |
| TotpEntryPage | page | convert | 无 | partial | 1 | 无 |
| AddUsernamePage | page | convert | 无 | partial | 1 | 无 |
| PinEntryForSvrRestorePage | page | convert | 无 | partial | 1 | 无 |
| PinCreatePage | page | convert | 无 | partial | 1 | 无 |
| PinEntryForRegistrationLockPage | page | convert | 无 | partial | 1 | 无 |
| PinEntryForSmsBypassPage | page | convert | 无 | partial | 1 | 无 |
| AccountLockedPage | page | convert | 无 | partial | 1 | 无 |
| ArchiveRestoreSelectionPage | page | convert | 无 | partial | 1 | 无 |
| RemoteRestorePage | page | convert | 无 | partial | 1 | 无 |
| LocalBackupRestorePage | page | convert | 无 | partial | 1 | 无 |
| EnterLocalBackupV1PassphrasePage | page | convert | 无 | partial | 1 | 无 |
| EnterAepForLocalBackupPage | page | convert | 无 | partial | 1 | 无 |
| EnterAepForRemoteBackupPreRegistrationPage | page | convert | 无 | partial | 1 | 无 |
| EnterAepForRemoteBackupPostRegistrationPage | page | convert | 无 | partial | 1 | 无 |
| QuickRestoreQrScanPage | page | convert | 无 | partial | 1 | 无 |
| DeviceTransferInstructionsPage | page | convert | 无 | partial | 1 | 无 |
| DeviceTransferSetupPage | page | convert | 无 | partial | 1 | 无 |
| DeviceTransferProgressPage | page | convert | 无 | partial | 1 | 无 |
| DeviceTransferCompletePage | page | convert | 无 | partial | 1 | 无 |
| FullyCompletePage | page | convert | 无 | partial | 1 | 无 |
| InternalSettingsPage | page | convert | 无 | partial | 1 | 无 |
| EducationPage | page | convert | 无 | partial | 1 | 无 |
| BackupKeyEducationPage | page | convert | 无 | partial | 1 | 无 |
| BackupKeyRecordPage | page | convert | 无 | partial | 1 | 无 |
| BackupKeyRecordManuallyPage | page | convert | 无 | partial | 1 | 无 |
| BackupKeyVerifyPage | page | convert | 无 | partial | 1 | 无 |
| ConfirmRecoveryKeyPage | page | convert | 无 | partial | 1 | 无 |
| SignalLoginViewDetailsPage2 | page | convert | 无 | partial | 1 | 无 |
| TypeSelectionPage | page | convert | 无 | partial | 1 | 无 |
| ConfirmSvrPinPage | page | convert | 无 | partial | 1 | 无 |
| MediaPreviewInvalidMacNotificationPage | page | convert | 无 | partial | 1 | 无 |
| GiftFlowConfirmationPage | page | convert | 无 | partial | 1 | 无 |
| ManageDonationsPage | page | convert | 无 | partial | 1 | 无 |
| WhoCanFindMeByPhoneNumberPage | page | convert | 无 | partial | 1 | 无 |
| CallLinkDetailsPage | page | convert | 无 | partial | 1 | 无 |
| EditCallLinkNamePage | page | convert | 无 | partial | 1 | 无 |
| GroupStorySettingsPage | page | convert | 无 | partial | 1 | 无 |
| StoryViewsPage | page | convert | 无 | partial | 1 | 无 |
| MyStoriesPage2 | page | convert | 无 | partial | 1 | 无 |
| CreateStoryWithViewersPage | page | convert | 无 | partial | 1 | 无 |
| ArchivePage | page | convert | 无 | partial | 1 | 无 |
| VerifyPage | page | convert | 无 | partial | 1 | 无 |
| YourRecoveryKeyPage | page | convert | 无 | partial | 1 | 无 |
| AppSettingsPage | page（shell child） | convert | 无 | partial | 7 | 无 |
| MediaBackupsAreOffBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| MonthlyDonationCanceledBottomSheetDialog | overlay | convert | 无 | partial | 1 | 无 |
| UpgradeToEnableOptimizedStorageSheet | overlay | convert | 无 | partial | 1 | 无 |
| EditCallLinkNameDialog | overlay | convert | 无 | partial | 1 | 无 |
| PromptBatterySaverDialog | overlay | convert | 无 | partial | 1 | 无 |
| TerminalDonationBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| Dialog | overlay | convert | 无 | partial | 1 | 无 |
| DonationPendingBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| ThanksForYourSupportBottomSheetDialog | overlay | convert | 无 | partial | 1 | 无 |
| ReenableScheduledMessagesDialog | overlay | convert | 无 | partial | 1 | 无 |
| ScheduleMessageFtuxBottomSheetDialog | overlay | convert | 无 | partial | 1 | 无 |
| ScheduleMessageTimePickerBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| SafetyNumberChangeDialog | overlay | convert | 无 | partial | 1 | 无 |
| GroupInviteSentDialog | overlay | convert | 无 | partial | 1 | 无 |
| ChooseGroupStoryBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| TurnOnNotificationsBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| RecaptchaProofBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| GroupLinkBottomSheetDialog | overlay | convert | 无 | partial | 1 | 无 |
| GroupStoryEducationSheet | overlay | convert | 无 | partial | 1 | 无 |
| CreateStoryFlowDialog | overlay | convert | 无 | partial | 1 | 无 |
| SignalConnectionsBottomSheetDialog | overlay | convert | 无 | partial | 1 | 无 |
| PermissionDeniedBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| KtDialog | overlay（shell child） | convert | 无 | partial | 1 | 无 |
| DonationErrorDialogsDialog | overlay | convert | 无 | partial | 1 | 无 |
| DonationErrorDialogsDialog2 | overlay | convert | 无 | partial | 1 | 无 |
| MultiselectForwardDialog | overlay | convert | 无 | partial | 1 | 无 |
| GroupLimitDialog | overlay | convert | 无 | partial | 1 | 无 |
| MuteDialog | overlay | convert | 无 | partial | 1 | 无 |
| CanNotSendPaymentDialog | overlay | convert | 无 | partial | 1 | 无 |
| RecipientHasNotEnabledPaymentsDialog | overlay | convert | 无 | partial | 1 | 无 |
| PinOptOutDialog | overlay | convert | 无 | partial | 1 | 无 |
| StoryDialogsDialog | overlay | convert | 无 | partial | 1 | 无 |
| OffloadedMediaDialogUtilDialog | overlay | convert | 无 | partial | 1 | 无 |
| RestoreProgressDialog | overlay | convert | 无 | partial | 1 | 无 |
| PermissionDeniedSheet | overlay | convert | 无 | partial | 1 | 无 |
| QrScanProblemDialog | overlay | convert | 无 | partial | 1 | 无 |
| EmojiPickerSheet | overlay | convert | 无 | partial | 1 | 无 |
| DoNotShareLoginBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| KeyLimitExceededDialog | overlay | convert | 无 | partial | 1 | 无 |
| MaxTwoFactorMethodsReachedDialog | overlay | convert | 无 | partial | 1 | 无 |
| ConfirmRemovePackDialog | overlay | convert | 无 | partial | 1 | 无 |
| RegistrationErrorDialog | overlay | convert | 无 | partial | 1 | 无 |
| ScreenDialog | overlay | convert | 无 | partial | 1 | 无 |
| Dialog2 | overlay | convert | 无 | partial | 1 | 无 |
| StickerConfirmRemoveFavoriteDialog | overlay | convert | 无 | partial | 1 | 无 |
| CreateBackupBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| RecoveryKeyPasteWarningDialog | overlay | convert | 无 | partial | 1 | 无 |
| MultiselectForwardBottomSheet | overlay | convert | 无 | partial | 1 | 无 |
| MultiShareDialogsDialog | overlay | convert | 无 | partial | 1 | 无 |
| DownloadMediaDialog | overlay | convert | 无 | partial | 1 | 无 |
| SaveToPasswordManagerDialog | overlay | convert | 无 | partial | 1 | 无 |
| MemberLabelEducationSheet | overlay | convert | 无 | partial | 1 | 无 |
| RecipientBottomSheetDialog | overlay | convert | 无 | partial | 1 | 无 |
| BlockUnblockDialog | overlay | convert | 无 | partial | 1 | 无 |
| BlockUnblockDialog2 | overlay | convert | 无 | partial | 1 | 无 |
| SignalProgressDialog | overlay | convert | 无 | partial | 1 | 无 |
| StoryGroupReplyDialog | overlay | convert | 无 | partial | 1 | 无 |
| CommunicationActionsDialog | overlay | convert | 无 | partial | 1 | 无 |
| CommunicationActionsDialog2 | overlay | convert | 无 | partial | 1 | 无 |
| DeleteDialog | overlay | convert | 无 | partial | 1 | 无 |
| DeleteDialog2 | overlay | convert | 无 | partial | 1 | 无 |
| DeleteDialog3 | overlay | convert | 无 | partial | 1 | 无 |
| DialogsDialog | overlay | convert | 无 | partial | 1 | 无 |
| VerifyIdentityActivityDialog | overlay | convert | 无 | partial | 1 | 无 |

## 缺口（页面迁移 agent 没做到的部分）

- **WebRtcCallPage**：No exported emulator frame exists for this unit, so visual geometry follows Android Compose source only.
- **WebRtcCallPage**：Real remote/local video, Picture-in-Picture, focus and swipe pager, overflow strip, participant long-press controls, reactions, hand raising, screen sharing and adaptive landscape grid remain unimplemented. See CallScreen.kt:322-557 and CallParticipantsPager.kt:47-104.
- **WebRtcCallPage**：Attached PendingParticipantsBottomSheet, CallLinkIncomingRequestSheet, ParticipantActionsSheet, AdditionalActionsPopup, ParticipantContextMenu details and status popups are represented only by basic controls or integration requests. Their source files are listed in manifest.json for this unit.
- **WebRtcCallPage**：Incoming call avatar/contact image, background blur and exact control button styling are approximated without image evidence. See IncomingCallScreen.kt:68-165.
- **WebRtcCallPage**：Control buttons currently change mock UI state. They do not place, answer, reject or end a real call. See CallScreenControlsListener.kt:16-39.
- **WebRtcCallPage**：The Android call screen uses transparent system bars and edge-to-edge layout in ComposeCallScreenMediator.kt:79-88. Foundation keeps the Harmony window in safe area, and this page does not yet extend all backgrounds into the system bars.
- **CalleeMustAcceptMessageRequestPage**：No exported emulator frame exists. Geometry follows callee_must_accept_message_request_dialog_fragment.xml:1-40 and the tonal button colors follow signal_styles.xml:100-103,140-148.
- **CalleeMustAcceptMessageRequestPage**：Recipient lookup is pending the migrated recipient repository. The text appears when recipientName is supplied, matching the Android LiveData update at CalleeMustAcceptMessageRequestActivity.java:72-75.
- **CalleeMustAcceptMessageRequestPage**：The avatar uses a generic converted person icon until the shared recipient photo component is implemented.
- **CalleeMustAcceptMessageRequestPage**：The ten-second dismiss timer starts on route readiness. Android starts it in onResume and cancels it in onPause, so background/resume timing needs lifecycle verification.
- **DeviceProvisioningPage**：Explorer exported no screenshot for this unit. Dialog size and color follow the Material 3 source theme and converted Signal palette, so visual fidelity is unverified. AndroidManifest.xml:75-86 and themes.xml:142-145.
- **DeviceProvisioningPage**：The linked-device account state is mocked false until the account repository is migrated. DeviceProvisioningActivity.java:25-29.
- **DeviceProvisioningPage**：Static UTG marks this activity as launcher, while AndroidManifest.xml:965-975 defines MainActivity as the normal MAIN/LAUNCHER target. This page is a provisioning deep-link dialog.
- **ShareInterstitialPage**：No exported emulator screenshot exists for this unit, so visual fidelity remains unverified.
- **ShareInterstitialPage**：The preview shows URL and domain from a local expression. It lacks asynchronous loading, failure text, thumbnail, title, description, site/date variants, SMS transport disabling, and cancellation behavior from LinkPreviewViewModel.java:25-45 and LinkPreviewView.java:122-217.
- **ShareInterstitialPage**：The selected recipient row uses names supplied by the route. Recipient resolution, note-to-self labels, and the adapter's comma localization are pending the migrated recipient repository. ShareInterstitialViewModel.java:31-44 and ShareInterstitialMappingModel.java:21-27.
- **ShareInterstitialPage**：The Send button enters a progress state but does not send a message or open the result dialog. ShareInterstitialActivity.java:174-184.
- **ShareInterstitialPage**：The Android editor opens and focuses the keyboard on entry. Equivalent focus and IME behavior is pending integration. ShareInterstitialActivity.java:121.
- **ShareInterstitialPage**：Footer button dimensions and the drawable's gradient divider are approximated because no device image exists and the Material theme provides their effective geometry. share_interstitial_activity.xml:46-89.
- **SharePage**：No screenshot evidence. Existing contact list and bottom bar approximate Android and omit states.
- **SharePage**：Share and recipient data are mock. Direct and single recipient flows clear navigation without forwarding data. Multi-recipient send remains pending.
- **SharePage**：Toolbar visibility and invalid-share behavior differ from Android. Media and text interstitial contracts are provisional, split-pane and selection limits are missing.
- **StickerPackPreviewActivityV2Page**：No campaign screenshot exists; visual fidelity is unverified.
- **StickerPackPreviewActivityV2Page**：Pack URI parsing, repository loading, unavailable and loaded states are not wired. The loading state is the only state reachable by default.
- **StickerPackPreviewActivityV2Page**：Sticker artwork, cover, pack count, official badge, toolbar scroll behavior, adaptive grid and visual styling remain incomplete.
- **StickerPackPreviewActivityV2Page**：Link and install actions are placeholders. Installation currently changes local state only; actual repository operations and feedback are missing.
- **StickerPackPreviewActivityV2Page**：Sticker pack share sheet, sticker preview sheet, favorite and removal confirmation dialogs, external sharing, clipboard and snackbar behaviors remain unimplemented.
- **DeepLinkEntryPage**：The current scaffold exposes no root deep-link receiver, so the URI is not forwarded and opening a deep link currently only reveals the root.
- **DeepLinkEntryPage**：Application lock, registration, migration and other startup guards are not connected.
- **BubbleConversationPage**：Mock header, two messages and composer only; real conversation list, media, overlays and intent handling are absent.
- **BubbleConversationPage**：Send action is unwired pending message pipeline.
- **ConversationPopupPage**：Root conversation selection and original intent extras are not forwarded because the shared root host interface is unavailable.
- **ConversationPopupPage**：Bubble-launched branch and inherited ConversationFragment conversation interface are not implemented.
- **ConversationPopupPage**：Transparent transient background is provisional; native popup window size, dimming and slide animations are not implemented.
- **ManagePendingAndRequestingMembersPage**：Only empty-state layout is implemented. Member rows, action menus, approval/denial and revoke confirmation dialogs are missing, including group link and mutation behavior.
- **ManagePendingAndRequestingMembersPage**：Actual group data, loading states, colors and typography require integration and visual validation. No screenshot evidence available.
- **ManagePendingAndRequestingMembersPage**：Android back navigation and GROUP_ID parameter are not yet connected.
- **RecipientDisappearingMessagesPage**：Custom duration selector is a placeholder; selection and formatting are unimplemented (ExpireTimerSettingsFragment.kt:110-112,168-182).
- **RecipientDisappearingMessagesPage**：Save currently closes without persisting or showing processing/errors; recipient data and mode are not decoded.
- **RecipientDisappearingMessagesPage**：Visual styling, custom summary, toolbar icon and background require source-based verification; no captured frames exist.
- **ApplicationMigrationPage**：Migration status is mocked as running; the null and completed states and automatic transition to next_intent are not wired to the migration service.
- **ApplicationMigrationPage**：Spinner dimensions, text headline typography and system bar background require verification against the Android theme and a device because screenshot evidence is unavailable.
- **PassphraseCreatePage**：The page remains in its loading state because asynchronous secret generation, service binding, key caching and destination handling are not connected.
- **PassphraseCreatePage**：The Android large inverse indeterminate progress drawable is represented by ArkUI LoadingProgress. Its exact appearance and animation have not been verified against a screenshot.
- **PassphrasePromptPage**：Authentication is unimplemented. Submit clears local input and device unlock is a placeholder, so unlock requires service integration.
- **PassphrasePromptPage**：The lottie_unlock animation is omitted pending @ohos/lottie integration. Android prompt_passphrase_activity.xml specifies a 72dp animation.
- **PassphrasePromptPage**：Failure help is unreachable until the authentication callback is connected. Invalid passphrase error state is unimplemented.
- **PassphrasePromptPage**：Debug action is displayed directly instead of within the overflow menu. LearnMoreTextView styling and password visibility animation are not reproduced.
- **PassphrasePromptPage**：Screen-lock preference uses an optional route parameter and defaults to false pending data-layer integration. No device screenshots were supplied and the layout has not been visually verified.
- **PassphrasePromptPage**：Help dialog appearance, support action and styling need integration. Compilation has not been checked.
- **NewConversationPage**：The picker is provisional. Contact and group lists, filtering, refresh, recipient selection, search results and their empty/loading/error states require the shared picker and data layer.
- **NewConversationPage**：Username setup banner, recipient context menu, voice/video calls, remove/block confirmations and result handling are not implemented.
- **NewConversationPage**：No screenshot evidence was available. Toolbar icons, sizing, and visual fidelity need source and device verification. The menu and FindByPage result contract need integration verification.
- **FindByPage**：Recipient lookup, input validation, progress, invalid-entry, network-error, not-found and invitation states are not implemented because the recipient service is unavailable.
- **FindByPage**：The QR scanner result and country selection are not returned to this page. Phone number formatting, country flag and country calling code are missing.
- **FindByPage**：The Android shared Compose settings scaffold, text field and button components are not yet available. The layout uses partial approximations and text glyphs for navigation icons. Colors, exact typography, focus and keyboard behavior need source-based verification.
- **FindByPage**：No screenshot or component tree evidence was available for this unit.
- **NewCallPage**：Recipient picker, contact search, selection and resulting calls are unavailable until the shared component and data layer are connected.
- **NewCallPage**：Refresh, lookup progress, errors and user messages are not wired to the data layer.
- **NewCallPage**：Toolbar menu is represented by a simple expanded list and needs visual alignment with Android DropdownMenus; no screenshots were available.
- **SingleContactSelectionPage**：ContactSearchView, recipient and group data, selection and selected_recipient result are not connected. The empty state is a provisional data-layer state.
- **SingleContactSelectionPage**：Contact permissions, directory refresh, unknown-recipient lookup and selection branches remain unimplemented (ContactSelectionListFragment.java:225-228, 450-455, 650-690).
- **SingleContactSelectionPage**：Keyboard autofocus on screens at least 600dp tall, filter animations, accessibility labels, and exact input styling remain unimplemented (ContactSelectionActivity.java:99-106; ContactFilterView.java:50-116).
- **SingleContactSelectionPage**：The empty-state and search control styling have not been verified against a screenshot. Toolbar layout is provisional.
- **GiphyPage**：The search service, two-column staggered GIF results, video playback, pagination, selection and save flow are not implemented. Loading remains visible until the data layer connects.
- **GiphyPage**：The poweredby_giphy drawable is missing from converted resources, leaving the black footer without its logo.
- **GiphyPage**：Search toolbar sizing, back icon and automatic keyboard focus are approximations without screenshot evidence. The full-screen error toast and saving progress dialog are not wired.
- **MediaSendV3Page**：Only a disabled gallery-permission empty-state scaffold is implemented. The default screen depends on launch arguments and is not resolved.
- **MediaSendV3Page**：Camera capture, media selection, preview, editing, text stories, forwarding, stickers, message composition, scheduling, permission requests, sending, dialogs, navigation and activity results are unimplemented.
- **MediaSendV3Page**：Gallery placeholder grid and permission illustration are absent. No screenshot evidence was available.
- **StoriesMultiselectForwardPage**：Mock media previews, recipient list with selection and forward button; group-story rules and full ContactSearch UI missing.
- **StoriesMultiselectForwardPage**：No screenshot evidence was available.
- **PassphraseChangePage**：Actual old passphrase validation and credential update are not implemented. The OK action validates the new fields only and does not report success.
- **PassphraseChangePage**：Passphrase disabled state uses a mock default. Error focus, pending button state, password clearing on lifecycle cleanup, and next-intent transition await integration.
- **PassphraseChangePage**：Android TextInputLayout error styling, button theme, window background and title bar require visual verification. No screenshot evidence was provided.
- **VerifyIdentityPage**：The PassphraseRequiredActivity application-state guard and dynamic theme lifecycle have not been wired to this host. The verification UI belongs to the separately migrated VerifyIdentityPage2 unit.
- **VerifyIdentityPage**：The replacement and parameter forwarding have not been verified by a build or runtime test.
- **AppSettingsNavigationPage**：The shared AppSettingsPage is currently a placeholder, so settings content is not yet visible.
- **AppSettingsNavigationPage**：Android split-pane list-detail layout, selection state and back handling are not implemented (AppSettingsNavigation.kt:90-132).
- **AppSettingsNavigationPage**：Feature-flag override persistence, theme recreation, activity intent handling and Google Pay result forwarding are not connected (AppSettingsNavigationActivity.kt:55-58,83-121).
- **AppSettingsNavigationPage**：The KtDialog and unauthorized banner are not rendered; registration navigation requires the shared banner implementation.
- **EditProxyPage**：Proxy preferences, host normalization, persistence, connection test and connection status are not connected. Save remains in a mock in-progress state for a nonempty address, EditProxyViewModel.java:39-80.
- **EditProxyPage**：Success and failure dialogs, their navigation and keyboard focus are not implemented, EditProxyFragment.java:170-200.
- **EditProxyPage**：Proxy sharing and opening the support article are not implemented, EditProxyFragment.java:98-101, 226-231.
- **EditProxyPage**：Layout uses standard ArkUI controls in place of unavailable shared controls. Exact toolbar theme, typography and dialog styling remain unverified without screenshots.
- **MyStoriesPage**：MyStoriesFragment is a separate migration unit, MyStoriesPage2. This wrapper cannot display its content until that unit and route are integrated.
- **MyStoriesPage**：No screenshot evidence was available. The transient wrapper theme has not been verified against the Android theme.
- **MyStoriesPage**：PassphraseRequiredActivity authentication and registration guards are not connected.
- **StorySettingsPage**：Story and receipt preferences, feature flags, archive settings, story data and changes are in-memory mocks with assumed initial values; persistence and live data are not connected.
- **StorySettingsPage**：New story, turn off and archive-duration handlers are unwired. Story list rows and their navigation are absent.
- **StorySettingsPage**：Archive duration label, update progress, active-story deletion confirmation and exact themed layout, icons and spacing remain to be implemented. No screenshot evidence was available.
- **StoryViewerPage**：Progress bars, header and tap-to-advance segment mock only; media/text stories, replies, views sheet and gestures are not implemented.
- **StoryViewerPage**：No screenshot evidence was available.
- **ChangeNumberLockPage**：No screenshot evidence was available. Dialog styling, text appearance and default background need visual verification against Android.
- **ChangeNumberLockPage**：Status is a mock navigation parameter and stays checking without the data layer. Confirmed phone number and error type are currently empty placeholders.
- **ChangeNumberLockPage**：The result dialog is an inline approximation and does not yet implement the exact Material dialog scrim and styling. The missing-metadata confirmation does not perform the unlock and queued jobs.
- **ChangeNumberLockPage**：No build was run for this unit. Static check only reports the expected unregistered route for this page.
- **ConversationSettingsPage**：Individual/group header, call bar and primary settings rows are mocked; note-to-self, release-notes, media sections, dialogs and data-driven branches are incomplete.
- **ConversationSettingsPage**：Block and contact actions are not wired to data layer.
- **ConversationSettingsPage**：No screenshot evidence was available.
- **CallInfoPage**：Mock call history rows and abbreviated settings links; full ConversationSettings screens and live call log data are not implemented.
- **CallInfoPage**：No screenshot evidence was available.
- **ChatWallpaperPage**：The activity host forwards to ChatWallpaperPage2, which must be implemented and registered separately. The shared wallpaper view model and Android recipient identifier are not connected yet.
- **ChatWallpaperPage**：The Android passphrase-required activity guard and dynamic theme lifecycle are not connected to this host.
- **ChatWallpaperPage**：The automatic replacement navigation has not been verified on a HarmonyOS device. The source uses a NavHostFragment within the activity rather than a second activity.
- **ChatWallpaperPreviewPage**：Swiper uses color placeholders instead of repository wallpapers and dark-mode dimming (ChatWallpaperPreviewActivity.java:80-84).
- **ChatWallpaperPreviewPage**：Recipient-specific bubble colors and emoji rendering are approximated; set-wallpaper pop uses mock index only.
- **ChatWallpaperPreviewPage**：No screenshot evidence was available.
- **OldDeviceTransferPage**：Existing transfer status does not automatically navigate to setup and the inactive transfer service is not stopped on resume.
- **OldDeviceTransferPage**：System AlertDialog approximates the Android Material confirmation dialog. Typography, theme background, layout weighting, button styling, and RTL image flipping need visual verification. No screenshot evidence is available.
- **OldDeviceTransferPage**：The previous Android device host may have a prior fragment on its own navigation stack; the current stop action pops the Harmony route and requires integration verification.
- **QuickTransferOldDevicePage**：Transfer button is unwired pending biometric and transfer services; loading, success sheet, error and outdated-device dialogs, backup-age branch and restore-method selection are not implemented.
- **QuickTransferOldDevicePage**：The learn-more link is not clickable and the formatted body and separate label do not reproduce Android link styling. The lock symbol is absent.
- **QuickTransferOldDevicePage**：No screenshot evidence was available; exact dimensions and theme require visual verification. State and events have not yet been moved into an MVVM view model.
- **ViewOnceMessagePage**：Black full-screen frame with close control and placeholder image/video layout; decrypted media and view-once lifecycle are not integrated.
- **ViewOnceMessagePage**：No screenshot evidence was available.
- **StickerManagementPage**：Tabs, pack list mock and navigation to pack preview only; search, selection mode, reorder, delete dialogs and forward sheet are absent.
- **StickerSearchPage**：Search field and placeholder grid implemented; real sticker search, pack rail, long-press menus and URI result are mock-only.
- **StickerSearchPage**：No screenshot evidence was available.
- **SubmitDebugLogPage**：Banner, mock log scroller, search mode with level chips and submit/close buttons implemented; real log generation, WebView viewer, save, slow-log dialog and success flow are not wired.
- **SubmitDebugLogPage**：No screenshot evidence was available.
- **MediaPreviewPage**：Mock pager, toolbar and thumbnail rail; video playback, captions, menus, dialogs and navigation from MediaPreviewFragment are not implemented.
- **MediaPreviewPage**：Share action unwired.
- **MediaPreviewPage**：No screenshot evidence was available.
- **MediaViewerPage**：Mock pager, icon toolbar, overflow menu and album rail; zoom, playback and delete confirmation dialogs missing.
- **MediaViewerPage**：Forward/share/delete/edit unwired to data and overlays.
- **MediaViewerPage**：No screenshot evidence was available.
- **AvatarPreviewPage**：Pinch zoom uses local scale mock; shared PhotoView zoom levels and glide load/finish-on-error not wired.
- **AvatarPreviewPage**：Recipient display name and avatar are placeholder assets; recipient_id param not consumed.
- **AvatarPreviewPage**：No screenshot evidence was available.
- **PhotoEditorPage**：Inline HUD mock with draw/text/blur/sticker tool selection; no canvas, crop, blur faces or sticker pipeline.
- **PhotoEditorPage**：Photo URI input and bitmap persistence are not connected.
- **StarredMessagesPage**：Starred data observation and persistent unstar are mock-only. The initial mock loads an empty list; actual records and error handling require the data layer (StarredMessagesViewModel.kt:23-54).
- **StarredMessagesPage**：The populated list is a minimal text placeholder and does not reproduce the Android ConversationAdapter, date grouping, media, quote rendering, or video playback.
- **StarredMessagesPage**：Message and quote navigation is deferred until thread recipient and message position can be resolved and the conversation host accepts them.
- **StarredMessagesPage**：Screenshot evidence is unavailable. Theme, toolbar, and typography fidelity are based on source and were not visually checked.
- **StarredMessagesPage**：No project build was run. Page static check reports only the integration-deferred unregistered route finding.
- **MediaOverviewPage**：Media data, grouped grid and detail lists, selection, media viewing and save/delete flows are not implemented. The view uses an empty data placeholder.
- **MediaOverviewPage**：All-thread mode defaults, tab count and sort are not yet derived from thread_id; a thread title is not resolved.
- **MediaOverviewPage**：The sort chooser is an inline list rather than the source single-choice dialog. The tab indicator, swipe navigation, theming, precise spacing and toggle animation require integration.
- **MediaOverviewPage**：Offloaded media dialogs, progress, storage settings navigation and media actions have not been wired.
- **BlockedUsersPage**：The initial blocked-recipient list is mocked empty. Real list, row rendering and unblock confirmation are absent, see BlockedUsersFragment.java:52-83.
- **BlockedUsersPage**：The contact picker has only a search field. Contact results, keyboard focus, self-block prevention, group/person confirmation, block operation and event messages are not implemented, see BlockedUsersActivity.java:74-90, 108-171, 178-220.
- **BlockedUsersPage**：No screenshot evidence was available. Text styles, theme and toolbar spacing need visual verification.
- **CreateProfilePage**：Group editing branches, toolbar and passed intent arguments are not implemented (CreateProfileFragment.java:162-222).
- **CreateProfilePage**：Avatar background, camera badge, selected image, picker result, support link, privacy state and phone-numberless branch are not implemented.
- **CreateProfilePage**：Submission, validation by grapheme and byte length, error state, reveal animation and destination handling remain unimplemented. The default privacy value and empty form are mock data.
- **CreateProfilePage**：Text field styling and avatar rendering are approximations without screenshots.
- **EditProfilePage**：Avatar image uses a placeholder and avatar click behavior does not yet distinguish edit and preview states.
- **EditProfilePage**：Profile row icons, disabled-state explanation, username option and deletion dialogs, tooltip, error indicators, busy state and sustainer sheet remain unimplemented; EditProfileScreen.kt:113-220, 225-498.
- **EditProfilePage**：Profile data, username link visibility and screen results are mock or unwired. Visual fidelity is unverified because no screenshot evidence was supplied.
- **NicknamePage**：Recipient loading and avatar, save/delete persistence and completion, delete confirmation, note length countdown, clear controls and initial keyboard focus remain unimplemented.
- **NicknamePage**：Editing flag and canSave are provisional mock state and require alignment with NicknameViewModel.
- **NicknamePage**：Visual fidelity, typography and navigation control need verification against Android source. No captured frames were available.
- **PaymentsPage**：No screenshot evidence was available, so visual fidelity is unverified.
- **PaymentsPage**：Activated payment screen is incomplete: balance formatting, exchange refresh, payment activity, information cards, overflow menu and related navigation are missing.
- **PaymentsPage**：Activation confirmation, external terms, payment lock prompt, update and deactivation dialogs and their state handling are missing. Activation displays indefinite mock loading.
- **PaymentsPage**：Availability and initial state are mocked without SignalStore data; disabled-region branch, seen state, recovery triggers, event errors and direct payment details entry are not wired.
- **PaymentsPage**：MoneyView and shared failure banner are not implemented. Introducing card border and some theme details are not replicated.
- **CreateSvrPinPage**：PinOptOutDialog and browser navigation await integration; menu placement and its learn-more item are not yet reproduced.
- **CreateSvrPinPage**：Weak PIN validation handles ASCII digits but does not normalize Unicode numeric characters as Android does.
- **CreateSvrPinPage**：Exact Material text-field and button styling, toolbar overflow, keyboard icon, focus behavior, progress animation, and weak PIN shake are not reproduced.
- **CreateSvrPinPage**：No screenshot evidence was available. Android plural-based PIN length label is represented by a requested string and does not distinguish alphanumeric wording.
- **CreateSvrPinPage**：The forgot-PIN argument and activity next-intent continuation require integration with the logic layer.
- **SvrMigrationPage**：PIN opt-out overlay and browser action await integration and are currently inert.
- **SvrMigrationPage**：Registration lock, existing PIN and lock status use mock route parameters. Default state can differ from the actual account.
- **SvrMigrationPage**：No screenshot evidence was available. The Android registration theme background, title typography, button styling and toolbar icon require visual verification and refinement.
- **TurnOffContactJoinedNotificationsPage**：The positive action currently dismisses without changing data because notification and storage logic is not yet migrated.
- **TurnOffContactJoinedNotificationsPage**：Dialog styling and backdrop are provisional. The Android activity uses MaterialAlertDialogBuilder with TextSecure.DialogActivity and no screenshots are available. Outside-tap dismissal and asynchronous pending state require integration.
- **ContactSharePage**：SharedContactSource and RecipientId parcelables are temporarily represented as strings. Typed source data and contacts result need business-model integration.
- **ContactSharePage**：Child screen result propagation and cancellation depend on the not-yet-integrated SelectContactPage and SharePage2. Full flow and return behavior remain unverified.
- **ContactSharePage**：No screenshot evidence was available. Parent navigation host has no visible content of its own.
- **SharedContactDetailsActivityV2Page**：The typed Contact Parcelable is represented as Object pending integration with the migrated contact model.
- **SharedContactDetailsActivityV2Page**：Fragment restoration across activity recreation and Android task lifecycle have not been verified on HarmonyOS.
- **SharedContactDetailsActivityV2Page**：The transient host background uses the foundation theme fallback and has not been verified against the Android activity theme.
- **PlacePickerPage**：Map is a blank placeholder. Interactive camera, my-location control, theme styling and marker animation are not implemented because the map provider is not integrated.
- **PlacePickerPage**：Initial position uses the Android permission-denied fallback and address loading remains pending until geocoding is connected. The Android no-result branch hides the sheet.
- **PlacePickerPage**：The accept control intentionally remains unwired. Snapshot generation, progress, error handling and return of ADDRESS and JPEG URI are required before it can complete. Static check reports unwired-handler at PlacePickerPage.ets.
- **PlacePickerPage**：Marker shadow, divider, chat-color tint, exact sheet behavior and measured typography are not yet reproduced. No screenshot evidence is available.
- **MainPage**：Only the selectable Chats, Calls and Stories tabs and primary action placeholders are represented. Their actual lists, toolbars, icons, counts, empty states, search and secondary camera action are missing.
- **MainPage**：MainActivity owns a large set of attached conversation, call, story and settings fragments, dialogs and sheets listed in the manifest. Their UI, state branches and outgoing navigation are not implemented in this shell.
- **MainPage**：The tab controls and action buttons are approximations. Adaptive navigation rail, animations, exact typography and color styling, inset handling and accessibility descriptions require source-based implementation.
- **MainPage**：Conversation data, account state, calls, stories, permissions and notifications are not connected. The UI is a placeholder and is not visually or functionally equivalent to Android.
- **PinRestorePage**：SVR recovery, remaining attempts, success/profile routing and lock navigation are not connected. The submission currently reports a network error after local validation, without making a recovery request.
- **PinRestorePage**：Incorrect PIN and help state cannot currently be reached without the recovery response. The static checker reports render-state-never-changes for this state.
- **PinRestorePage**：Help and skip confirmation render inline rather than as modal Material dialogs, and the formatted help content and button styling need visual validation.
- **PinRestorePage**：Progress indicator, keyboard persistence, focus and IME handling remain incomplete. No screenshot evidence was available.
- **CreateGroupPage**：RecipientPicker shared component is not implemented in the foundation. Contact list, selectable chips, selection limits, selected count title, and selected-state next button are missing.
- **CreateGroupPage**：FindByPage results are not consumed and recipient lookup, progress dialog, errors and selected-ID resolution are missing. The Skip action advances with an empty mock list without the Android lookup; the success-result propagation is not connected.
- **CreateGroupPage**：No screenshots were available. Search field, action rows, top bar and floating button require visual verification against the Android Compose components.
- **AddToGroupsPage**：No screenshot evidence was available and the source-based toolbar dimensions and spacing need visual verification.
- **AddToGroupsPage**：The group picker, filtered list, selection limits, existing memberships and single-group confirmation dialog are missing until shared picker and group data are available.
- **AddToGroupsPage**：Success, invite, legacy-group and error messages and group-add operations are not implemented. AddToGroupsViewModel.kt:130-132 explicitly throws for Android multi-selection.
- **AddToGroupsPage**：The toolbar back glyph and colors need parity review. The multi-selection button is disabled while the picker is unavailable.
- **AddMembersPage**：The shared RecipientPicker is not yet available. Contact search, displayed contacts, existing member selection and selection limits are missing. The Done button remains disabled until selection and confirmation are implemented.
- **AddMembersPage**：Member-count title, lookup progress and errors, legacy group restriction, confirmation dialog and result propagation are not implemented. See AddMembersActivity.kt:115-135, 158-210 and 251-305 and AddMembersViewModel.kt:46-84.
- **AddMembersPage**：No screenshot evidence was available. Exact Compose styling and safe-area background need verification.
- **AddGroupDetailsPage**：No screenshot evidence is available. Exact styling and theme fidelity remain unverified.
- **AddGroupDetailsPage**：Recipient IDs are not read or resolved, selected member rows and removal confirmation are absent, and the empty-member message is always shown.
- **AddGroupDetailsPage**：Same-member groups and discard confirmation are absent, including their conversation navigation.
- **AddGroupDetailsPage**：Avatar picker and disappearing-message selection results are not restored. The timer value and initial preference are not displayed.
- **AddGroupDetailsPage**：Create currently only sets a loading flag. Group creation, error feedback, success navigation and invite flow require data integration.
- **AddGroupDetailsPage**：Name truncation, automatic focus, loading treatment, accessible labels, and exact layout and colors remain incomplete.
- **ChooseNewAdminPage**：The list is empty until non-admin full group members are supplied, and placeholder rows do not reproduce the shared member avatar, badge, or label UI.
- **ChooseNewAdminPage**：The selected-admin update, group leave, progress completion, success navigation, and error toast require the group data layer and are not implemented (ChooseNewAdminActivity.java:91-98,124-135). The progress state remains active after a press until that integration is added.
- **ChooseNewAdminPage**：No screenshot evidence exists for this unit, so visual fidelity remains unverified.
- **ClientDeprecatedPage**：Update action is not connected to a platform store and is reported as unwired-handler by the static checker.
- **ClientDeprecatedPage**：The warning confirmation closes the overlay but cannot persist megaphone completion or finish the page until the repository is integrated.
- **ClientDeprecatedPage**：Warning dialog uses an approximate inline surface without Material dialog dimming, focus management or matching theme typography and spacing. Modal hit testing requires integration.
- **ClientDeprecatedPage**：The headline and body text styles are approximate, with no screenshot evidence available.
- **ClockSkewPage**：Adjust date is currently unwired and cannot open system settings.
- **ClockSkewPage**：Skew detector and resume lifecycle are not wired, so the screen does not automatically dismiss or refresh after returning from settings.
- **ClockSkewPage**：Device date and time use a locale string without Android's long timezone name, and the formatted string resource requires runtime verification.
- **ClockSkewPage**：Centering within the weighted scrolling area, typography and shared button visual details require verification against the Android Compose theme. No screenshot evidence was available.
- **RecaptchaProofPage**：The intercepted captcha token is not submitted because the migrated challenge service and stored challenge are unavailable. Verification cannot finish until this is integrated (RecaptchaProofActivity.java:101-151).
- **RecaptchaProofPage**：The delayed progress dialog, failure toast, retry branches, last-viewed timestamp, cache clearing and activity result are not yet implemented (RecaptchaProofActivity.java:69,82,101-151).
- **RecaptchaProofPage**：The Android staging URL varies by build configuration. The UI currently uses the production URL from app/build.gradle.kts:302.
- **WallpaperImageSelectionPage**：MediaGalleryPage is an empty placeholder without selection/back callbacks, so the gallery is blank and crop navigation and result propagation are not implemented. The generic back callback is provisional until the shared gallery contract is extended.
- **WallpaperImageSelectionPage**：No screenshot evidence exists for this page.
- **WallpaperCropPage**：Image drag, pinch, crop geometry and blur rendering are not implemented. The blur switch changes its state only.
- **WallpaperCropPage**：Set wallpaper is unwired. Rendering, progress, error handling and result propagation are missing, so the static checker reports an unwired-handler GATE.
- **WallpaperCropPage**：Recipient-specific message, bubble colors, status icon and Android drawable styling are not yet reproduced. There was no screenshot evidence for visual comparison.
- **QrImageSelectionPage**：MediaGalleryPage is currently a placeholder, so folders, media, permission states and selection are not rendered. Its interface exposes only onNavigate and does not yet emit selected media. The result URI is not returned to callers until that shared interface and integration are implemented.
- **QrImageSelectionPage**：Dark background is applied to the host only. Full dark theme and edge-to-edge insets require shared gallery integration.
- **UsernameQrScannerPage**：Camera access remains unwired and camera preview, crosshair and QR detection are absent. Gallery permission and selected-image processing are not connected.
- **UsernameQrScannerPage**：Recipient lookup, result propagation, progress dialog and error dialog are not implemented. Close and gallery icons are temporary text placeholders, and precise styling is unverified without screenshots.
- **EditReactionsPage**：Forced dark mode is forwarded as arg_dark but requires the destination to apply it. The Android activity inherits authentication and restores its fragment after recreation; these host lifecycle behaviors require integration.
- **CheckoutFlowPage**：Donation view lacks badge preview, currency selection, donation type toggle, amounts, subscription controls and payment method selection from DonateToSignalFragment.kt:127-285.
- **CheckoutFlowPage**：Gift view shows initial loading only. Badge, pricing, currency, retry and ready states from GiftFlowStartFragment.kt:67-125 are not implemented, so Next remains disabled.
- **CheckoutFlowPage**：Gateway selector, PayPal progress and confirmation, learn-more sheet, cancellation and update dialogs, pending donation and error overlays are not implemented.
- **CheckoutFlowPage**：Payment processing, returned result, destination navigation for card, iDEAL and bank transfer, and AppSettings shell transition require integration.
- **CheckoutFlowPage**：No screenshot evidence was available. Toolbar and page layout need visual comparison, including replacing the provisional cancel control with the Android navigation icon.
- **MessageBackupsCheckoutPage**：The host only forwards to the initial education or type selection route. The remaining stage transitions, back behavior and child result flow require the shared backup-flow controller.
- **MessageBackupsCheckoutPage**：Payment, deletion-in-progress handling, billing availability, authentication, credential manager, error dialogs and sheets are not wired; they require platform and business integration.
- **MessageBackupsCheckoutPage**：The currentBackupTier input is an interim approximation of persisted state. The default with no current tier follows the Android education branch.
- **MessageBackupsCheckoutPage**：No screenshot evidence was available. The host itself has no visible content while a child screen is displayed.
- **VerifyBackupKeyPage**：Shared EnterKeyScreen has no implementation or usable exported signature in the Harmony project. Key input, autofill, validation, error state, next button, scrolling, keyboard insets and screenshot protection are absent.
- **VerifyBackupKeyPage**：Forgot key is disabled until biometric authorization and navigation are integrated. Learn more link is visual only and needs browser integration.
- **VerifyBackupKeyPage**：Layout gutters, typography and dark theme fidelity are incomplete and no screenshot evidence is available.
- **TwoFactorVerifyPage**：Initial loading remains active until the two-factor repository is integrated. Method discovery, transitions and network failure are not connected (TwoFactorVerifyViewModel.kt:106-134).
- **TwoFactorVerifyPage**：Passkey ceremony, verification, code submission, errors, progress and successful result are not implemented; no simulated verification is performed (TwoFactorVerifyViewModel.kt:141-222).
- **TwoFactorVerifyPage**：Shared CodeEntryField is unavailable, so the current input is a visual placeholder; method icons, card styling, theme typography, modal dialogs and progress behavior need fidelity work (TwoFactorVerifyScreen.kt:119-145, 202-237, 278-297).
- **TwoFactorVerifyPage**：Static check reports render-state-never-changes for hasAuthenticatorApp and submitting, whose transitions require the missing repository; route registration is pending integration. No screenshots were available.
- **SignalLoginVerifyPage**：Credential validation is only a length and account-ID shape approximation. AccountEntropyPool validation and comparison with actual saved credentials are not connected, and Next does not claim verification success.
- **SignalLoginVerifyPage**：Account ID visual formatting, recovery-key multiline formatting, beta badge, field errors, dialogs, adaptive two-pane layout, icons and exact Material styling remain unimplemented.
- **SignalLoginVerifyPage**：Help and Next handlers are unwired and static checking reports them. No screenshot evidence was available.
- **GroupsInCommonPage**：The named-groups repository and recipient data have not been migrated. The initial group list is empty and does not update.
- **GroupsInCommonPage**：Group avatars use a placeholder circle until the shared AvatarImage is implemented.
- **GroupsInCommonPage**：Group selection is not connected to conversation navigation, and authentication and lifecycle restoration are pending integration.
- **GroupsInCommonPage**：Toolbar typography, navigation icon, theme colors, and spacing need verification against the shared Compose components. No screenshot evidence was available.
- **MemberLabelPage**：PassphraseRequiredActivity authentication and restoration behavior are not connected. Android requires a GroupId.V2 Parcelable but the shared Harmony model is not defined; this host forwards group_id as Object. Missing group_id returns instead of reproducing Android's non-null assertion.
- **QuickstartRestorePage**：Storage permission request and denial state, backup import, attachment restoration and progress events are not connected. The status is mock-only and does not perform a restore.
- **QuickstartRestorePage**：Completion and failure notifications and navigation to MainPage are not implemented until restore callbacks exist.
- **QuickstartRestorePage**：The debug-log title tap threshold is implemented, but the remaining-taps toast is missing.
- **QuickstartRestorePage**：Horizontal gutter is 24vp, matching Android sw360dp; the 16dp narrow-screen variation and precise Material typography and progress dimensions need visual verification.
- **RegistrationPage**：The existing registration back stack is not restored. This temporary host always opens WelcomePage and therefore ignores a requested start_destination and saved progress (RegistrationNavigation.kt:448-485).
- **RegistrationPage**：start_fresh and next_intent are forwarded as untyped parameters only. Completion, optional next intent, and MainPage return are not connected (RegistrationActivity.kt:61-76).
- **RegistrationPage**：Android registration navigation handles back events and route-specific transitions that require a shared registration-flow controller (RegistrationNavigation.kt:461-490).
- **RegistrationPage**：No captured screenshot or component tree exists for this unit.
- **InternalConversationSpringboardPage**：Toggle state is local and passed as a navigation parameter; the test page must consume it and restore state across recreation.
- **InternalConversationSpringboardPage**：The toggle row is activated through the switch only, while Android Rows.ToggleRow makes the entire row clickable.
- **InternalConversationSpringboardPage**：The back icon uses a text glyph and the shared Scaffolds.Settings, Rows.TextRow and Rows.ToggleRow are approximated; exact visual fidelity requires the shared components. No screenshot evidence is available.
- **InternalConversationTestPage**：The Android paging controller loads and caches batches of 25 of 500 random message elements. This implementation generates all items once, with no paging, adapter recycling measurements or first-render timing (InternalConversationTestViewModel.kt:13-23, InternalConversationTestFragment.kt:85-107).
- **InternalConversationTestPage**：The real ConversationAdapterV2 bubble styling, send-state indicators, timestamps, colorizer and message rendering are approximated. Dimensions and colors require visual validation and shared conversation components (InternalConversationTestFragment.kt:69-77, 110-111).
- **InternalConversationTestPage**：The click toast is represented for tapping a bubble. Android also handles long and double taps and many distinct message actions with the same toast; those gestures and semantics remain unwired (InternalConversationTestFragment.kt:114-357).
- **InternalConversationTestPage**：There was no screenshot evidence for this unit.
- **InvitePage**：The share action is unwired pending platform chooser integration, so the edited invitation cannot yet be shared.
- **InvitePage**：Arrow and share glyphs are placeholders. Settings scaffold typography and exact text-field dimensions, cursor placement and capitalization behavior need visual verification.
- **InvitePage**：Default text resource initialization is only attempted when a host resource manager is available. The screen has no captured visual evidence.
- **AvatarPickerPage**：No screenshot evidence; layout follows AvatarPickerScreen.kt and default mock avatars only.
- **AvatarPickerPage**：Photo avatars and save path use mock media until repository and AvatarSelectionActivity media result are integrated.
- **AvatarPickerPage**：Crossfade on current avatar, grid scroll-into-view animation, and selected-avatar size lerp not implemented (AvatarPickerScreen.kt:122-127, 270-333).
- **AvatarPickerPage**：Android horizontalGutters on action row uses double gutter on wide layouts — wide inset not replicated without breakpoint.
- **TextAvatarCreationPage**：EmojiEditText jumbo emoji and Avatars.getTextSizeForLength dynamic sizing approximated with stepped font sizes (AvatarPickerItem.kt:53-55).
- **TextAvatarCreationPage**：avatar_color_item_ring selection drawable not migrated; color cells use border overlay only (avatar_color_item.xml).
- **TextAvatarCreationPage**：Tab 0 auto-focus keyboard on appear not fully replicated (TextAvatarCreationFragment.kt:143-146).
- **VectorAvatarCreationPage**：No UTG screenshots; layout verified against vector_avatar_creation_fragment.xml and VectorAvatarCreationFragment.kt only.
- **VectorAvatarCreationPage**：Default vector/color when `vectorAvatar` param is absent uses mock avatar_abstract_01 + A130 until AvatarPicker navigation is wired.
- **VectorAvatarCreationPage**：Selected color ring approximates avatar_color_item_ring (3vp stroke) because the ring drawable is not in resource_mapping.md.
- **ConfirmBackupKeyDisplayPage**：No screenshot or view-tree evidence; layout follows MessageBackupsKeyVerifyScreen.kt and EnterKeyScreen.kt.
- **ConfirmBackupKeyDisplayPage**：Recovery key input uses spaced chunk display without full BackupKeyVisualTransformation offset mapping; validation uses AccountEntropyPool-style normalization only.
- **ConfirmBackupKeyDisplayPage**：Password autofill helper and mono line-height details from EnterKeyScreen.kt are not replicated.
- **ConfirmBackupKeyDisplayPage**：completeVerification uses popToName('VerifyBackupKeyPage') when present; other entry stacks may need integration adjustment.
- **ForgotBackupKeyPage**：Account entropy pool backup key is mocked; subtitle branch for newLocalBackupsEnabled not shown until SignalStore.backup is integrated.
- **ForgotBackupKeyPage**：Password-manager save completes with mock success; real CredentialManager flows and error dialogs are implemented in UI but error path only reachable once data layer calls onBackupKeySaveError.
- **ForgotBackupKeyPage**：Copy uses system pasteboard rather than Util.copyToClipboardSensitive labeling.
- **ForgotBackupKeyPage**：RecordScreenBackHandler exit dialog mirrors Next mode; Passkey / CreateNewKey modes are out of scope for this unit.
- **ForgotBackupKeyPage**：No UTG evidence frames for visual verification.
- **GiftFlowRecipientSelectionPage**：No UTG screenshot or component-tree evidence for this unit.
- **GiftFlowRecipientSelectionPage**：Recipient list, recents and contacts are mock data; ContactSearch paging, PUSH-only individuals, exclude-self, and safety-number flows are not implemented.
- **GiftFlowRecipientSelectionPage**：Story avatar ring is a simplified border; real AvatarImageView and BadgeImageView story ring differ from Android ContactSearchAdapter displayStoryRing.
- **GiftFlowRecipientSelectionPage**：ContactSearchError toasts (hard limit, non-selectable group) and SafetyNumberBottomSheet callbacks from MultiselectForwardFragment are not wired.
- **GiftFlowRecipientSelectionPage**：Split-pane title layout from MultiselectForwardScreen when isSplitPane is not implemented (desktop/tablet).
- **GiftFlowRecipientSelectionPage**：Bottom bar auto-send path for selectSingleRecipient uses immediate navigation without MultiselectForward state machine or keyboard dismiss animation.
- **SelectFeaturedBadgePage**：No UTG screenshots; visual details follow SelectFeaturedBadgeScreen.kt and BadgeGrid.kt only.
- **SelectFeaturedBadgePage**：Badge list uses mock donations until profile/recipient data layer is connected.
- **SelectFeaturedBadgePage**：Avatar and badge thumbnails are solid color placeholders, not network badge assets.
- **SelectFeaturedBadgePage**：Save is synchronous mock success; SAVING stage is not held for async work yet.
- **SelectFeaturedBadgePage**：Failed-to-update-profile snackbar is reachable via long-press on the section header for alternate-state preview until repository failure handling is wired.
- **BadgesOverviewPage**：Repository-driven badge list, internet connectivity, faded badge id, profile display toggle persistence, and failed-update snackbar depend on BadgesOverviewRepository — only mock data and immediate toggle UI are implemented.
- **BadgesOverviewPage**：Expired donate navigation pushes AppSettingsNavigationPage without distinct boost vs subscription deep links until shell routing exists.
- **BlockedUsersPage2**：Blocked recipient list is empty by default; real data, blocked-at date formatting and avatar rendering await the data layer.
- **BlockedUsersPage2**：Unblock dialog is a local placeholder; full person/group/release-notes copy from BlockUnblockDialog.java:95-127 is not branched.
- **BlockedUsersPage2**：Add-user navigation is exposed only through onAddBlockedUser; PaymentRecipientSelectionPage is opened by the host activity.
- **BlockedUsersPage2**：No screenshot evidence was available for visual verification.
- **AccountSettingsPage**：No device screenshots; layout verified from AccountSettingsScreen.kt and AccountSettingsState previews only.
- **AccountSettingsPage**：Phone-numberless Signal Login / 2FA sections render only when signalLogin is non-null; default mock is standard phone account until data layer loads state.
- **AccountSettingsPage**：MaxTwoFactorMethodsReachedDialog UI is a host flag only; overlay unit must render the dialog.
- **AccountSettingsPage**：Pin disable / registration lock / 2FA removal / delete / wipe actions are mocked without server or SVR integration.
- **AccountSettingsPage**：Dropdown menu subtitles for authenticator app and passkey (Android TWO_LINE_MENU_ITEM_PADDING) are simplified to single-line menu entries.
- **TotpCodeEntryPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TotpSetupPage**：Open authenticator app button does not launch an external handler until platform URI integration lands (TotpSetupFragment.kt:64-73); copy key, continue, dialogs, and back navigation are implemented.
- **TotpSetupPage**：Shared Compose Scaffolds.Settings / Buttons.MediumTonal / Buttons.LargeTonal / Dialogs.SimpleMessageDialog are inlined with equivalent layout tokens because shared_ui placeholders are not implemented (foundation.md).
- **ExportAccountDataPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **LinkedDeviceAccountSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PasskeySetupPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SettingsSignalLoginDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TwoFactorNameEntryPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AppearanceSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AppIconSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AppIconTutorialPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BackupsSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **LocalBackupsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BackupKeyDisplayPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RemoteBackupsSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberAccountLockedPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberCaptchaPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberConfirmPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberCountryCodePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberEnterCodePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberEnterPhoneNumberPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberPinDiffersPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberRegistrationLockPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChangeNumberVerifyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChatsSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChatFoldersPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChooseChatsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CreateFoldersPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DataAndStorageSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **HelpSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **LicensePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalBackupPlaygroundPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DataSeedingPlaygroundPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalDonorErrorConfigurationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalPendingOneTimeDonationConfigurationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalStoryDialogLauncherPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalTerminalDonationConfigurationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalIssuesPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalRemoteConfigPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalSearchPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalSqlitePlaygroundPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalStorageServicePlaygroundPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalSvrPlaygroundPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **LabsSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GlobalMutedNotificationsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **NotificationsSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AddAllowedMembersPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **NotificationProfileCreatedPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **NotificationProfileDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditNotificationProfilePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **NotificationProfilesPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditNotificationProfileSchedulePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SelectRecipientsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AdvancedPrivacySettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ExpireTimerSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PhoneNumberPrivacySettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PrivacySettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ScreenLockSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ManageStorageSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CreditCardPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BankTransferDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **IdealTransferDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BankTransferMandatePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DonationReceiptDetailPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DonationReceiptListPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AppUpdatesSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **UsernameLinkQrColorPickerPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **UsernameLinkSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GroupPermissionsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalConversationSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CustomNotificationsSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MutedNotificationsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SoundsAndNotificationsSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SharedContactDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChatColorSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CustomChatColorCreatorPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MultiselectForwardPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MentionsPickerFragmentV2Page**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeleteAccountCountryCodePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeleteAccountPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **OldDeviceTransferCompletePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **OldDeviceTransferPage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **OldDeviceTransferSetupPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MemberLabelPage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MemberSearchPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **HelpPage**：Category picker is a simplified cycling row, not the Android dropdown with error border and shake animation.
- **HelpPage**：Next/submit does not open email or attach debug logs; minimum character validation only checks length >= 10 without plural string resource for error text.
- **HelpPage**：FAQ/debug links and footer license text are omitted; no visual evidence was captured for this unit.
- **AddLinkDevicePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditDeviceNamePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **LinkDevicePage**：Linked device list is empty mock; loading spinner path is not exercised by default.
- **LinkDevicePage**：Biometric gate, wake lock, toast/snackbar one-time events and sync-failure dialogs are unwired.
- **LinkDevicePage**：Device row uses a placeholder menu glyph instead of the Android overflow menu; internal-user device id line is omitted.
- **LinkDevicePage**：Edit device passes navigation without device payload; EditDeviceNamePage param contract pending data layer.
- **LinkDevicePage**：No screenshot evidence was available for visual verification.
- **MediaGalleryPage**：Unit .ets exists from in-flight worker; result file auto-finalized by executor pending worker DONE.
- **PaymentsRecoveryPhraseConfirmPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsRecoveryEntryPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsRecoveryPastePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsRecoveryStartPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsRecoveryPhrasePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CreatePaymentPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditNotePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeactivateWalletPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsAddMoneyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentRecipientSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsAllActivityPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SetCurrencyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsTransferPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsTransferQrScanPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PaymentsSecuritySetupPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PinRestoreLockedPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AdvancedPinSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BackupsPreferencePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditAboutPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditProfileNamePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **UsernameEditPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditReactionsPage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ShareableGroupLinkPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ImageEditorPage**：Unit .ets exists from in-flight worker; result file auto-finalized by executor pending worker DONE.
- **ViewAllSignalConnectionsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CreateStoryViewerSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditStoryNamePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PrivateStorySettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AddViewersPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MyStorySettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AllExceptPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **OnlyShareWithPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **VerifyDisplayPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **VerifyIdentityPage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **VerifyScanPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChatWallpaperPage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChatWallpaperSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CameraXPage**：Unit .ets exists from in-flight worker; result file auto-finalized by executor pending worker DONE.
- **VideoEditorPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ManagePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SetKeepMessagesPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SetChatLengthLimitPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **FindByContentPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SelectCountryPrefixPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SelectContactPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SharePage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditNamePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TransferPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PrepareDevicePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DonePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **WelcomePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PermissionsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AllowNotificationsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **LinkAccountPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MessageSyncPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PhoneNumberEntryPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CountryCodePickerPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CaptchaPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **VerificationCodeEntryPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalLoginPaymentPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalLoginInfoPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalLoginViewDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalLoginViewDetailsForManualSavePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalLoginManualSaveConfirmationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalLoginCredentialEntryPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TwoFactorSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PasskeyVerificationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TotpEntryPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AddUsernamePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PinEntryForSvrRestorePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PinCreatePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PinEntryForRegistrationLockPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PinEntryForSmsBypassPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AccountLockedPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ArchiveRestoreSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RemoteRestorePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **LocalBackupRestorePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EnterLocalBackupV1PassphrasePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EnterAepForLocalBackupPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EnterAepForRemoteBackupPreRegistrationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EnterAepForRemoteBackupPostRegistrationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **QuickRestoreQrScanPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeviceTransferInstructionsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeviceTransferSetupPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeviceTransferProgressPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeviceTransferCompletePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **FullyCompletePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **InternalSettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EducationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BackupKeyEducationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BackupKeyRecordPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BackupKeyRecordManuallyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BackupKeyVerifyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ConfirmRecoveryKeyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalLoginViewDetailsPage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TypeSelectionPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ConfirmSvrPinPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MediaPreviewInvalidMacNotificationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GiftFlowConfirmationPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ManageDonationsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **WhoCanFindMeByPhoneNumberPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CallLinkDetailsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditCallLinkNamePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GroupStorySettingsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **StoryViewsPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MyStoriesPage2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CreateStoryWithViewersPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ArchivePage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **VerifyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **YourRecoveryKeyPage**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **AppSettingsPage**：Profile row is hidden until profile mock/data loads; default Android observeSelf empty state matches but is not visually populated.
- **AppSettingsPage**：Donate row opens ManageDonationsPage only when allowManageDonations; browser donate URL action is unwired.
- **AppSettingsPage**：Backup warning row uses a simplified predicate; BackupFailureState variants from AppSettingsScreen.kt are not distinguished.
- **AppSettingsPage**：Stories navigation targets StorySettingsPage instead of story-privacy destination with title extra from AppSettingsFragment.kt:55.
- **AppSettingsPage**：Payments, Labs, internal preferences and app-updates rows are hidden until repository flags are mocked true.
- **AppSettingsPage**：Row icons use static SVG fills; shared Rows.TextRow typography and long-press copy actions are not implemented.
- **AppSettingsPage**：No screenshot evidence was available for visual verification.
- **MediaBackupsAreOffBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MonthlyDonationCanceledBottomSheetDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **UpgradeToEnableOptimizedStorageSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EditCallLinkNameDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PromptBatterySaverDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TerminalDonationBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **Dialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DonationPendingBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ThanksForYourSupportBottomSheetDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ReenableScheduledMessagesDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ScheduleMessageFtuxBottomSheetDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ScheduleMessageTimePickerBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SafetyNumberChangeDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GroupInviteSentDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ChooseGroupStoryBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **TurnOnNotificationsBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RecaptchaProofBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GroupLinkBottomSheetDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GroupStoryEducationSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CreateStoryFlowDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalConnectionsBottomSheetDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PermissionDeniedBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **KtDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DonationErrorDialogsDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DonationErrorDialogsDialog2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MultiselectForwardDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **GroupLimitDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MuteDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CanNotSendPaymentDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RecipientHasNotEnabledPaymentsDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PinOptOutDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **StoryDialogsDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **OffloadedMediaDialogUtilDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RestoreProgressDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **PermissionDeniedSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **QrScanProblemDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **EmojiPickerSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DoNotShareLoginBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **KeyLimitExceededDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MaxTwoFactorMethodsReachedDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ConfirmRemovePackDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RegistrationErrorDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **ScreenDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **Dialog2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **StickerConfirmRemoveFavoriteDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CreateBackupBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RecoveryKeyPasteWarningDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MultiselectForwardBottomSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MultiShareDialogsDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DownloadMediaDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SaveToPasswordManagerDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **MemberLabelEducationSheet**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **RecipientBottomSheetDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BlockUnblockDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **BlockUnblockDialog2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **SignalProgressDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **StoryGroupReplyDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CommunicationActionsDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **CommunicationActionsDialog2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeleteDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeleteDialog2**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DeleteDialog3**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **DialogsDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.
- **VerifyIdentityActivityDialog**：Executor bulk scaffold only: toolbar/placeholder content, no evidence read, Android branches and styling not implemented.

## 请求（交给 Infrastructure 或集成处理的事）

- **WebRtcCallPage**：Wire WebRtcCallViewModel to call service and pass recipient/call state into route parameters, following ComposeCallScreenMediator.kt:108-131 and WebRtcCallActivity.kt:131-149.
- **WebRtcCallPage**：Mount RecaptchaProofBottomSheet on the authentication challenge path in WebRtcCallActivity.kt:316 and SafetyNumberChangeDialog on identity changes in WebRtcCallActivity.kt:1076,1084,1168.
- **WebRtcCallPage**：Mount EditCallLinkNameDialog from CallInfoView.kt:334 and VerifyIdentityActivityDialog from CallScreen.kt:685. The current page has direct routes to ConversationSettingsPage and VerifyIdentityPage for the corresponding menu actions.
- **WebRtcCallPage**：Wire the call service's automatic CalleeMustAcceptMessageRequestPage transition from WebRtcCallActivity.kt:496,1001 and call-specific disconnect/error dialogs from WebRtcCallActivity.kt:525,846,859,988,1058,1308,1316.
- **WebRtcCallPage**：Render participant video textures, PiP, and audio devices through platform call services. Android ComposeCallScreenMediator.kt:108-131 and CallScreen.kt:322-557 own those runtime bindings.
- **CalleeMustAcceptMessageRequestPage**：Integrate the shared AvatarImageView component owned by WebRtcCallPage for this page. Android CalleeMustAcceptMessageRequestActivity.java:73-75 binds a recipient image through Glide and AvatarImageView. The current page uses the converted person icon as a fallback.
- **CalleeMustAcceptMessageRequestPage**：Route callers should pass recipientId and recipientName. Android CalleeMustAcceptMessageRequestActivity.java:42-46 passes extra.recipient.id and lines 68-75 resolve its display name through the recipient repository.
- **CalleeMustAcceptMessageRequestPage**：Use a no-animation transition for the incoming WebRtcCallPage route. Android CalleeMustAcceptMessageRequestActivity.java:42-45 sets FLAG_ACTIVITY_NO_ANIMATION.
- **DeviceProvisioningPage**：Connect DeviceProvisioningPageViewModel.isLinkedDevice to SignalStore.account().isLinkedDevice() after account state migration. Android DeviceProvisioningActivity.java:25-29 rejects this deep link on an already linked device.
- **DeviceProvisioningPage**：Pass the linked-device state into DeviceProvisioningPage route parameters when handling the provisioning deep link. DeviceProvisioningActivity.java:24-30.
- **ShareInterstitialPage**：SharePage must push ShareInterstitialPage with draftText and recipient search keys, and close when this page returns RESULT_OK. Android ShareActivity.kt:102-105,335-338.
- **ShareInterstitialPage**：Connect MultiShareSender.send to this page and show MultiShareDialogsDialog for send results. After user acknowledges success, pop with RESULT_OK. Android ShareInterstitialActivity.java:174-184.
- **ShareInterstitialPage**：Implement the shared LinkPreviewView and recipient photo components using source-matched signatures, then replace the local preview fallback and recipient labels. Android LinkPreviewView.java:75-109,122-217 and ShareInterstitialSelectionAdapter.java:7-10.
- **SharePage**：Connect share intent parsing, recipient data, payload forwarding and progress/result dialogs, ShareActivity.kt:119-149,186-329.
- **SharePage**：Implement shared multiselect_forward_activity for other consumers.
- **StickerPackPreviewActivityV2Page**：Register route and mount MultiselectForwardBottomSheet for send pack and send sticker actions (StickerPackPreviewActivityV2.kt:178-208).
- **DeepLinkEntryPage**：Provide a root MainPage deep-link delivery interface and forward the incoming URI before clearing the stack, preserving existing root navigation state. Android DeepLinkEntryActivity.java:13-16 and MainActivity.kt:208-210.
- **DeepLinkEntryPage**：Apply the shared application-state and lock guard before handling the deep link, retaining the original intent through any guard route. Android PassphraseRequiredActivity.java:69-82,137-159,313-320.
- **BubbleConversationPage**：Integrate shared ConversationFragment UI and Dialog2 with bubble host (ConversationActivity.kt:126-141; ConversationFragment.kt:3217).
- **BubbleConversationPage**：Connect bubble URI forwarding, non-bubble clear-top to MainActivity, and keyboard dismissal (ConversationActivity.kt:61-75; BubbleConversationActivity.kt:16-19).
- **ConversationPopupPage**：Forward original conversation intent extras to the root conversation host before clearing the stack, matching ConversationActivity.kt:61-68.
- **ConversationPopupPage**：Integrate MessageDetailsFragment.Dialog overlay for conversation message info (ConversationFragment.kt:3217).
- **ConversationPopupPage**：Implement popup window sizing, top gravity, dimming and slide transitions from ConversationPopupActivity.kt:18-50 if this entry can be shown independently.
- **ManagePendingAndRequestingMembersPage**：Register route and pass GROUP_ID from Android ManagePendingAndRequestingMembersActivity.java:34-37
- **ManagePendingAndRequestingMembersPage**：Attach RecipientBottomSheetDialog for row taps from PendingMemberInvitesFragment.java:60 and RequestingMembersFragment.java:62
- **RecipientDisappearingMessagesPage**：Register route; pass recipientId, initialValue and forResultMode from callers. Return FOR_RESULT_VALUE to AddGroupDetailsPage as required by ExpireTimerSettingsFragment.kt:68.
- **RecipientDisappearingMessagesPage**：Integrate data persistence and loading from ExpireTimerSettingsViewModel.kt:20-50.
- **ApplicationMigrationPage**：Register ApplicationMigrationPageBuilder in the route map.
- **ApplicationMigrationPage**：Connect the migration status observer and the next_intent destination from ApplicationMigrationActivity.java:41-53, preserving replacement semantics for MainPage or RegistrationPage.
- **PassphraseCreatePage**：Connect secret generation, key caching, optional next_intent handling and finish behavior after the corresponding migration work is available (PassphraseCreateActivity.java:46-76; PassphraseActivity.java:41-70).
- **PassphraseCreatePage**：Apply the Android fade transition when a next intent is launched (PassphraseActivity.java:62-63).
- **PassphrasePromptPage**：Register route and connect screen-lock preference and device authentication callbacks (PassphrasePromptActivity.java:130-135, 247-261, 375-400).
- **PassphrasePromptPage**：Connect passphrase verification and clear secret on completion (PassphrasePromptActivity.java:190-210).
- **PassphrasePromptPage**：Connect contact support to email and implement the Android overflow menu (PassphrasePromptActivity.java:147-171, 282-291).
- **NewConversationPage**：Register the NewConversationPage route and reconcile FindByPage mode and returned recipient contracts with NewConversationActivity.kt:112-125.
- **NewConversationPage**：Implement and integrate the shared RecipientPicker, RecipientSearchBar and RecipientLookupFailureMessage from the shared UI registry, including their source signatures and callbacks. NewConversationActivity.kt:316-350.
- **NewConversationPage**：Attach BlockUnblockDialog, CommunicationActionsDialog and DialogsDialog for the recipient actions in NewConversationActivity.kt:138-147 and 367-435.
- **NewConversationPage**：Integrate the AppSettingsShell InvitePage selection and group-result handling from NewConversationActivity.kt:102-110 and 151.
- **FindByPage**：Register FindByPage and connect FindByActivity.kt:144-161 recipient lookup and scanner result to the caller's recipientId result.
- **FindByPage**：Connect SelectCountryPrefixPage selection back to this page, including the initial country derived from the user's number or locale (FindByActivity.kt:165-181).
- **FindByPage**：Apply the source's page-specific navigation transitions (FindByActivity.kt:125-128).
- **NewCallPage**：Integrate shared RecipientPicker and RecipientLookupFailureMessage from NewConversationPage with PUSH, ACTIVE_GROUPS and GROUP_MEMBERS modes and connect callbacks, NewCallActivity.kt:145-169.
- **NewCallPage**：Register NewCallPage route and connect registration guard in PassphraseRequiredActivity.java:76.
- **NewCallPage**：Connect video/voice call and communication overlays at NewCallActivity.kt:95-103.
- **SingleContactSelectionPage**：Integrate the route and determine the caller receiving selected_recipient from SingleContactSelectionActivity.kt:26-33.
- **GiphyPage**：Register GiphyPage and integrate media sender result forwarding as in GiphyActivity.java:89-95 and 130-145.
- **GiphyPage**：Connect search and paging to GiphyPageViewModel and preserve recipient, transport, text, and MMS extras from GiphyActivity.java:41-44,69-76.
- **MediaSendV3Page**：Register route and connect the camera, media permissions, gallery, editors, sending, and navigation targets from MediaSendV3Activity.kt and MediaSendNavigation.kt.
- **MediaSendV3Page**：Wire the attached dialogs, sheets, and menus listed in the manifest.
- **StoriesMultiselectForwardPage**：Expose StoryMediaPreviews component (StoryMediaPreviews.kt:42).
- **StoriesMultiselectForwardPage**：Wire stories ContactSearch config and result contract (StoriesMultiselectForwardActivity.kt:31-47).
- **PassphraseChangePage**：Connect passphrase setting, asynchronous change, key cache and next_intent behavior from PassphraseChangeActivity.java:84-168 and PassphraseActivity.java:43-72.
- **PassphraseChangePage**：Register PassphraseChangePage route and connect PrivacySettingsEntry.kt launch.
- **VerifyIdentityPage**：Register VerifyIdentityPage2 and preserve recipient_id, recipient_identity and verified_state when integrating the destination (VerifyIdentityActivity.java:31-34, 86-103).
- **AppSettingsNavigationPage**：Register AppSettingsNavigationPage in the route table and map Android START_ROUTE values to Harmony route names (AppSettingsNavigationActivity.kt:47-69).
- **AppSettingsNavigationPage**：Connect the legacy settings fallback, dialog and unauthorized banner registration action (AppSettingsNavigationActivity.kt:83-105, AppSettingsEntry.kt:50-56).
- **EditProxyPage**：Integrate the route and reconcile return to AppSettingsShell or AppSettingsNavigationPage for registration-dependent entry flows, EditProxyFragment.java:90-93.
- **EditProxyPage**：Provide LearnMoreTextView and CircularProgressMaterialButton shared components and wire the support URL, EditProxyFragment.java:95-101.
- **MyStoriesPage**：Register MyStoriesPage and MyStoriesPage2 routes. MyStoriesActivity.kt:6-9 hosts MyStoriesFragment immediately. Verify replacement navigation preserves notification-entry and back behavior after integration.
- **StorySettingsPage**：Connect the story-type chooser, group education and creation sheets from StoriesPrivacySettingsFragment.kt:118-129,212-228.
- **StorySettingsPage**：Connect story list paging and the my-story, group-story and private-story destinations with their IDs from StoriesPrivacySettingsFragment.kt:64-74.
- **StorySettingsPage**：Integrate disable confirmation and archive-duration selection from StoriesPrivacySettingsFragment.kt:177-205.
- **StoryViewerPage**：Connect StoryViewerArgs from StoryViewerActivity.kt / StoryViewerFragment.kt:65-79.
- **StoryViewerPage**：Mount story overlays at Android call sites in StoryViewerPageFragment.kt.
- **ChangeNumberLockPage**：Connect pending number metadata, reattempt status, clearing metadata and unlocking plus PreKeysSyncJob and AccountConsistencyWorkerJob, per ChangeNumberLockActivity.kt:68-74,82-84,115-125.
- **ChangeNumberLockPage**：Confirm MainPage clear-top and debug-log routing integration per ChangeNumberLockActivity.kt:88-90,105-108,118-128.
- **ConversationSettingsPage**：Register route and wire recipient_id, group_id, call_message_ids and kind (conversation_settings.xml).
- **ConversationSettingsPage**：Reproduce shared element transitions (ConversationSettingsActivity.kt:19-31).
- **CallInfoPage**：Register CallInfoPage and pass call peer, kind and call_message_ids (ConversationSettingsActivity.kt:55-70).
- **CallInfoPage**：Implement shared-element transitions (ConversationSettingsActivity.kt:19-31).
- **ChatWallpaperPage**：Register ChatWallpaperPage and ChatWallpaperPage2 routes and pass the incoming extra.recipient.id through to the wallpaper state model, matching ChatWallpaperActivity.java:21-47.
- **ChatWallpaperPage**：Preserve the wallpaper navigation graph state on process recreation, matching ChatWallpaperActivity.java:43-47.
- **ChatWallpaperPreviewPage**：Map result extra.chat.wallpaper to integration contract (ChatWallpaperPreviewActivity.java:48-55, 86-90).
- **OldDeviceTransferPage**：Register OldDeviceTransferSetupPage for the instructions continue action (OldDeviceTransferInstructionsFragment.java:39-40).
- **OldDeviceTransferPage**：Wire the transfer status and service lifecycle when the transfer service is available (OldDeviceTransferInstructionsFragment.java:52-59).
- **QuickTransferOldDevicePage**：Wire authentication and backup preparation at QuickTransferOldDeviceActivity.kt:150 and QuickTransferOldDeviceViewModel.kt:87, including PrepareDevicePage, AppSettingsShell, MainPage and OldDeviceTransferPage navigation.
- **ViewOnceMessagePage**：Integrate shared VideoPlayer with loop and hidden controls (ViewOnceMessageActivity.java:124-137).
- **ViewOnceMessagePage**：Observe message availability and delete blob on stop (ViewOnceMessageActivity.java:94-100).
- **StickerManagementPage**：Integrate shared StickerManagementScreen (StickerManagementActivity.kt:52-85; StickerManagementScreen.kt:184-310).
- **StickerSearchPage**：Integrate shared ImageEditorStickerSearch / StickerSearch components (StickerSearchScreen.kt:73-80).
- **SubmitDebugLogPage**：Register route and ensure args.view_only maps to viewOnly (integration).
- **MediaPreviewPage**：Implement Android shared-element media transitions (MediaPreviewActivity.kt:49-87).
- **MediaViewerPage**：Register route and connect MultiselectForwardBottomSheet (MediaViewerTopBar.kt:89).
- **MediaViewerPage**：Wire share, save, delete and edit to selected media (MediaViewerTopBar.kt:103, 218-241).
- **MediaViewerPage**：Preserve shared-element and drag-to-dismiss (MediaViewerActivity.kt:93-115).
- **AvatarPreviewPage**：Integrate shared PhotoView and EmojiTextView; bind recipient_id to avatar load and display name (AvatarPreviewActivity.java:89-145).
- **AvatarPreviewPage**：Support forced dark system bars and shared-element transitions (AvatarPreviewActivity.java:64-86).
- **PhotoEditorPage**：Wire ImageEditorFragment avatar-edit mode when ImageEditorPage is implemented (PhotoEditorFragment.kt:17-59).
- **StarredMessagesPage**：Register StarredMessagesPage route in router map.
- **StarredMessagesPage**：Provide a conversation host interface accepting thread recipient and starting position for navigation, as in StarredMessagesActivity.kt:126-139.
- **StarredMessagesPage**：Integrate shared conversation item presentation and sticky date headers, inline video, and quote interactions from StarredMessagesActivity.kt:214-283.
- **MediaOverviewPage**：Register the route and connect thread_id and recipient title from MediaOverviewActivity.java:81-84, 201-228.
- **MediaOverviewPage**：Supply shared tab, toggle, scrolling and bottom action bar behavior from MediaOverviewActivity.java:104-125 and MediaOverviewPageFragment.java.
- **BlockedUsersPage**：Integrate the BlockedUsersPage2 fragment as the initial content while retaining activity-level selection and back handling, as in BlockedUsersActivity.java:93-95.
- **BlockedUsersPage**：Provide the shared ContactFilterView and contact selection UI from BlockedUsersActivity.java:64-80, 178-196.
- **CreateProfilePage**：Register CreateProfilePage and connect AvatarPickerPage result, WhoCanFindMeByPhoneNumberPage result, profile service and successful upload navigation (CreateProfileFragment.java:105-114, 233-238, 321-343).
- **EditProfilePage**：Register the page route and wire profile and avatar results; EditProfileFragment.kt:43-66.
- **EditProfilePage**：Connect profile state, username options, and settings shell navigation; EditProfileScreen.kt:88-220.
- **NicknamePage**：Register NicknamePage route and provide recipient_id and focus_note_first from NicknameActivity.Args (NicknameActivity.kt:129-153).
- **NicknamePage**：Implement shared ClearableTextField and avatar display with the source signatures.
- **PaymentsPage**：Integrate MoneyView and conversation_list_banner_view shared components; registry has no implementations or signatures.
- **PaymentsPage**：Register PaymentsPage and wire data and navigation arguments, including payments_starting_action and payments_starting_arguments.
- **CreateSvrPinPage**：Register CreateSvrPinPage and connect PinOptOutDialog to showDisable, including its opt-out callback and navigation. BaseSvrPinFragment.java:117, 166
- **CreateSvrPinPage**：Connect the learn-more URL to the system browser. BaseSvrPinFragment.java:81
- **CreateSvrPinPage**：Connect SignalStore state to menu availability and locked key-cache redirect to PassphrasePromptPage. BaseSvrPinFragment.java:101-110, CreateSvrPinActivity.java:61-64
- **CreateSvrPinPage**：ConfirmSvrPinPage must receive userEntry, keyboard, and isPinChange. CreateSvrPinFragment.kt:71-76
- **SvrMigrationPage**：Attach the shared PinOptOutDialog to the overflow disable action and finish the activity after opt-out, per SvrSplashFragment.java:96,132-134.
- **SvrMigrationPage**：Connect the browser action to the KbsSplashFragment__learn_more_link resource per SvrSplashFragment.java:128-130.
- **SvrMigrationPage**：Supply real registrationLockEnabled, hasPin and isLocked state, and preserve the routed next intent, per SvrSplashFragment.java:61-65,121-125 and SvrMigrationActivity.java:30-33,47-54.
- **TurnOffContactJoinedNotificationsPage**：Register the route and pass thread_id from the notification action, as in TurnOffContactJoinedNotificationsActivity.java:31-35.
- **TurnOffContactJoinedNotificationsPage**：Connect the positive action to mark the thread read, process receipts, disable contact-joined notifications and refresh notifications before dismissing (TurnOffContactJoinedNotificationsActivity.java:55-68).
- **ContactSharePage**：Register the ContactSharePage route and connect callers passing recipient_id and source, and pass the contacts result to the conversation caller (ContactShareActivity.kt:27-40, 63-65).
- **ContactSharePage**：Connect SharePage2 and SelectContactPage result and navigation contracts, including contact selection and EditName result propagation (ContactShareNavigation.kt:113-180).
- **ContactSharePage**：Apply the source horizontal slide transitions to this nested flow if supported (ContactShareNavigation.kt:91-93).
- **SharedContactDetailsActivityV2Page**：Register the builder route and preserve the contact parameter through SharedContactDetailsPage (SharedContactDetailsActivityV2.kt:23-29,36,44-47).
- **SharedContactDetailsActivityV2Page**：Apply the application authentication guard before this route (PassphraseRequiredActivity base class).
- **PlacePickerPage**：Register the PlacePickerPage route and connect the map provider, location permission, camera events, geocoding, snapshot creation and ADDRESS plus image URI return contract. Android PlacePickerActivity.java:109-168, 212-246 and ConversationActivityResultContracts.kt:231-245.
- **MainPage**：Integrate embedded MainPage with root Navigation and route camera action to the correct camera entry for the current tab (MainFloatingActionButtons.kt).
- **MainPage**：Connect the shell to registration gating and MainActivity deep links, list/detail navigation, saved state and tab state (MainActivity.kt:200-245, 675).
- **PinRestorePage**：Register PinRestorePage in the route table.
- **PinRestorePage**：Connect CircularProgressMaterialButton shared implementation from ShareInterstitialPage when its signature is available.
- **PinRestorePage**：Wire support email and multi-tap debug log from PinRestoreEntryFragment.java:68,186.
- **PinRestorePage**：Preserve MainActivity chained return after PIN creation and SVR forgotten decision from PinRestoreActivity.java:45-51.
- **CreateGroupPage**：Register CreateGroupPage route. Integrate shared RecipientPicker and its contact, selection and lookup APIs as specified by CreateGroupActivity.kt:215-240. AddGroupDetailsPage must return its success result to close this page as in CreateGroupActivity.kt:100-109.
- **AddToGroupsPage**：Register the route and integrate RecipientPicker for active groups, existing memberships, search and selections as required by AddToGroupsActivity.kt:165-185.
- **AddToGroupsPage**：Wire recipient_id, selection_limits and preselected_groups to the real group management model and handle result messages from AddToGroupsActivity.kt:216-263.
- **AddMembersPage**：Register AddMembersPage route. Integrate RecipientPicker with group_id, selection_limits and preselected_recipients as in AddMembersActivity.kt:64-97, 225-244. Resolve FindBy result callbacks and return KEY_SELECTED_RECIPIENTS to ConversationSettingsFragment as in AddMembersActivity.kt:110-135. Mirror BaseActivity.java:38 edge-to-edge background while retaining safe-area content.
- **AddGroupDetailsPage**：Register the route during integration and connect avatar and disappearing-message picker results.
- **AddGroupDetailsPage**：Connect group creation success to the conversation and show GroupInviteSentDialog for invited members, as in AddGroupDetailsActivity.kt:50-73.
- **ChooseNewAdminPage**：Register ChooseNewAdminPage in the route map and pass Android group_id from the leaving-group flow (ChooseNewAdminActivity.java:37-49).
- **ChooseNewAdminPage**：Connect the shared GroupMemberListView and CircularProgressMaterialButton when their implementations are available (choose_new_admin_activity.xml).
- **ChooseNewAdminPage**：On successful update and leave, restore the root MainPage with MainActivity.clearTop semantics and show the group-name success message (ChooseNewAdminActivity.java:124-130).
- **ClientDeprecatedPage**：Register ClientDeprecatedPageBuilder in the route table during integration.
- **ClientDeprecatedPage**：Connect update to the appropriate platform store or Signal APK download destination, corresponding to ClientDeprecatedActivity.java:54-55.
- **ClientDeprecatedPage**：Connect CLIENT_DEPRECATED completion to the megaphone repository and pop the page only after the completion callback, corresponding to ClientDeprecatedActivity.java:62-65.
- **ClockSkewPage**：Wire Adjust date to system date settings, matching ClockSkewActivity.kt:45, and register ClockSkewPage in the route table.
- **ClockSkewPage**：Connect resumed lifecycle and ClockSkewDetector state to refresh the displayed time and close this page once skew is resolved, matching ClockSkewActivity.kt:63-66 and ClockSkewViewModel.kt:39-59.
- **ClockSkewPage**：Implement the shared Buttons.LargePrimary theme component and use it here, matching ClockSkewScreen.kt:117-121.
- **RecaptchaProofPage**：Register the route and ensure the application has network permission for the challenge WebView (RecaptchaProofActivity.java:67-83).
- **RecaptchaProofPage**：Connect the challenge submission service and result contract, including retrying rate-limited messages and reporting RESULT_OK only when clearState is true (RecaptchaProofActivity.java:101-166).
- **WallpaperImageSelectionPage**：Extend MediaGalleryPage with single-selection, camera-disabled mode, explicit back callback and a selected-media URI callback, then connect the host. WallpaperImageSelectionActivity.java:45-52,68-105.
- **WallpaperImageSelectionPage**：On selection push WallpaperCropPage with RECIPIENT_ID and IMAGE_URI and propagate RESULT_OK and data to the caller; cancellation leaves gallery open. WallpaperImageSelectionActivity.java:50-65.
- **WallpaperImageSelectionPage**：Force dark appearance for the gallery including system bars. WallpaperImageSelectionActivity.java:32-35.
- **WallpaperCropPage**：Register the route and connect WallpaperImageSelectionPage with imageUri and recipientId, as in WallpaperImageSelectionActivity.java:50 and WallpaperCropActivity.java:64-71.
- **WallpaperCropPage**：Provide a shared ImageEditorView and wallpaper renderer with crop gestures, resizing, blur and output result, matching WallpaperCropActivity.java:154-227.
- **QrImageSelectionPage**：Register the route and implement MediaGalleryPage callbacks for single media selection, gallery folder back navigation, disabled camera, and disabled multiple selection. QrImageSelectionActivity.kt:36-47.
- **QrImageSelectionPage**：Connect selected media URI and cancellation results to UsernameQrScannerPage and UsernameLinkSettingsPage. QrImageSelectionActivity.kt:36-43, UsernameQrScannerActivity.kt:76, UsernameLinkSettingsEntry.kt:50.
- **QrImageSelectionPage**：Apply the forced dark theme and edge-to-edge insets to the entire embedded gallery. QrImageSelectionActivity.kt:25-33.
- **UsernameQrScannerPage**：Register the route and attach QrScanProblemDialog for error states from UsernameQrScannerActivity.kt:197.
- **UsernameQrScannerPage**：Provide CameraScreen, QrCrosshair and UsernameQrCameraPreview shared components and connect permission, scanning and gallery result handling.
- **EditReactionsPage**：Register EditReactionsPage and EditReactionsPage2 routes and honor arg_dark in EditReactionsPage2. Android EditReactionsActivity.kt:15-22 forces dark mode before attaching the fragment.
- **CheckoutFlowPage**：Register CheckoutFlowPage route during integration.
- **CheckoutFlowPage**：Wire result_data to callers and preserve in_app_payment_type from CheckoutFlowActivity.kt:31-63.
- **MessageBackupsCheckoutPage**：Register this route and integrate the child screens and their shared stage controller. Android MessageBackupsFlowFragment.kt:159-325 chooses the screen from the live flow stage.
- **MessageBackupsCheckoutPage**：Provide current persisted backup tier separately from the requested tier. The initial stage depends on existing backup state, not solely on the requested tier (MessageBackupsFlowViewModel.kt:55-73).
- **MessageBackupsCheckoutPage**：Connect the successful result_data checkout result and cancellation behavior to the initiating page (MessageBackupsCheckoutActivity.kt:27-56, MessageBackupsFlowFragment.kt:329-335).
- **VerifyBackupKeyPage**：Mount the shared EnterKeyScreen owned by MessageBackupsCheckoutPage using backupKey, captionContent, seeKeyButton and onNextClick, per EnterKeyScreen.kt:55-62.
- **VerifyBackupKeyPage**：Wire biometric authentication before opening ForgotBackupKeyPage and preserve failed authentication toast, VerifyBackupKeyActivity.kt:55-71.
- **VerifyBackupKeyPage**：Integrate successful result, verification timestamps and flags from VerifyBackupKeyActivity.kt:75-80.
- **TwoFactorVerifyPage**：Register route TwoFactorVerifyPage.
- **TwoFactorVerifyPage**：Connect shared CodeEntryField from MainPage to this page, using CodeEntryFieldState and CodeEntryFieldEvents (TwoFactorVerifyScreen.kt:278-283).
- **TwoFactorVerifyPage**：Wire verified_method result to caller and distinguish cancel from success (TwoFactorVerifyActivity.kt:40-55, 84-91).
- **SignalLoginVerifyPage**：Register the route and connect browser help as in SignalLoginVerifyActivity.kt:85-86.
- **SignalLoginVerifyPage**：Connect account-store presence checks, password-manager autofill, verified action, reminder update and successful activity result as in SignalLoginVerifyActivity.kt:48-79.
- **GroupsInCommonPage**：Register GroupsInCommonPage in the route map.
- **GroupsInCommonPage**：Provide the shared AvatarImage component with recipientId support, as used in GroupsInCommonScreen.kt:108.
- **GroupsInCommonPage**：Connect a group row click to CommunicationActions.startConversation and finish this page as in GroupsInCommonActivity.kt:74-78.
- **GroupsInCommonPage**：Apply the Activity exit transition from GroupsInCommonActivity.kt:69-72.
- **MemberLabelPage**：Register MemberLabelPage and MemberLabelPage2 routes, and agree on the group_id parameter type between caller and member label editor (MemberLabelActivity.kt:20-35).
- **QuickstartRestorePage**：Register the route and connect QuickstartRestoreActivity.kt:120-127 storage authorization and restore lifecycle to the ViewModel.
- **QuickstartRestorePage**：On restore success or failure, restore root MainPage state and display the corresponding toast as QuickstartRestoreActivity.kt:183-197 does. Preserve finishAffinity semantics.
- **RegistrationPage**：Register RegistrationPage and WelcomePage with the shared navigation integration.
- **RegistrationPage**：Integrate a typed registration-flow host and completion callback, including RESULT_OK and optional next intent (feature/registration/src/main/java/org/signal/registration/RegistrationActivity.kt:61-76).
- **InternalConversationSpringboardPage**：Connect hasWallpaper with the app-settings scoped view model used by InternalConversationTestFragment, and preserve changes when returning. Android InternalConversationSpringboardFragment.kt:30 and InternalConversationTestFragment.kt.
- **InternalConversationTestPage**：Register the route and merge the requested wallpaper color. The springboard passes hasWallpaper; integrate a shared state if it changes while this page is active (InternalConversationTestFragment.kt:69-83).
- **InvitePage**：Connect InvitePageViewModel.share to a platform text share chooser using the edited invite text, including no-handler feedback. Android InviteActions.kt:22-40 and InviteFragment.kt:34-37.
- **InvitePage**：Use the shared settings scaffold and Signal arrow/share icons when their implementations become available. InviteScreen.kt:60-65, 101-109.
- **InvitePage**：Make shell back navigation restore the actual prior settings destination rather than always selecting AppSettingsPage. InviteFragment.kt:37.
- **AvatarPickerPage**：Wire consumeAvatarPickerResult on CreateProfilePage, EditProfilePage, and AddGroupDetailsPage for pops.selectAvatarMedia / selectAvatarClear (CreateProfileFragment.java:105-114, EditProfileFragment.kt:50-53, AddGroupDetailsFragment.kt:60-63).
- **AvatarPickerPage**：Return EXTRA_MEDIA from AvatarSelectionShell / CameraXPage / MediaGalleryPage pop payload for avatar camera and gallery (AvatarPickerFragment.kt:121-124, AvatarSelectionActivity).
- **AvatarPickerPage**：Implement shared compose AvatarImage (Glide/decryptable photos, text/vector rendering) and replace AvatarPickerAvatarImage placeholders (AvatarPickerScreen.kt:239-245, compose/AvatarImage.kt).
- **AvatarPickerPage**：Register AvatarPickerPage route via manifest merge (router_map.json).
- **AvatarPickerPage**：Large-window grid horizontal inset 112vp when not WindowBreakpoint.Small (AvatarPickerScreen.kt:113-116).
- **TextAvatarCreationPage**：AvatarPickerPage: push TextAvatarCreationPage with optional textAvatar param and handle pop payload { requestKey: org.thoughtcrime.securesms.avatar.text.TEXT, text, color, databaseId? } like setFragmentResult(REQUEST_KEY_TEXT) (AvatarPickerFragment.kt:86-88,148-151).
- **TextAvatarCreationPage**：Register TextAvatarCreationPage route via manifest merge (router_map.json).
- **TextAvatarCreationPage**：KeyboardAwareLinearLayout inset safe-area padding not wired to window insets (text_avatar_creation_fragment.xml:6-8).
- **VectorAvatarCreationPage**：Register VectorAvatarCreationPage in router_map.json (manifest.mjs merge).
- **VectorAvatarCreationPage**：AvatarPickerPage: pushPathByName('VectorAvatarCreationPage', { vectorAvatar: … }) per AvatarPickerFragment.kt:145 and handle pop result field `vector` (REQUEST_KEY_VECTOR / AvatarPickerFragment.kt:91-94).
- **VectorAvatarCreationPage**：Pass navigation argument `vectorAvatar` with { key, color, databaseId? } matching AvatarBundler.bundleVector fields.
- **ConfirmBackupKeyDisplayPage**：Register ConfirmBackupKeyDisplayPage in router_map.json (ForgotBackupKeyPage.kt:34 pushes this step after recording the key).
- **ConfirmBackupKeyDisplayPage**：On successful verification, mirror VerifyBackupKeyActivity.finish() + RESULT_OK: pop ConfirmBackupKeyDisplayPage and ForgotBackupKeyPage, then return verifyBackupKeyOk to the page that launched VerifyBackupKeyPage (Megaphones.java:507 → MainPage).
- **ConfirmBackupKeyDisplayPage**：Integrate EnterKeyScreen shared UI from MessageBackupsCheckoutPage when implemented, to avoid duplicating EnterKeyScreen.kt layout and IME behavior.
- **ConfirmBackupKeyDisplayPage**：Wire TemporaryScreenshotSecurity.bind() for the key entry surface (EnterKeyScreen.kt:63).
- **ConfirmBackupKeyDisplayPage**：Connect backup key display value and verify persistence (SignalStore.account.accountEntropyPool, SignalStore.backup flags at ConfirmBackupKeyDisplayFragment.kt:17-24).
- **ForgotBackupKeyPage**：VerifyBackupKeyPage: enable forgot-key navigation with pushPathByName('ForgotBackupKeyPage', {}) after biometric gate, VerifyBackupKeyActivity.kt / VerifyBackupKeyFragment forgot handler.
- **ForgotBackupKeyPage**：Integrate SignalCredentialManager / password-manager save on onBackupKeySaveConfirmed; map CredentialManagerResult to onBackupKeySaveSuccess / onBackupKeySaveError per ForgotBackupKeyViewModel.kt and BackupKeyCredentialManagerHandler.kt.
- **ForgotBackupKeyPage**：Wire open password manager settings from save-error dialogs, MessageBackupsKeyRecordScreen.kt:145.
- **ForgotBackupKeyPage**：Register route ForgotBackupKeyPage in router_map.json via manifest merge.
- **ForgotBackupKeyPage**：Enable TemporaryScreenshotSecurity equivalent for backup key display if platform API exists.
- **GiftFlowRecipientSelectionPage**：Register GiftFlowRecipientSelectionPage in router_map.json and wire CheckoutFlowPage next button when gift prices load (CheckoutFlowPage.ets:31-34).
- **GiftFlowRecipientSelectionPage**：Share MultiselectForwardFragment UI (ContactSearch, RecipientSearchBar, single-tap selection, error toasts) per shared_ui multiselect_forward_activity — currently approximated inline; SharePage is implementer for layout shell.
- **GiftFlowRecipientSelectionPage**：Activity-scoped GiftFlowViewModel state: setSelectedContact before GiftFlowConfirmationPage should mirror GiftFlowRecipientSelectionFragment.kt:87-88; confirmation page should read shared gift flow state rather than nav params only.
- **GiftFlowRecipientSelectionPage**：Mount embedded MultiselectForwardFragment equivalent when shared multiselect_forward_activity component exists (Fragments.kt child fragment host is a pass-through FrameLayout only).
- **SelectFeaturedBadgePage**：Register SelectFeaturedBadgePage route from units/SelectFeaturedBadgePage.json in router_map.json (manifest merge).
- **SelectFeaturedBadgePage**：BadgesOverviewPage: pushPathByName('SelectFeaturedBadgePage') per feature/app-settings/src/main/java/org/signal/appsettings/badges/BadgesOverviewScreen.kt navigation.
- **SelectFeaturedBadgePage**：BadgesOverviewPage and other callers: import BadgeGrid from pages/components/SelectFeaturedBadgePage/BadgeGrid.ets.
- **SelectFeaturedBadgePage**：Implement shared AvatarImage, BadgeImage64, BadgeImageLarge and replace placeholders in SelectFeaturedBadgePage.ets (SelectFeaturedBadgeEntry.kt:40-53).
- **SelectFeaturedBadgePage**：Wire SelectFeaturedBadgePageViewModel to Recipient.self() observation and BadgeRepository.setFeaturedBadge (SelectFeaturedBadgeViewModel.kt:40-78).
- **SelectFeaturedBadgePage**：Optional: replace local toolbar/save/snackbar with shared Scaffolds.Settings, Buttons.LargePrimary, Snackbars.Host when those shared_ui units land.
- **BadgesOverviewPage**：Register BadgesOverviewPage route in router_map.json (manifest.mjs merge).
- **BadgesOverviewPage**：Wire AppSettingsNavigationPage startRoute for boost vs subscriptions when ExpiredBadgeSheet Donate is tapped (ExpiredBadgeSheetContent.kt:108, AppSettingsActivity.boost/subscriptions).
- **BadgesOverviewPage**：Connect BadgeGrid shared component import from SelectFeaturedBadgePage — caller uses feature/app-settings BadgeGrid via pages/components/SelectFeaturedBadgePage/BadgeGrid.ets.
- **BadgesOverviewPage**：Integrate BadgeImage64 / recipient fields when subscription BadgeImage and Recipient.self() migrate (BadgesOverviewEntry.kt:32, ViewBadgeSheetEntry.kt:54-72).
- **BlockedUsersPage2**：Embed BlockedUsersPage2 in BlockedUsersPage when not in contact-selection mode, matching BlockedUsersActivity.java:93-95.
- **BlockedUsersPage2**：Mount shared BlockUnblockDialog2 overlay from integrate.md where BlockedUsersPage2 uses the inline placeholder.
- **BlockedUsersPage2**：Wire AvatarImageView on BlockedUserRow when the shared avatar component is available.
- **AccountSettingsPage**：Mount overlay MaxTwoFactorMethodsReachedDialog when AccountSettingsPageViewModel.dialogKind is maxTwoFactorMethodsReached (AccountSettingsScreen.kt:373, hosts: AccountSettingsPage).
- **AccountSettingsPage**：Wire BiometricsAuthentication for Signal Login, 2FA add/remove, and delete account flows (AccountSettingsFragment.kt:79-101, 135-223).
- **AccountSettingsPage**：Implement CommunicationActions.openBrowserLink for Learn more URLs and Play Store update (AccountSettingsFragment.kt:200-231, AccountSettingsScreen.kt:628).
- **AccountSettingsPage**：Register AccountSettingsPage in router_map.json and navigation from App Settings (action_accountSettingsFragment).
- **AccountSettingsPage**：Shared UI placeholders Scaffolds.Settings, AppSettingsLazyColumn, Rows, DropdownMenus, Dialogs, SignalLoginBetaTag, BiometricsAuthentication are not implemented; this page inlines equivalent layout pending shared_ui_registry implementations.
- **TotpCodeEntryPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/account/authenticator/TotpCodeEntryFragment.kt:26.
- **TotpSetupPage**：TotpSetupFragment.kt:64-73 — wire ACTION_VIEW for otpauth setup URI via platform ability / openLink; on failure show TotpSetupScreen__no_authenticator_app_found toast and keep user on page.
- **TotpSetupPage**：TotpSetupScreen.kt:240-250 — Learn more span is display-only on Android (no click handler); add navigation when product defines a destination.
- **ExportAccountDataPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/account/export/ExportAccountDataFragment.kt:15.
- **LinkedDeviceAccountSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/account/LinkedDeviceAccountSettingsFragment.kt:53.
- **PasskeySetupPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/account/passkey/PasskeySetupFragment.kt:38.
- **SettingsSignalLoginDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/account/signallogin/SettingsSignalLoginDetailsFragment.kt:39.
- **TwoFactorNameEntryPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/account/twofactor/TwoFactorNameEntryFragment.kt:26.
- **AppearanceSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/appearance/AppearanceSettingsFragment.kt:20.
- **AppIconSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/appearance/appicon/AppIconSelectionFragment.kt:22.
- **AppIconTutorialPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/appearance/appicon/AppIconTutorialFragment.kt:14.
- **BackupsSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/backups/BackupsSettingsFragment.kt:83.
- **LocalBackupsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/backups/local/LocalBackupsFragment.kt:53.
- **BackupKeyDisplayPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/backups/remote/BackupKeyDisplayFragment.kt:38.
- **RemoteBackupsSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/backups/remote/RemoteBackupsSettingsFragment.kt:130.
- **ChangeNumberAccountLockedPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberAccountLockedFragment.kt:25.
- **ChangeNumberCaptchaPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberCaptchaFragment.kt:14.
- **ChangeNumberConfirmPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberConfirmFragment.kt:22.
- **ChangeNumberCountryCodePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberCountryCodeFragment.kt:28.
- **ChangeNumberEnterCodePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberEnterCodeFragment.kt:45.
- **ChangeNumberEnterPhoneNumberPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberEnterPhoneNumberFragment.kt:31.
- **ChangeNumberPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberFragment.kt:43.
- **ChangeNumberPinDiffersPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberPinDiffersFragment.kt:22.
- **ChangeNumberRegistrationLockPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberRegistrationLockFragment.kt:40.
- **ChangeNumberVerifyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/changenumber/ChangeNumberVerifyFragment.kt:31.
- **ChatsSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/chats/ChatsSettingsFragment.kt:20.
- **ChatFoldersPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/chats/folders/ChatFoldersFragment.kt:69.
- **ChooseChatsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/chats/folders/ChooseChatsFragment.kt:28.
- **CreateFoldersPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/chats/folders/CreateFoldersFragment.kt:74.
- **DataAndStorageSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/data/DataAndStorageSettingsFragment.kt:19.
- **HelpSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/help/HelpSettingsFragment.kt:26.
- **LicensePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/help/LicenseFragment.kt:18.
- **InternalBackupPlaygroundPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/backup/InternalBackupPlaygroundFragment.kt:95.
- **DataSeedingPlaygroundPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/dataseeding/DataSeedingPlaygroundFragment.kt:59.
- **InternalDonorErrorConfigurationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/donor/InternalDonorErrorConfigurationFragment.kt:35.
- **InternalPendingOneTimeDonationConfigurationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/InternalPendingOneTimeDonationConfigurationFragment.kt:43.
- **InternalStoryDialogLauncherPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/InternalStoryDialogLauncherFragment.kt:24.
- **InternalTerminalDonationConfigurationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/InternalTerminalDonationConfigurationFragment.kt:35.
- **InternalIssuesPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/issues/InternalIssuesFragment.kt:16.
- **InternalRemoteConfigPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/remoteconfig/InternalRemoteConfigFragment.kt:16.
- **InternalSearchPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/search/InternalSearchFragment.kt:42.
- **InternalSqlitePlaygroundPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/sqlite/InternalSqlitePlaygroundFragment.kt:57.
- **InternalStorageServicePlaygroundPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/storage/InternalStorageServicePlaygroundFragment.kt:65.
- **InternalSvrPlaygroundPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/svr/InternalSvrPlaygroundFragment.kt:32.
- **LabsSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/labs/LabsSettingsFragment.kt:18.
- **GlobalMutedNotificationsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/GlobalMutedNotificationsFragment.kt:20.
- **NotificationsSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/NotificationsSettingsFragment.kt:66.
- **AddAllowedMembersPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/profiles/allowedmembers/AddAllowedMembersFragment.kt:15.
- **NotificationProfileCreatedPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/profiles/created/NotificationProfileCreatedFragment.kt:17.
- **NotificationProfileDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/profiles/details/NotificationProfileDetailsFragment.kt:15.
- **EditNotificationProfilePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/profiles/edit/EditNotificationProfileFragment.kt:23.
- **NotificationProfilesPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/profiles/list/NotificationProfilesFragment.kt:17.
- **EditNotificationProfileSchedulePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/profiles/schedule/EditNotificationProfileScheduleFragment.kt:15.
- **SelectRecipientsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/notifications/profiles/selectrecipients/SelectRecipientsFragment.kt:32.
- **AdvancedPrivacySettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/privacy/advanced/AdvancedPrivacySettingsFragment.kt:53.
- **ExpireTimerSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/privacy/expire/ExpireTimerSettingsFragment.kt:52.
- **PhoneNumberPrivacySettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/privacy/pnp/PhoneNumberPrivacySettingsFragment.kt:15.
- **PrivacySettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/privacy/PrivacySettingsFragment.kt:21.
- **ScreenLockSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/privacy/screenlock/ScreenLockSettingsFragment.kt:16.
- **ManageStorageSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/storage/ManageStorageSettingsFragment.kt:73.
- **CreditCardPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/donate/card/CreditCardFragment.kt:45.
- **BankTransferDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/donate/transfer/details/BankTransferDetailsFragment.kt:80.
- **IdealTransferDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/donate/transfer/ideal/IdealTransferDetailsFragment.kt:77.
- **BankTransferMandatePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/donate/transfer/mandate/BankTransferMandateFragment.kt:68.
- **DonationReceiptDetailPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/receipts/detail/DonationReceiptDetailFragment.kt:16.
- **DonationReceiptListPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/receipts/list/DonationReceiptListFragment.kt:15.
- **AppUpdatesSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/updates/AppUpdatesSettingsFragment.kt:21.
- **UsernameLinkQrColorPickerPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/usernamelinks/colorpicker/UsernameLinkQrColorPickerFragment.kt:16.
- **UsernameLinkSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/usernamelinks/main/UsernameLinkSettingsFragment.kt:26.
- **GroupPermissionsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/conversation/grouppermissions/GroupPermissionsFragment.kt:13.
- **InternalConversationSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/conversation/InternalConversationSettingsFragment.kt:55.
- **CustomNotificationsSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/conversation/sounds/custom/CustomNotificationsSettingsFragment.kt:12.
- **MutedNotificationsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/conversation/sounds/MutedNotificationsFragment.kt:22.
- **SoundsAndNotificationsSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/conversation/sounds/SoundsAndNotificationsSettingsFragment.kt:14.
- **SharedContactDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/contactshare/SharedContactDetailsFragment.kt:46.
- **ChatColorSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/colors/ui/ChatColorSelectionFragment.kt:18.
- **CustomChatColorCreatorPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/colors/ui/custom/CustomChatColorCreatorFragment.kt:17.
- **MultiselectForwardPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/mutiselect/forward/MultiselectForwardFragment.kt:101.
- **MentionsPickerFragmentV2Page**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/ui/mentions/MentionsPickerFragmentV2.kt:32.
- **DeleteAccountCountryCodePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/delete/DeleteAccountCountryCodeFragment.kt:21.
- **DeleteAccountPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/delete/DeleteAccountFragment.kt:34.
- **OldDeviceTransferCompletePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/devicetransfer/olddevice/OldDeviceTransferCompleteFragment.java:17.
- **OldDeviceTransferPage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/devicetransfer/olddevice/OldDeviceTransferFragment.java:25.
- **OldDeviceTransferSetupPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/devicetransfer/olddevice/OldDeviceTransferSetupFragment.java:31.
- **MemberLabelPage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/groups/memberlabel/MemberLabelFragment.kt:76.
- **MemberSearchPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/groups/ui/MemberSearchFragment.kt:80.
- **HelpPage**：Wire HelpPage into AppSettingsShell navigation from AppSettingsActivity help entry. HelpFragment.kt:17-63.
- **HelpPage**：Implement FAQ and debug-info link rows, email compose, debug log upload, validation shake, and snackbars per HelpScreen.kt:80-380 and HelpViewModel.
- **HelpPage**：Use shared Scaffolds.Settings, Snackbars, and Material category dropdown styling when foundation components are available.
- **AddLinkDevicePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/linkdevice/AddLinkDeviceFragment.kt:47.
- **EditDeviceNamePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/linkdevice/EditDeviceNameFragment.kt:48.
- **LinkDevicePage**：Replace inline learn-more and unlink overlays with bindSheet wiring for LinkDeviceLearnMoreBottomSheetFragment and LinkDeviceFinishedSheet per integrate.md.
- **LinkDevicePage**：Wire biometric education and device-lock flow before AddLinkDevicePage, LinkDeviceFragment.kt:241-250 and DevicePinAuthEducationSheet.
- **LinkDevicePage**：Wire syncing/linking progress and AdvancedAlertDialog / SimpleAlertDialog branches from LinkDeviceFragment.kt DeviceListScreen dialogState.
- **LinkDevicePage**：Connect device row overflow menu to edit and unlink actions with DeviceListActivity strings and DropdownMenus behavior.
- **MediaGalleryPage**：Integration and data-layer wiring pending.
- **PaymentsRecoveryPhraseConfirmPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/backup/confirm/PaymentsRecoveryPhraseConfirmFragment.java:31.
- **PaymentsRecoveryEntryPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/backup/entry/PaymentsRecoveryEntryFragment.java:28.
- **PaymentsRecoveryPastePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/backup/PaymentsRecoveryPasteFragment.java:24.
- **PaymentsRecoveryStartPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/backup/PaymentsRecoveryStartFragment.java:34.
- **PaymentsRecoveryPhrasePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/backup/phrase/PaymentsRecoveryPhraseFragment.java:35.
- **CreatePaymentPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/create/CreatePaymentFragment.java:44.
- **EditNotePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/create/EditNoteFragment.java:24.
- **DeactivateWalletPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/deactivate/DeactivateWalletFragment.java:28.
- **PaymentsAddMoneyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/addmoney/PaymentsAddMoneyFragment.java:24.
- **PaymentDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/details/PaymentDetailsFragment.java:47.
- **PaymentRecipientSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/PaymentRecipientSelectionFragment.java:38.
- **PaymentsAllActivityPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/PaymentsAllActivityFragment.java:22.
- **SetCurrencyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/SetCurrencyFragment.java:22.
- **PaymentsTransferPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/transfer/PaymentsTransferFragment.java:28.
- **PaymentsTransferQrScanPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/transfer/PaymentsTransferQrScanFragment.java:25.
- **PaymentsSecuritySetupPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/securitysetup/PaymentsSecuritySetupFragment.kt:21.
- **PinRestoreLockedPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/pin/PinRestoreLockedFragment.java:15.
- **AdvancedPinSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/preferences/AdvancedPinSettingsFragment.kt:48.
- **BackupsPreferencePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/preferences/BackupsPreferenceFragment.java:57.
- **EditAboutPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/profiles/manage/about/EditAboutFragment.kt:21.
- **EditProfileNamePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/profiles/manage/name/EditProfileNameFragment.kt:21.
- **UsernameEditPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/profiles/manage/username/UsernameEditFragment.kt:22.
- **EditReactionsPage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/reactions/edit/EditReactionsFragment.kt:31.
- **ShareableGroupLinkPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/recipients/ui/sharablegrouplink/ShareableGroupLinkFragment.kt:14.
- **ImageEditorPage**：Integration and data-layer wiring pending.
- **ViewAllSignalConnectionsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/connections/ViewAllSignalConnectionsFragment.kt:25.
- **CreateStoryViewerSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/create/CreateStoryViewerSelectionFragment.kt:13.
- **EditStoryNamePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/custom/name/EditStoryNameFragment.kt:23.
- **PrivateStorySettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/custom/PrivateStorySettingsFragment.kt:58.
- **AddViewersPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/custom/viewers/AddViewersFragment.kt:10.
- **MyStorySettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/my/MyStorySettingsFragment.kt:21.
- **AllExceptPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/privacy/ChangeMyStoryMembershipFragment.kt:23.
- **OnlyShareWithPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/privacy/ChangeMyStoryMembershipFragment.kt:43.
- **VerifyDisplayPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/verify/VerifyDisplayFragment.kt:26.
- **VerifyIdentityPage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/verify/VerifyIdentityFragment.kt:25.
- **VerifyScanPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/verify/VerifyScanFragment.kt:25.
- **ChatWallpaperPage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/wallpaper/ChatWallpaperFragment.java:42.
- **ChatWallpaperSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/wallpaper/ChatWallpaperSelectionFragment.java:23.
- **CameraXPage**：Integration and data-layer wiring pending.
- **VideoEditorPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/VideoEditorFragment.kt:37.
- **ManagePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/storage/ManageStorageSettingsFragment.kt:99.
- **SetKeepMessagesPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/storage/ManageStorageSettingsFragment.kt:122.
- **SetChatLengthLimitPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/storage/ManageStorageSettingsFragment.kt:136.
- **FindByContentPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/recipients/ui/findby/FindByActivity.kt:130.
- **SelectCountryPrefixPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/recipients/ui/findby/FindByActivity.kt:168.
- **SelectContactPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/contactshare/ContactShareNavigation.kt:114.
- **SharePage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/contactshare/ContactShareNavigation.kt:147.
- **EditNamePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/contactshare/ContactShareNavigation.kt:180.
- **TransferPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/registration/olddevice/QuickTransferOldDeviceNavigation.kt:91.
- **PrepareDevicePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/registration/olddevice/QuickTransferOldDeviceNavigation.kt:99.
- **DonePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/registration/olddevice/QuickTransferOldDeviceNavigation.kt:107.
- **WelcomePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:521.
- **PermissionsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:547.
- **AllowNotificationsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:561.
- **LinkAccountPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:575.
- **MessageSyncPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:600.
- **PhoneNumberEntryPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:624.
- **CountryCodePickerPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:663.
- **CaptchaPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:682.
- **VerificationCodeEntryPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:703.
- **SignalLoginPaymentPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:722.
- **SignalLoginInfoPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:769.
- **SignalLoginViewDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:816.
- **SignalLoginViewDetailsForManualSavePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:855.
- **SignalLoginManualSaveConfirmationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:894.
- **SignalLoginCredentialEntryPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:910.
- **TwoFactorSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:942.
- **PasskeyVerificationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:982.
- **TotpEntryPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1022.
- **AddUsernamePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1039.
- **PinEntryForSvrRestorePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1061.
- **PinCreatePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1078.
- **PinEntryForRegistrationLockPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1101.
- **PinEntryForSmsBypassPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1120.
- **AccountLockedPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1138.
- **ArchiveRestoreSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1158.
- **RemoteRestorePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1178.
- **LocalBackupRestorePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1197.
- **EnterLocalBackupV1PassphrasePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1231.
- **EnterAepForLocalBackupPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1246.
- **EnterAepForRemoteBackupPreRegistrationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1268.
- **EnterAepForRemoteBackupPostRegistrationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1293.
- **QuickRestoreQrScanPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1310.
- **DeviceTransferInstructionsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1330.
- **DeviceTransferSetupPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1342.
- **DeviceTransferProgressPage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1361.
- **DeviceTransferCompletePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1380.
- **FullyCompletePage**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/RegistrationNavigation.kt:1391.
- **InternalSettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/InternalSettingsFragment.kt:93.
- **EducationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:163.
- **BackupKeyEducationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:186.
- **BackupKeyRecordPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:198.
- **BackupKeyRecordManuallyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:226.
- **BackupKeyVerifyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:247.
- **ConfirmRecoveryKeyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:260.
- **SignalLoginViewDetailsPage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:271.
- **TypeSelectionPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/MessageBackupsFlowFragment.kt:282.
- **ConfirmSvrPinPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/lock/v2/ConfirmSvrPinFragment.kt:19.
- **MediaPreviewInvalidMacNotificationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/mediapreview/MediaPreviewViewModel.kt:196.
- **GiftFlowConfirmationPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/badges/gifts/flow/GiftFlowConfirmationFragment.kt:47.
- **ManageDonationsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/manage/ManageDonationsFragment.kt:50.
- **WhoCanFindMeByPhoneNumberPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/profiles/edit/pnp/WhoCanFindMeByPhoneNumberFragment.kt:27.
- **CallLinkDetailsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/main/MainDetailRoute.kt:47.
- **EditCallLinkNamePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/main/MainDetailRoute.kt:96.
- **GroupStorySettingsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/group/GroupStorySettingsFragment.kt:28.
- **StoryViewsPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/viewer/views/StoryViewsFragment.kt:27.
- **MyStoriesPage2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/my/MyStoriesFragment.kt:30.
- **CreateStoryWithViewersPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/create/CreateStoryWithViewersFragment.kt:30.
- **ArchivePage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/StoriesNavigation.kt:36.
- **VerifyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/backups/remote/BackupKeyDisplayFragment.kt:153.
- **YourRecoveryKeyPage**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/backups/local/LocalBackupsFragment.kt:108.
- **AppSettingsPage**：Wire AppSettingsShell onNavigate to pushPathByName for settings destinations outside the four shell children, matching AppSettingsNavigationPage.ets navigate().
- **AppSettingsPage**：Mount donation and backup bottom sheets from InAppPaymentsBottomSheetDelegate when AppSettingsPage resumes.
- **AppSettingsPage**：Connect BannerManager banners (UnauthorizedBanner, DeprecatedBuildBanner, etc.) above the settings list.
- **AppSettingsPage**：Wire profile avatar BadgeImageView stack and Emojifier text rendering for the profile row.
- **MediaBackupsAreOffBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/MediaBackupsAreOffBottomSheet.kt:50.
- **MediaBackupsAreOffBottomSheet**：Mount overlay via integrate step on hosts: MainPage, SettingsSignalLoginDetailsPage, AppSettingsPage.
- **MonthlyDonationCanceledBottomSheetDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/badges/self/expired/MonthlyDonationCanceledBottomSheetDialogFragment.kt:52.
- **MonthlyDonationCanceledBottomSheetDialog**：Mount overlay via integrate step on hosts: AppSettingsPage, MainPage.
- **UpgradeToEnableOptimizedStorageSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/billing/upgrade/UpgradeToEnableOptimizedStorageSheet.kt:42.
- **UpgradeToEnableOptimizedStorageSheet**：Mount overlay via integrate step on hosts: ManagePage, ManageStorageSettingsPage.
- **EditCallLinkNameDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/calls/links/EditCallLinkNameDialogFragment.kt:57.
- **EditCallLinkNameDialog**：Mount overlay via integrate step on hosts: MainPage, WebRtcCallPage.
- **PromptBatterySaverDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/PromptBatterySaverDialogFragment.kt:27.
- **PromptBatterySaverDialog**：Mount overlay via integrate step on hosts: MainPage, NotificationsSettingsPage.
- **TerminalDonationBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/completed/TerminalDonationBottomSheet.kt:53.
- **TerminalDonationBottomSheet**：Mount overlay via integrate step on hosts: AppSettingsPage, MainPage.
- **Dialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/donate/DonateToSignalFragment.kt:72.
- **Dialog**：Mount overlay via integrate step on hosts: MainPage, MyStorySettingsPage.
- **DonationPendingBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/DonationPendingBottomSheet.kt:46.
- **DonationPendingBottomSheet**：Mount overlay via integrate step on hosts: AppSettingsPage, MainPage, CheckoutFlowPage.
- **ThanksForYourSupportBottomSheetDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/thanks/ThanksForYourSupportBottomSheetDialogFragment.kt:29.
- **ThanksForYourSupportBottomSheetDialog**：Mount overlay via integrate step on hosts: AppSettingsPage, MainPage.
- **ReenableScheduledMessagesDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/ReenableScheduledMessagesDialogFragment.kt:27.
- **ReenableScheduledMessagesDialog**：Mount overlay via integrate step on hosts: MainPage, MediaSendV3Page.
- **ScheduleMessageFtuxBottomSheetDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/ScheduleMessageFtuxBottomSheetDialog.kt:21.
- **ScheduleMessageFtuxBottomSheetDialog**：Mount overlay via integrate step on hosts: MainPage, MediaSendV3Page.
- **ScheduleMessageTimePickerBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/ScheduleMessageTimePickerBottomSheet.kt:42.
- **ScheduleMessageTimePickerBottomSheet**：Mount overlay via integrate step on hosts: MediaSendV3Page, MainPage.
- **SafetyNumberChangeDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/ui/error/SafetyNumberChangeDialog.java:38.
- **SafetyNumberChangeDialog**：Mount overlay via integrate step on hosts: MainPage, WebRtcCallPage.
- **GroupInviteSentDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/groups/ui/managegroup/dialogs/GroupInviteSentDialog.java:24.
- **GroupInviteSentDialog**：Mount overlay via integrate step on hosts: MainPage, AddGroupDetailsPage.
- **ChooseGroupStoryBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/mediasend/v2/stories/ChooseGroupStoryBottomSheet.kt:39.
- **ChooseGroupStoryBottomSheet**：Mount overlay via integrate step on hosts: MainPage, MultiselectForwardPage.
- **TurnOnNotificationsBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/notifications/TurnOnNotificationsBottomSheet.kt:53.
- **TurnOnNotificationsBottomSheet**：Mount overlay via integrate step on hosts: MainPage, NotificationsSettingsPage.
- **RecaptchaProofBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/ratelimit/RecaptchaProofBottomSheetFragment.java:25.
- **RecaptchaProofBottomSheet**：Mount overlay via integrate step on hosts: WebRtcCallPage, MainPage.
- **GroupLinkBottomSheetDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/recipients/ui/sharablegrouplink/GroupLinkBottomSheetDialogFragment.java:34.
- **GroupLinkBottomSheetDialog**：Mount overlay via integrate step on hosts: MainPage, ShareableGroupLinkPage, MemberSearchPage.
- **GroupStoryEducationSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/GroupStoryEducationSheet.kt:18.
- **GroupStoryEducationSheet**：Mount overlay via integrate step on hosts: MainPage, MultiselectForwardPage.
- **CreateStoryFlowDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/create/CreateStoryFlowDialogFragment.kt:12.
- **CreateStoryFlowDialog**：Mount overlay via integrate step on hosts: MainPage, MultiselectForwardPage.
- **SignalConnectionsBottomSheetDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/settings/my/SignalConnectionsBottomSheetDialogFragment.kt:12.
- **SignalConnectionsBottomSheetDialog**：Mount overlay via integrate step on hosts: MainPage, MyStorySettingsPage.
- **PermissionDeniedBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at core/ui/src/main/java/org/signal/core/ui/permissions/PermissionDeniedBottomSheet.kt:54.
- **PermissionDeniedBottomSheet**：Mount overlay via integrate step on hosts: CameraXPage, InternalSettingsPage.
- **KtDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/AppSettingsHostExtensions.kt:40.
- **KtDialog**：Mount overlay via integrate step on hosts: AppSettingsNavigationPage.
- **DonationErrorDialogsDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/errors/DonationErrorDialogs.kt:21.
- **DonationErrorDialogsDialog**：Mount overlay via integrate step on hosts: MessageBackupsCheckoutPage, UpgradeToEnableOptimizedStorageSheet, MainPage, CheckoutFlowPage.
- **DonationErrorDialogsDialog2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/subscription/errors/DonationErrorDialogs.kt:45.
- **DonationErrorDialogsDialog2**：Mount overlay via integrate step on hosts: MessageBackupsCheckoutPage, UpgradeToEnableOptimizedStorageSheet, MainPage, CheckoutFlowPage.
- **MultiselectForwardDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/mutiselect/forward/MultiselectForwardFragment.kt:352.
- **MultiselectForwardDialog**：Mount overlay via integrate step on hosts: MultiselectForwardPage, MediaPreviewPage.
- **GroupLimitDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/groups/ui/GroupLimitDialog.java:18.
- **GroupLimitDialog**：Mount overlay via integrate step on hosts: MainPage, PaymentRecipientSelectionPage.
- **MuteDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/MuteDialog.kt:57.
- **MuteDialog**：Mount overlay via integrate step on hosts: SoundsAndNotificationsSettingsPage, MainPage.
- **CanNotSendPaymentDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/CanNotSendPaymentDialog.java:27.
- **CanNotSendPaymentDialog**：Mount overlay via integrate step on hosts: CreatePaymentPage, MainPage, PaymentRecipientSelectionPage.
- **RecipientHasNotEnabledPaymentsDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/payments/preferences/RecipientHasNotEnabledPaymentsDialog.java:25.
- **RecipientHasNotEnabledPaymentsDialog**：Mount overlay via integrate step on hosts: CreatePaymentPage, MainPage.
- **PinOptOutDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/pin/PinOptOutDialog.java:27.
- **PinOptOutDialog**：Mount overlay via integrate step on hosts: SvrMigrationPage, AdvancedPinSettingsPage, CreateSvrPinPage, ConfirmSvrPinPage.
- **StoryDialogsDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/dialogs/StoryDialogs.kt:59.
- **StoryDialogsDialog**：Mount overlay via integrate step on hosts: StoryViewerPage, MainPage.
- **OffloadedMediaDialogUtilDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/util/OffloadedMediaDialogUtil.kt:15.
- **OffloadedMediaDialogUtilDialog**：Mount overlay via integrate step on hosts: MediaOverviewPage, MediaPreviewPage.
- **RestoreProgressDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/screens/shared/RestoreProgressDialog.kt:34.
- **RestoreProgressDialog**：Mount overlay via integrate step on hosts: LocalBackupRestorePage, RemoteRestorePage.
- **PermissionDeniedSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at core/ui/src/main/java/org/signal/core/ui/permissions/PermissionDeniedBottomSheet.kt:100.
- **PermissionDeniedSheet**：Mount overlay via integrate step on hosts: MediaSendV3Page, SelectContactPage.
- **QrScanProblemDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/app-settings/src/main/java/org/signal/appsettings/usernamelinks/UsernameQrScanTab.kt:129.
- **QrScanProblemDialog**：Mount overlay via integrate step on hosts: UsernameLinkSettingsPage, UsernameQrScannerPage.
- **EmojiPickerSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at lib/emoji/src/main/java/org/signal/emoji/EmojiPickers.kt:69.
- **EmojiPickerSheet**：Mount overlay via integrate step on hosts: EditAboutPage, EditNotificationProfilePage.
- **DoNotShareLoginBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at lib/signal-login/src/main/java/org/signal/signallogin/warning/DoNotShareLoginBottomSheet.kt:48.
- **DoNotShareLoginBottomSheet**：Mount overlay via integrate step on hosts: SignalLoginViewDetailsForManualSavePage, SignalLoginViewDetailsPage, SettingsSignalLoginDetailsPage, MessageBackupsCheckoutPage.
- **KeyLimitExceededDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/BackupKeyRotationDialogs.kt:44.
- **KeyLimitExceededDialog**：Mount overlay via integrate step on hosts: MessageBackupsCheckoutPage, SettingsSignalLoginDetailsPage, BackupKeyDisplayPage.
- **MaxTwoFactorMethodsReachedDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/app-settings/src/main/java/org/signal/appsettings/account/AccountSettingsScreen.kt:698.
- **MaxTwoFactorMethodsReachedDialog**：Mount overlay via integrate step on hosts: AccountSettingsPage, PasskeySetupPage.
- **ConfirmRemovePackDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/media-keyboard/src/main/java/org/signal/mediakeyboard/screens/sticker/StickerPageScreen.kt:169.
- **ConfirmRemovePackDialog**：Mount overlay via integrate step on hosts: MainPage, StickerSearchPage.
- **RegistrationErrorDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/registration/src/main/java/org/signal/registration/screens/aepentry/EnterAepScreen.kt:149.
- **RegistrationErrorDialog**：Mount overlay via integrate step on hosts: EnterAepForLocalBackupPage, EnterAepForRemoteBackupPreRegistrationPage, EnterAepForRemoteBackupPostRegistrationPage.
- **ScreenDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/settings/app/internal/dataseeding/DataSeedingPlaygroundFragment.kt:259.
- **ScreenDialog**：Mount overlay via integrate step on hosts: SettingsSignalLoginDetailsPage, DataSeedingPlaygroundPage.
- **Dialog2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/messagedetails/MessageDetailsFragment.kt:428.
- **Dialog2**：Mount overlay via integrate step on hosts: BubbleConversationPage, ConversationPopupPage.
- **StickerConfirmRemoveFavoriteDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at feature/media-keyboard/src/main/java/org/signal/mediakeyboard/screens/sticker/StickerPageScreen.kt:155.
- **StickerConfirmRemoveFavoriteDialog**：Mount overlay via integrate step on hosts: StickerSearchPage, MainPage.
- **CreateBackupBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/CreateBackupBottomSheet.kt:44.
- **CreateBackupBottomSheet**：Mount overlay via integrate step on hosts: BackupsSettingsPage, RemoteBackupsSettingsPage, MainPage.
- **RecoveryKeyPasteWarningDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/warning/RecoveryKeyPasteWarningFragment.kt:27.
- **RecoveryKeyPasteWarningDialog**：Mount overlay via integrate step on hosts: MainPage, MediaSendV3Page.
- **MultiselectForwardBottomSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/conversation/mutiselect/forward/MultiselectForwardBottomSheet.kt:17.
- **MultiselectForwardBottomSheet**：Mount overlay via integrate step on hosts: MainPage, MediaPreviewPage, MediaViewerPage, GroupLinkBottomSheetDialog, StickerManagementPage, StickerPackPreviewActivityV2Page, StoryViewerPage.
- **MultiShareDialogsDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/sharing/MultiShareDialogs.java:37.
- **MultiShareDialogsDialog**：Mount overlay via integrate step on hosts: ShareInterstitialPage, MediaSendV3Page, SharePage.
- **DownloadMediaDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/backup/v2/ui/subscription/BackupKeyRotationDialogs.kt:25.
- **DownloadMediaDialog**：Mount overlay via integrate step on hosts: MessageBackupsCheckoutPage, SettingsSignalLoginDetailsPage, BackupKeyDisplayPage.
- **SaveToPasswordManagerDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at lib/password-manager/src/main/java/org/signal/passwordmanager/compose/SaveToPasswordManagerDialog.kt:32.
- **SaveToPasswordManagerDialog**：Mount overlay via integrate step on hosts: MessageBackupsCheckoutPage, SignalLoginInfoPage, SettingsSignalLoginDetailsPage.
- **MemberLabelEducationSheet**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/groups/memberlabel/MemberLabelEducationSheet.kt:47.
- **MemberLabelEducationSheet**：Mount overlay via integrate step on hosts: TBD.
- **RecipientBottomSheetDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/recipients/ui/bottomsheet/RecipientBottomSheetDialogFragment.kt:58.
- **RecipientBottomSheetDialog**：Mount overlay via integrate step on hosts: InternalSearchPage, MainPage, StoryViewerPage, ManagePendingAndRequestingMembersPage, MemberSearchPage, PaymentsPage, PaymentsAllActivityPage.
- **BlockUnblockDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/BlockUnblockDialog.java:55.
- **BlockUnblockDialog**：Mount overlay via integrate step on hosts: MainPage, NewConversationPage, RecipientBottomSheetDialog.
- **BlockUnblockDialog2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/BlockUnblockDialog.java:100.
- **BlockUnblockDialog2**：Mount overlay via integrate step on hosts: BlockedUsersPage2, MainPage, RecipientBottomSheetDialog.
- **SignalProgressDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/components/SignalProgressDialog.kt:75.
- **SignalProgressDialog**：Mount overlay via integrate step on hosts: MainPage, MediaOverviewPage, RecipientBottomSheetDialog, SharePage.
- **StoryGroupReplyDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/stories/viewer/reply/group/StoryGroupReplyFragment.kt:314.
- **StoryGroupReplyDialog**：Mount overlay via integrate step on hosts: TBD.
- **CommunicationActionsDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/util/CommunicationActions.java:196.
- **CommunicationActionsDialog**：Mount overlay via integrate step on hosts: RecipientBottomSheetDialog, NewCallPage, MainPage, SharedContactDetailsPage, PaymentRecipientSelectionPage, NewConversationPage.
- **CommunicationActionsDialog2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/util/CommunicationActions.java:392.
- **CommunicationActionsDialog2**：Mount overlay via integrate step on hosts: MainPage, NewCallPage, SharedContactDetailsPage, RecipientBottomSheetDialog.
- **DeleteDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/util/DeleteDialog.kt:41.
- **DeleteDialog**：Mount overlay via integrate step on hosts: MainPage, StoryViewerPage.
- **DeleteDialog2**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/util/DeleteDialog.kt:85.
- **DeleteDialog2**：Mount overlay via integrate step on hosts: MainPage, DeleteDialog, StoryViewerPage.
- **DeleteDialog3**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/util/DeleteDialog.kt:106.
- **DeleteDialog3**：Mount overlay via integrate step on hosts: MainPage, DeleteDialog, StoryViewerPage, DeleteDialog2.
- **DialogsDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/util/Dialogs.java:33.
- **DialogsDialog**：Mount overlay via integrate step on hosts: ChangeNumberEnterPhoneNumberPage, MainPage, RecipientBottomSheetDialog, NewCallPage, SharedContactDetailsPage, CommunicationActionsDialog, PaymentRecipientSelectionPage, NewConversationPage.
- **VerifyIdentityActivityDialog**：Replace scaffold UI with 1:1 ArkUI from Android source at app/src/main/java/org/thoughtcrime/securesms/verify/VerifyIdentityActivity.java:67.
- **VerifyIdentityActivityDialog**：Mount overlay via integrate step on hosts: MainPage, WebRtcCallPage, RecipientBottomSheetDialog, SafetyNumberChangeDialog.

## 合并冲突与待办

无

## 集成

见 `.hometrans/ui/integrate.md`

## 构建与冒烟

- 构建：FAILED: COMPILE RESULT 112 errors (resource names / ArkTS); resume build in logic pipeline
- 冷启动冒烟：SKIPPED: build not successful

## 跳过的节点

| 节点 | 原因 |
|---|---|
| `activity:AppSettingsActivity` | shell（由 Infrastructure 步骤实现） |
| `activity:AvatarSelectionActivity` | shell（由 Infrastructure 步骤实现） |

