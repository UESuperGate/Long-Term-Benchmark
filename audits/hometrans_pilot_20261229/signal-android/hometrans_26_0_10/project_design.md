## 项目结构

```text
entry/  # HAP
└── src/
    └── main/
        └── ets/
            ├── account/
            ├── applicationability/
            ├── backup/
            ├── calling/
            ├── contacts/
            ├── entryability/
            ├── entrybackupability/
            ├── groups/
            ├── media/
            ├── messaging/
            ├── notifications/
            ├── pages/
            │   ├── components/
            │   │   ├── AccountSettingsPage/
            │   │   ├── AppSettingsPage/
            │   │   ├── AvatarPickerPage/
            │   │   ├── BadgesOverviewPage/
            │   │   ├── BlockedUsersPage2/
            │   │   ├── BlockUnblockDialog/
            │   │   ├── BlockUnblockDialog2/
            │   │   ├── CanNotSendPaymentDialog/
            │   │   ├── ChooseGroupStoryBottomSheet/
            │   │   ├── CommunicationActionsDialog/
            │   │   ├── CommunicationActionsDialog2/
            │   │   ├── ConfirmBackupKeyDisplayPage/
            │   │   ├── ConfirmRemovePackDialog/
            │   │   ├── CreateBackupBottomSheet/
            │   │   ├── DeleteDialog/
            │   │   ├── DeleteDialog2/
            │   │   ├── DeleteDialog3/
            │   │   ├── Dialog/
            │   │   ├── Dialog2/
            │   │   ├── DialogsDialog/
            │   │   ├── DonationErrorDialogsDialog/
            │   │   ├── DonationErrorDialogsDialog2/
            │   │   ├── DonationPendingBottomSheet/
            │   │   ├── DoNotShareLoginBottomSheet/
            │   │   ├── DownloadMediaDialog/
            │   │   ├── EditCallLinkNameDialog/
            │   │   ├── EmojiPickerSheet/
            │   │   ├── GridDividerDecoration/
            │   │   ├── GroupInviteSentDialog/
            │   │   ├── GroupLimitDialog/
            │   │   ├── GroupLinkBottomSheetDialog/
            │   │   ├── GroupStoryEducationSheet/
            │   │   ├── KeyLimitExceededDialog/
            │   │   ├── KtDialog/
            │   │   ├── LinkDevicePage/
            │   │   ├── MaxTwoFactorMethodsReachedDialog/
            │   │   ├── MediaBackupsAreOffBottomSheet/
            │   │   ├── MemberLabelEducationSheet/
            │   │   ├── MonthlyDonationCanceledBottomSheetDialog/
            │   │   ├── MultiselectForwardBottomSheet/
            │   │   ├── MultiselectForwardDialog/
            │   │   ├── MultiShareDialogsDialog/
            │   │   ├── MuteDialog/
            │   │   ├── OffloadedMediaDialogUtilDialog/
            │   │   ├── PermissionDeniedBottomSheet/
            │   │   ├── PermissionDeniedSheet/
            │   │   ├── PinOptOutDialog/
            │   │   ├── PromptBatterySaverDialog/
            │   │   ├── QrScanProblemDialog/
            │   │   ├── RecaptchaProofBottomSheet/
            │   │   ├── RecipientBottomSheetDialog/
            │   │   ├── RecipientHasNotEnabledPaymentsDialog/
            │   │   ├── RecoveryKeyPasteWarningDialog/
            │   │   ├── ReenableScheduledMessagesDialog/
            │   │   ├── RegistrationErrorDialog/
            │   │   ├── RestoreProgressDialog/
            │   │   ├── SafetyNumberChangeDialog/
            │   │   ├── SaveToPasswordManagerDialog/
            │   │   ├── ScheduleMessageFtuxBottomSheetDialog/
            │   │   ├── ScheduleMessageTimePickerBottomSheet/
            │   │   ├── ScreenDialog/
            │   │   ├── SelectFeaturedBadgePage/
            │   │   ├── SignalConnectionsBottomSheetDialog/
            │   │   ├── SignalProgressDialog/
            │   │   ├── StickerConfirmRemoveFavoriteDialog/
            │   │   ├── StoryDialogsDialog/
            │   │   ├── StoryGroupReplyDialog/
            │   │   ├── TerminalDonationBottomSheet/
            │   │   ├── TextAvatarCreationPage/
            │   │   ├── ThanksForYourSupportBottomSheetDialog/
            │   │   ├── TotpSetupPage/
            │   │   ├── TurnOnNotificationsBottomSheet/
            │   │   ├── UpgradeToEnableOptimizedStorageSheet/
            │   │   ├── VectorAvatarCreationPage/
            │   │   └── VerifyIdentityActivityDialog/
            │   ├── integration/
            │   ├── model/
            │   │   ├── AccountSettingsPage/
            │   │   ├── AppSettingsPage/
            │   │   ├── AvatarPickerPage/
            │   │   ├── BadgesOverviewPage/
            │   │   ├── BlockedUsersPage2/
            │   │   ├── ConfirmBackupKeyDisplayPage/
            │   │   ├── ForgotBackupKeyPage/
            │   │   ├── GiftFlowRecipientSelectionPage/
            │   │   ├── LinkDevicePage/
            │   │   ├── SelectFeaturedBadgePage/
            │   │   ├── TextAvatarCreationPage/
            │   │   ├── TotpSetupPage/
            │   │   └── VectorAvatarCreationPage/
            │   └── viewmodel/
            ├── payments/
            ├── persistence/
            ├── preferences/
            ├── security/
            ├── stories/
            └── transport/
```

## 模块语义

| 模块路径 | 模块功能 |
|---|---|
| entry/src/main/ets/account | 响应注册、设备关联与资料管理操作，维护账户身份和会话状态，并呈现操作结果。 |
| entry/src/main/ets/messaging | 响应会话打开、消息发送和接收事件，处理消息生命周期与投递状态，并更新会话内容。 |
| entry/src/main/ets/groups | 响应群组创建、邀请和成员管理操作，维护群组状态并呈现变更。 |
| entry/src/main/ets/contacts | 响应联系人查询与同步，维护收件人索引并提供可选择的联系人。 |
| entry/src/main/ets/calling | 响应呼叫、接听与通话记录操作，维护通话状态并呈现呼叫结果。 |
| entry/src/main/ets/media | 响应附件、相机、贴纸及媒体发送操作，处理媒体准备、上传与展示。 |
| entry/src/main/ets/stories | 响应动态发布与查看，维护动态内容和浏览状态。 |
| entry/src/main/ets/backup | 响应备份、恢复与设备迁移操作，处理归档数据并呈现进度和结果。 |
| entry/src/main/ets/preferences | 响应应用与聊天设置变更，保存设置并向相关功能提供当前配置。 |
| entry/src/main/ets/notifications | 响应消息和呼叫事件，管理提醒策略并展示系统通知。 |
| entry/src/main/ets/security | 响应身份验证与安全状态变更，管理密钥、信任状态和安全提示。 |
| entry/src/main/ets/payments | 响应捐赠、订阅与账单操作，管理购买状态并呈现交易结果。 |
| entry/src/main/ets/transport | 响应网络连接与后台任务触发，协调服务通信、重试和数据传输。 |
| entry/src/main/ets/persistence | 响应各业务功能的数据读写请求，维护关系数据与键值状态的一致性。 |
| . | 组织 . 路径下的源文件并形成上一级结构职责边界。 |
| entry | 组织 entry 路径下的源文件并形成上一级结构职责边界。 |
| entry/src | 组织 src 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main | 组织 main 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets | 组织 ets 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/applicationability | 组织 applicationability 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/entryability | 组织 entryability 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/entrybackupability | 组织 entrybackupability 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages | 组织 pages 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components | 组织 components 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/AccountSettingsPage | 组织 AccountSettingsPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/AppSettingsPage | 组织 AppSettingsPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/AvatarPickerPage | 组织 AvatarPickerPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/BadgesOverviewPage | 组织 BadgesOverviewPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/BlockedUsersPage2 | 组织 BlockedUsersPage2 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/BlockUnblockDialog | 组织 BlockUnblockDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/BlockUnblockDialog2 | 组织 BlockUnblockDialog2 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/CanNotSendPaymentDialog | 组织 CanNotSendPaymentDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ChooseGroupStoryBottomSheet | 组织 ChooseGroupStoryBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/CommunicationActionsDialog | 组织 CommunicationActionsDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/CommunicationActionsDialog2 | 组织 CommunicationActionsDialog2 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ConfirmBackupKeyDisplayPage | 组织 ConfirmBackupKeyDisplayPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ConfirmRemovePackDialog | 组织 ConfirmRemovePackDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/CreateBackupBottomSheet | 组织 CreateBackupBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DeleteDialog | 组织 DeleteDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DeleteDialog2 | 组织 DeleteDialog2 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DeleteDialog3 | 组织 DeleteDialog3 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/Dialog | 组织 Dialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/Dialog2 | 组织 Dialog2 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DialogsDialog | 组织 DialogsDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DonationErrorDialogsDialog | 组织 DonationErrorDialogsDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DonationErrorDialogsDialog2 | 组织 DonationErrorDialogsDialog2 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DonationPendingBottomSheet | 组织 DonationPendingBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DoNotShareLoginBottomSheet | 组织 DoNotShareLoginBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/DownloadMediaDialog | 组织 DownloadMediaDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/EditCallLinkNameDialog | 组织 EditCallLinkNameDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/EmojiPickerSheet | 组织 EmojiPickerSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/GridDividerDecoration | 组织 GridDividerDecoration 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/GroupInviteSentDialog | 组织 GroupInviteSentDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/GroupLimitDialog | 组织 GroupLimitDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/GroupLinkBottomSheetDialog | 组织 GroupLinkBottomSheetDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/GroupStoryEducationSheet | 组织 GroupStoryEducationSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/KeyLimitExceededDialog | 组织 KeyLimitExceededDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/KtDialog | 组织 KtDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/LinkDevicePage | 组织 LinkDevicePage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MaxTwoFactorMethodsReachedDialog | 组织 MaxTwoFactorMethodsReachedDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MediaBackupsAreOffBottomSheet | 组织 MediaBackupsAreOffBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MemberLabelEducationSheet | 组织 MemberLabelEducationSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MonthlyDonationCanceledBottomSheetDialog | 组织 MonthlyDonationCanceledBottomSheetDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MultiselectForwardBottomSheet | 组织 MultiselectForwardBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MultiselectForwardDialog | 组织 MultiselectForwardDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MultiShareDialogsDialog | 组织 MultiShareDialogsDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/MuteDialog | 组织 MuteDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/OffloadedMediaDialogUtilDialog | 组织 OffloadedMediaDialogUtilDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/PermissionDeniedBottomSheet | 组织 PermissionDeniedBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/PermissionDeniedSheet | 组织 PermissionDeniedSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/PinOptOutDialog | 组织 PinOptOutDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/PromptBatterySaverDialog | 组织 PromptBatterySaverDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/QrScanProblemDialog | 组织 QrScanProblemDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/RecaptchaProofBottomSheet | 组织 RecaptchaProofBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/RecipientBottomSheetDialog | 组织 RecipientBottomSheetDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/RecipientHasNotEnabledPaymentsDialog | 组织 RecipientHasNotEnabledPaymentsDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/RecoveryKeyPasteWarningDialog | 组织 RecoveryKeyPasteWarningDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ReenableScheduledMessagesDialog | 组织 ReenableScheduledMessagesDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/RegistrationErrorDialog | 组织 RegistrationErrorDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/RestoreProgressDialog | 组织 RestoreProgressDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/SafetyNumberChangeDialog | 组织 SafetyNumberChangeDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/SaveToPasswordManagerDialog | 组织 SaveToPasswordManagerDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ScheduleMessageFtuxBottomSheetDialog | 组织 ScheduleMessageFtuxBottomSheetDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ScheduleMessageTimePickerBottomSheet | 组织 ScheduleMessageTimePickerBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ScreenDialog | 组织 ScreenDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/SelectFeaturedBadgePage | 组织 SelectFeaturedBadgePage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/SignalConnectionsBottomSheetDialog | 组织 SignalConnectionsBottomSheetDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/SignalProgressDialog | 组织 SignalProgressDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/StickerConfirmRemoveFavoriteDialog | 组织 StickerConfirmRemoveFavoriteDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/StoryDialogsDialog | 组织 StoryDialogsDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/StoryGroupReplyDialog | 组织 StoryGroupReplyDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/TerminalDonationBottomSheet | 组织 TerminalDonationBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/ThanksForYourSupportBottomSheetDialog | 组织 ThanksForYourSupportBottomSheetDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/TotpSetupPage | 组织 TotpSetupPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/TurnOnNotificationsBottomSheet | 组织 TurnOnNotificationsBottomSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/UpgradeToEnableOptimizedStorageSheet | 组织 UpgradeToEnableOptimizedStorageSheet 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/VectorAvatarCreationPage | 组织 VectorAvatarCreationPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/components/VerifyIdentityActivityDialog | 组织 VerifyIdentityActivityDialog 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/integration | 组织 integration 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model | 组织 model 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/AccountSettingsPage | 组织 AccountSettingsPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/AppSettingsPage | 组织 AppSettingsPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/AvatarPickerPage | 组织 AvatarPickerPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/BadgesOverviewPage | 组织 BadgesOverviewPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/BlockedUsersPage2 | 组织 BlockedUsersPage2 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/ConfirmBackupKeyDisplayPage | 组织 ConfirmBackupKeyDisplayPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/ForgotBackupKeyPage | 组织 ForgotBackupKeyPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/GiftFlowRecipientSelectionPage | 组织 GiftFlowRecipientSelectionPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/LinkDevicePage | 组织 LinkDevicePage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/SelectFeaturedBadgePage | 组织 SelectFeaturedBadgePage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/TextAvatarCreationPage | 组织 TextAvatarCreationPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/TotpSetupPage | 组织 TotpSetupPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/model/VectorAvatarCreationPage | 组织 VectorAvatarCreationPage 路径下的源文件并形成上一级结构职责边界。 |
| entry/src/main/ets/pages/viewmodel | 组织 viewmodel 路径下的源文件并形成上一级结构职责边界。 |
