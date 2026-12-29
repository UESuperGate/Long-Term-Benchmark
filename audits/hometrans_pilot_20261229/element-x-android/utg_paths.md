# Navigation paths

Project: `D:\ltb_hometrans_pilot_elementx\workspace\android_src`

181 pages, 297 edges, 181 reachable from `activity:MainActivity`.

## Pages

### ElementCallActivity `activity:ElementCallActivity`

activity, declared at `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/ElementCallActivity.kt:67`, 1 step(s) from `activity:MainActivity`

1. tap "Join" → **ElementCallActivity** `activity:ElementCallActivity`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/ActiveCallTimelineItemView.kt:133`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/DefaultElementCallEntryPoint.kt:34` (startActivity-explicit)

### IncomingCallActivity `activity:IncomingCallActivity`

activity, declared at `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/IncomingCallActivity.kt:44`, 1 step(s) from `activity:MainActivity`

1. automatically → **IncomingCallActivity** `activity:IncomingCallActivity`
   - trigger `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/utils/ActiveCallManager.kt:280`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/notifications/RingingCallNotificationCreator.kt:155` (startActivity-explicit)

### PinUnlockActivity `activity:PinUnlockActivity`

activity, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/activity/PinUnlockActivity.kt:37`, 1 step(s) from `activity:MainActivity`

1. automatically → **PinUnlockActivity** `activity:PinUnlockActivity`
   - trigger `app/src/main/kotlin/io/element/android/x/MainActivity.kt:138`, navigation `app/src/main/kotlin/io/element/android/x/MainActivity.kt:139` (startActivity-explicit)

### ErrorDialog @AppErrorView.kt:35 `overlay:ErrorDialog@services/apperror/api/src/main/kotlin/io/element/android/services/apperror/api/AppErrorView.kt:35`

dialog, declared at `services/apperror/api/src/main/kotlin/io/element/android/services/apperror/api/AppErrorView.kt:35`, 1 step(s) from `activity:MainActivity`

1. automatically → **ErrorDialog @AppErrorView.kt:35** `overlay:ErrorDialog@services/apperror/api/src/main/kotlin/io/element/android/services/apperror/api/AppErrorView.kt:35`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/root/RootView.kt:55`, navigation `services/apperror/api/src/main/kotlin/io/element/android/services/apperror/api/AppErrorView.kt:35` (open-overlay)

### Select an account `route:AccountSelect`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:386`, 1 step(s) from `activity:MainActivity`

1. automatically → **Select an account** `route:AccountSelect`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:450`, navigation `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:452` (appyx)

### Share anonymous usage data to help us identify issues. `route:AnalyticsOptIn`

compose-route, declared at `features/ftue/impl/src/main/kotlin/io/element/android/features/ftue/impl/FtueFlowNode.kt:110`, 1 step(s) from `activity:MainActivity`

1. automatically → **Share anonymous usage data to help us identify issues.** `route:AnalyticsOptIn`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:244`, navigation `features/ftue/impl/src/main/kotlin/io/element/android/features/ftue/impl/FtueFlowNode.kt:141` (appyx)

### Chats `route:Home`

compose-route, declared at `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeView.kt:84`, 1 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)

### Be in your element `route:Onboarding`

compose-route, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:64`, 1 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)

### Send to `route:Share`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:591`, 1 step(s) from `activity:MainActivity`

1. automatically → **Send to** `route:Share`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:461`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:678` (appyx)

### You’re signed out `route:SignedOut`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:342`, 1 step(s) from `activity:MainActivity`

1. automatically → **You’re signed out** `route:SignedOut`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:158`, navigation `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:216` (appyx)

### Verify user `route:UserProfile`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:457`, 1 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)

### BlockConfirmationDialog `overlay:BlockConfirmationDialog`

dialog, declared at `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserDialogs.kt:50`, 2 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. tap (unlabelled) → **BlockConfirmationDialog** `overlay:BlockConfirmationDialog`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserSection.kt:93`, navigation `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserDialogs.kt:23` (open-overlay)

### This device is being removed `overlay:ConfirmationDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:203`

dialog, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:203`, 2 step(s) from `activity:MainActivity`

1. automatically → **PinUnlockActivity** `activity:PinUnlockActivity`
   - trigger `app/src/main/kotlin/io/element/android/x/MainActivity.kt:138`, navigation `app/src/main/kotlin/io/element/android/x/MainActivity.kt:139` (startActivity-explicit)
2. tap "Forgot PIN?" → **This device is being removed** `overlay:ConfirmationDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:203`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:378`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:203` (open-overlay)

### Element Pro required `overlay:ConfirmationDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:71`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:71`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **Element Pro required** `overlay:ConfirmationDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:71`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:71` (open-overlay)

### ConfirmationDialog @CrashDetectionView.kt:45 `overlay:ConfirmationDialog@features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/crash/CrashDetectionView.kt:45`

dialog, declared at `features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/crash/CrashDetectionView.kt:45`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. automatically → **ConfirmationDialog @CrashDetectionView.kt:45** `overlay:ConfirmationDialog@features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/crash/CrashDetectionView.kt:45`
   - trigger `features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/crash/CrashDetectionView.kt:28`, navigation `features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/crash/CrashDetectionView.kt:45` (open-overlay)

### ConfirmationDialog @RageshakeDetectionView.kt:79 `overlay:ConfirmationDialog@features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/detection/RageshakeDetectionView.kt:79`

dialog, declared at `features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/detection/RageshakeDetectionView.kt:79`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. automatically → **ConfirmationDialog @RageshakeDetectionView.kt:79** `overlay:ConfirmationDialog@features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/detection/RageshakeDetectionView.kt:79`
   - trigger `features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/detection/RageshakeDetectionView.kt:47`, navigation `features/rageshake/api/src/main/kotlin/io/element/android/features/rageshake/api/detection/RageshakeDetectionView.kt:79` (open-overlay)

### ConfirmationDialog @LocalNetworkPermissionDialogView.kt:29 `overlay:ConfirmationDialog@libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/localnetwork/LocalNetworkPermissionDialogView.kt:29`

dialog, declared at `libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/localnetwork/LocalNetworkPermissionDialogView.kt:29`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. automatically → **ConfirmationDialog @LocalNetworkPermissionDialogView.kt:29** `overlay:ConfirmationDialog@libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/localnetwork/LocalNetworkPermissionDialogView.kt:29`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:87`, navigation `libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/localnetwork/LocalNetworkPermissionDialogView.kt:29` (open-overlay)

### DropdownMenu `overlay:DropdownMenu`

menu, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/DropdownMenu.kt:26`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap [icon OverflowVertical] → **DropdownMenu** `overlay:DropdownMenu`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/HomeTopBar.kt:214`, navigation `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/HomeTopBar.kt:221` (open-overlay)

### ErrorDialog @CallScreenView.kt:154 `overlay:ErrorDialog@features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:154`

dialog, declared at `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:154`, 2 step(s) from `activity:MainActivity`

1. tap "Join" → **ElementCallActivity** `activity:ElementCallActivity`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/ActiveCallTimelineItemView.kt:133`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/DefaultElementCallEntryPoint.kt:34` (startActivity-explicit)
2. automatically → **ErrorDialog @CallScreenView.kt:154** `overlay:ErrorDialog@features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:154`
   - trigger `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenPresenter.kt:204`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:154` (open-overlay)

### ErrorDialog @CallScreenView.kt:83 `overlay:ErrorDialog@features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:83`

dialog, declared at `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:83`, 2 step(s) from `activity:MainActivity`

1. tap "Join" → **ElementCallActivity** `activity:ElementCallActivity`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/ActiveCallTimelineItemView.kt:133`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/DefaultElementCallEntryPoint.kt:34` (startActivity-explicit)
2. automatically → **ErrorDialog @CallScreenView.kt:83** `overlay:ErrorDialog@features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:83`
   - trigger `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:126`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:83` (open-overlay)

### This device is being removed `overlay:ErrorDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:210`

dialog, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:210`, 2 step(s) from `activity:MainActivity`

1. automatically → **PinUnlockActivity** `activity:PinUnlockActivity`
   - trigger `app/src/main/kotlin/io/element/android/x/MainActivity.kt:138`, navigation `app/src/main/kotlin/io/element/android/x/MainActivity.kt:139` (startActivity-explicit)
2. tap (unlabelled) → **This device is being removed** `overlay:ErrorDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:210`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:160`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:210` (open-overlay)

### ErrorDialog @PinUnlockView.kt:99 `overlay:ErrorDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:99`

dialog, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:99`, 2 step(s) from `activity:MainActivity`

1. automatically → **PinUnlockActivity** `activity:PinUnlockActivity`
   - trigger `app/src/main/kotlin/io/element/android/x/MainActivity.kt:138`, navigation `app/src/main/kotlin/io/element/android/x/MainActivity.kt:139` (startActivity-explicit)
2. tap "Use biometric" → **ErrorDialog @PinUnlockView.kt:99** `overlay:ErrorDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:99`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:376`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:99` (open-overlay)

### ErrorDialog @LoginModeView.kt:104 `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:104`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:104`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **ErrorDialog @LoginModeView.kt:104** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:104`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:104` (open-overlay)

### ErrorDialog @LoginModeView.kt:110 `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:110`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:110`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **ErrorDialog @LoginModeView.kt:110** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:110`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:110` (open-overlay)

### We couldn't reach this account provider. Please check that you have entered the account provider URL correctly. If the URL is correct, contact your account provider administrator for further help. `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:45`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:45`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **We couldn't reach this account provider. Please check that you have entered the account provider URL correctly. If the URL is correct, contact your account provider administrator for further help.** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:45`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:45` (open-overlay)

### The selected account provider doesn't support password or OAuth login. Please contact your account provider or choose a different one. `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:50`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:50`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **The selected account provider doesn't support password or OAuth login. Please contact your account provider or choose a different one.** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:50`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:50` (open-overlay)

### ErrorDialog @LoginModeView.kt:56 `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:56`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:56`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **ErrorDialog @LoginModeView.kt:56** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:56`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:56` (open-overlay)

### %1$s is not allowed to connect to %2$s. `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:86`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:86`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **%1$s is not allowed to connect to %2$s.** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:86`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:86` (open-overlay)

### ErrorDialog @LoginModeView.kt:98 `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:98`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:98`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **ErrorDialog @LoginModeView.kt:98** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:98`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:98` (open-overlay)

### ErrorDialog @AsyncActionView.kt:50 `overlay:ErrorDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:50`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:50`, 2 step(s) from `activity:MainActivity`

1. automatically → **Send to** `route:Share`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:461`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:678` (appyx)
2. automatically → **ErrorDialog @AsyncActionView.kt:50** `overlay:ErrorDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:50`
   - trigger `features/share/impl/src/main/kotlin/io/element/android/features/share/impl/ShareView.kt:23`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:50` (open-overlay)

### ErrorDialogWithDoNotShowAgain `overlay:ErrorDialogWithDoNotShowAgain`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/ErrorDialogWithDoNotShowAgain.kt:36`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. automatically → **ErrorDialogWithDoNotShowAgain** `overlay:ErrorDialogWithDoNotShowAgain`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:58`, navigation `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:62` (open-overlay)

### ForceNativeSlidingSyncMigrationDialog `overlay:ForceNativeSlidingSyncMigrationDialog`

dialog, declared at `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:112`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. automatically → **ForceNativeSlidingSyncMigrationDialog** `overlay:ForceNativeSlidingSyncMigrationDialog`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:78`, navigation `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:79` (open-overlay)

### InvalidAudioDeviceDialog `overlay:InvalidAudioDeviceDialog`

dialog, declared at `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:165`, 2 step(s) from `activity:MainActivity`

1. tap "Join" → **ElementCallActivity** `activity:ElementCallActivity`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/ActiveCallTimelineItemView.kt:133`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/DefaultElementCallEntryPoint.kt:34` (startActivity-explicit)
2. automatically → **InvalidAudioDeviceDialog** `overlay:InvalidAudioDeviceDialog`
   - trigger `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:131`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:96` (open-overlay)

### ModalBottomSheet `overlay:ModalBottomSheet`

sheet, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/ModalBottomSheet.kt:57`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap "Your spaces" → **ModalBottomSheet** `overlay:ModalBottomSheet`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/HomeTopBar.kt:277`, navigation `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/spacefilters/SpaceFiltersView.kt:77` (open-overlay)

### ProgressDialog @CallScreenView.kt:151 `overlay:ProgressDialog@features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:151`

dialog, declared at `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:151`, 2 step(s) from `activity:MainActivity`

1. tap "Join" → **ElementCallActivity** `activity:ElementCallActivity`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/ActiveCallTimelineItemView.kt:133`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/DefaultElementCallEntryPoint.kt:34` (startActivity-explicit)
2. automatically → **ProgressDialog @CallScreenView.kt:151** `overlay:ProgressDialog@features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:151`
   - trigger `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenPresenter.kt:92`, navigation `features/call/impl/src/main/kotlin/io/element/android/features/call/impl/ui/CallScreenView.kt:151` (open-overlay)

### ProgressDialog @HomeFlowNode.kt:175 `overlay:ProgressDialog@features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:175`

dialog, declared at `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:175`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **ProgressDialog @HomeFlowNode.kt:175** `overlay:ProgressDialog@features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:175`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:224`, navigation `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:219` (open-overlay)

### ProgressDialog @AsyncActionView.kt:76 `overlay:ProgressDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:76`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:76`, 2 step(s) from `activity:MainActivity`

1. automatically → **Send to** `route:Share`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:461`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:678` (appyx)
2. automatically → **ProgressDialog @AsyncActionView.kt:76** `overlay:ProgressDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:76`
   - trigger `features/share/impl/src/main/kotlin/io/element/android/features/share/impl/ShareView.kt:23`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:76` (open-overlay)

### RetryDialog @AsyncActionView.kt:56 `overlay:RetryDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`, 2 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. automatically → **RetryDialog @AsyncActionView.kt:56** `overlay:RetryDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/UserProfileView.kt:103`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56` (open-overlay)

### RoomListContextMenu `overlay:RoomListContextMenu`

sheet, declared at `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/roomlist/RoomListContextMenu.kt:39`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. long_press (unlabelled) → **RoomListContextMenu** `overlay:RoomListContextMenu`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/RoomSummaryRow.kt:124`, navigation `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeView.kt:105` (open-overlay)

### RoomListDeclineInviteMenu `overlay:RoomListDeclineInviteMenu`

sheet, declared at `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/roomlist/RoomListDeclineInviteMenu.kt:42`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap "Decline" → **RoomListDeclineInviteMenu** `overlay:RoomListDeclineInviteMenu`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/RoomSummaryRow.kt:114`, navigation `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeView.kt:114` (open-overlay)

### SlidingSyncNotSupportedDialog `overlay:SlidingSyncNotSupportedDialog`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/dialogs/SlidingSyncNotSupportedDialog.kt:22`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in to %1$s" → **SlidingSyncNotSupportedDialog** `overlay:SlidingSyncNotSupportedDialog`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:308`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:62` (open-overlay)

### UnblockConfirmationDialog `overlay:UnblockConfirmationDialog`

dialog, declared at `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserDialogs.kt:64`, 2 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. tap (unlabelled) → **UnblockConfirmationDialog** `overlay:UnblockConfirmationDialog`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserSection.kt:85`, navigation `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserDialogs.kt:35` (open-overlay)

### Report a problem `route:BugReport`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:357`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Report a problem" → **Report a problem** `route:BugReport`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/NotLoggedInFlowNode.kt:87`, navigation `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:328` (appyx)

### Account provider `route:ConfirmProvider`

compose-route, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderView.kt:72`, 2 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)

### New space `route:CreateSpace`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:534`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **New space** `route:CreateSpace`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:227`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:361` (appyx)

### Verification requested `route:IncomingVerification`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:615`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. automatically → **Verification requested** `route:IncomingVerification`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:187`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:214` (appyx)

### Invited by `route:JoinRoom`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/room/RoomFlowNode.kt:185`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Invited by** `route:JoinRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/RoomSummaryRow.kt:94`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/RoomFlowNode.kt:185` (appyx)

### LoadingRoom `route:LoadingRoom`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/room/joined/LoadingRoomNodeView.kt:36`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)

### Room info `route:RoomDetails`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:183`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)

### Encryption `route:SecureBackup`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:551`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Encryption** `route:SecureBackup`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:228`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:365` (appyx)

### Settings `route:Settings`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:472`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)

### Start chat `route:StartChat`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:517`, 2 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Start chat** `route:StartChat`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:226`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:357` (appyx)

### AvatarActionBottomSheet `overlay:AvatarActionBottomSheet`

sheet, declared at `libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/AvatarActionBottomSheet.kt:43`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **AvatarActionBottomSheet** `overlay:AvatarActionBottomSheet`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/user/editprofile/EditUserProfileView.kt:121`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/user/editprofile/EditUserProfileView.kt:71` (open-overlay)

### ChangeOwnRoleBottomSheet `overlay:ChangeOwnRoleBottomSheet`

sheet, declared at `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:140`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **ChangeOwnRoleBottomSheet** `overlay:ChangeOwnRoleBottomSheet`
   - trigger `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:83`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:120` (open-overlay)

### Are you sure that you want to cancel your request to join this room? `overlay:ConfirmationDialog@features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:193`

dialog, declared at `features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:193`, 3 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. automatically → **RetryDialog @AsyncActionView.kt:56** `overlay:RetryDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/UserProfileView.kt:103`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56` (open-overlay)
3. submit "Are you sure that you want to cancel your request to join this room?" → **Are you sure that you want to cancel your request to join this room?** `overlay:ConfirmationDialog@features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:193`
   - trigger `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`, navigation `features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:193` (open-overlay)

### Element Pro required `overlay:ConfirmationDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:83`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:83`, 3 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. tap "Continue" → **Element Pro required** `overlay:ConfirmationDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:83`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderView.kt:140`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:83` (open-overlay)

### Unblock user `overlay:ConfirmationDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/blockedusers/BlockedUsersView.kt:98`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/blockedusers/BlockedUsersView.kt:98`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **Unblock user** `overlay:ConfirmationDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/blockedusers/BlockedUsersView.kt:98`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/blockedusers/BlockedUsersView.kt:67`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/blockedusers/BlockedUsersView.kt:98` (open-overlay)

### Transfer ownership? `overlay:ConfirmationDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:180`

dialog, declared at `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:180`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Transfer ownership?** `overlay:ConfirmationDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:180`
   - trigger `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:105`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:180` (open-overlay)

### Add Admin? `overlay:ConfirmationDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:190`

dialog, declared at `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:190`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Add Admin?** `overlay:ConfirmationDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:190`
   - trigger `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:105`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/roles/ChangeRolesView.kt:190` (open-overlay)

### Reset permissions? `overlay:ConfirmationDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:105`

dialog, declared at `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:105`, 3 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. automatically → **RetryDialog @AsyncActionView.kt:56** `overlay:RetryDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/UserProfileView.kt:103`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56` (open-overlay)
3. submit "Reset permissions?" → **Reset permissions?** `overlay:ConfirmationDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:105`
   - trigger `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:105` (open-overlay)

### Are you sure you want to reset your digital identity? `overlay:ConfirmationDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:62`

dialog, declared at `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:62`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Encryption** `route:SecureBackup`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:228`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:365` (appyx)
3. tap (unlabelled) → **Are you sure you want to reset your digital identity?** `overlay:ConfirmationDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:62`
   - trigger `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:54`, navigation `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:62` (open-overlay)

### Have you saved your recovery key? `overlay:ConfirmationDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:65`

dialog, declared at `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:65`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Encryption** `route:SecureBackup`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:228`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:365` (appyx)
3. tap (unlabelled) → **Have you saved your recovery key?** `overlay:ConfirmationDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:65`
   - trigger `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:183`, navigation `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:65` (open-overlay)

### Enable encryption? `overlay:ConfirmationDialog@features/securityandprivacy/impl/src/main/kotlin/io/element/android/features/securityandprivacy/impl/root/SecurityAndPrivacyView.kt:400`

dialog, declared at `features/securityandprivacy/impl/src/main/kotlin/io/element/android/features/securityandprivacy/impl/root/SecurityAndPrivacyView.kt:400`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Enable encryption?** `overlay:ConfirmationDialog@features/securityandprivacy/impl/src/main/kotlin/io/element/android/features/securityandprivacy/impl/root/SecurityAndPrivacyView.kt:400`
   - trigger `features/securityandprivacy/impl/src/main/kotlin/io/element/android/features/securityandprivacy/impl/root/SecurityAndPrivacyView.kt:118`, navigation `features/securityandprivacy/impl/src/main/kotlin/io/element/android/features/securityandprivacy/impl/root/SecurityAndPrivacyView.kt:400` (open-overlay)

### ConfirmationDialog @SpaceView.kt:652 `overlay:ConfirmationDialog@features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:652`

dialog, declared at `features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:652`, 3 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. automatically → **RetryDialog @AsyncActionView.kt:56** `overlay:RetryDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/UserProfileView.kt:103`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56` (open-overlay)
3. submit "Removing a room will not affect the room access. To change the access go to Room info > Security & privacy." → **ConfirmationDialog @SpaceView.kt:652** `overlay:ConfirmationDialog@features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:652`
   - trigger `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`, navigation `features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:652` (open-overlay)

### ConfirmationDialog @PushHistoryView.kt:130 `overlay:ConfirmationDialog@libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:130`

dialog, declared at `libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:130`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap [icon OverflowVertical] → **DropdownMenu** `overlay:DropdownMenu`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/HomeTopBar.kt:214`, navigation `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/HomeTopBar.kt:221` (open-overlay)
3. tap "Reset" → **ConfirmationDialog @PushHistoryView.kt:130** `overlay:ConfirmationDialog@libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:130`
   - trigger `libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:108`, navigation `libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:130` (open-overlay)

### CreateDmConfirmationBottomSheet `overlay:CreateDmConfirmationBottomSheet`

sheet, declared at `libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/CreateDmConfirmationBottomSheet.kt:58`, 3 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. automatically → **RetryDialog @AsyncActionView.kt:56** `overlay:RetryDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/UserProfileView.kt:103`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56` (open-overlay)
3. submit "An error occurred when trying to start a chat" → **CreateDmConfirmationBottomSheet** `overlay:CreateDmConfirmationBottomSheet` (when data || is)
   - trigger `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:56`, navigation `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/impl/root/StartChatView.kt:134` (open-overlay)

### DeclineConfirmationDialog `overlay:DeclineConfirmationDialog`

dialog, declared at `features/invite/impl/src/main/kotlin/io/element/android/features/invite/impl/acceptdecline/AcceptDeclineInviteView.kt:98`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Invited by** `route:JoinRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/RoomSummaryRow.kt:94`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/RoomFlowNode.kt:185` (appyx)
3. tap "Decline" → **DeclineConfirmationDialog** `overlay:DeclineConfirmationDialog`
   - trigger `features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:228`, navigation `features/invite/impl/src/main/kotlin/io/element/android/features/invite/impl/acceptdecline/AcceptDeclineInviteView.kt:75` (open-overlay)

### EmojiPickerBottomSheet `overlay:EmojiPickerBottomSheet`

sheet, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/userstatus/UserStatusView.kt:346`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **EmojiPickerBottomSheet** `overlay:EmojiPickerBottomSheet`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/userstatus/UserStatusView.kt:114`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/userstatus/UserStatusView.kt:134` (open-overlay)

### %1$s is not allowed to connect to %2$s. `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:101`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:101`, 3 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. tap "Continue" → **%1$s is not allowed to connect to %2$s.** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:101`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderView.kt:140`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:101` (open-overlay)

### We couldn't reach this account provider. Please check that you have entered the account provider URL correctly. If the URL is correct, contact your account provider administrator for further help. `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:46`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:46`, 3 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. tap "Continue" → **We couldn't reach this account provider. Please check that you have entered the account provider URL correctly. If the URL is correct, contact your account provider administrator for further help.** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:46`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderView.kt:140`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:46` (open-overlay)

### The selected account provider doesn't support password or OAuth login. Please contact your account provider or choose a different one. `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:54`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:54`, 3 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. tap "Continue" → **The selected account provider doesn't support password or OAuth login. Please contact your account provider or choose a different one.** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:54`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderView.kt:140`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:54` (open-overlay)

### ErrorDialog @ChangeServerView.kt:62 `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:62`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:62`, 3 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. tap "Continue" → **ErrorDialog @ChangeServerView.kt:62** `overlay:ErrorDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:62`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderView.kt:140`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:62` (open-overlay)

### ErrorDialog @SecureBackupRootView.kt:218 `overlay:ErrorDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/root/SecureBackupRootView.kt:218`

dialog, declared at `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/root/SecureBackupRootView.kt:218`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Encryption** `route:SecureBackup`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:228`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:365` (appyx)
3. tap (unlabelled) → **ErrorDialog @SecureBackupRootView.kt:218** `overlay:ErrorDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/root/SecureBackupRootView.kt:218`
   - trigger `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/root/SecureBackupRootView.kt:153`, navigation `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/root/SecureBackupRootView.kt:218` (open-overlay)

### ErrorDialog @SecureBackupSetupView.kt:55 `overlay:ErrorDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:55`

dialog, declared at `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:55`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Encryption** `route:SecureBackup`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:228`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:365` (appyx)
3. automatically → **ErrorDialog @SecureBackupSetupView.kt:55** `overlay:ErrorDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:55`
   - trigger `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:131`, navigation `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/setup/SecureBackupSetupView.kt:55` (open-overlay)

### InviteProgressDialog `overlay:InviteProgressDialog`

dialog, declared at `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersView.kt:100`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. automatically → **InviteProgressDialog** `overlay:InviteProgressDialog`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersView.kt:58`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersView.kt:75` (open-overlay)

### LeaveRoomConfirmationDialog `overlay:LeaveRoomConfirmationDialog`

dialog, declared at `features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:110`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Leave room" → **LeaveRoomConfirmationDialog** `overlay:LeaveRoomConfirmationDialog`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:333`, navigation `features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:44` (open-overlay)

### LogoutActionDialog `overlay:LogoutActionDialog`

dialog, declared at `features/logout/impl/src/main/kotlin/io/element/android/features/logout/impl/ui/LogoutActionDialog.kt:20`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. automatically → **LogoutActionDialog** `overlay:LogoutActionDialog`
   - trigger `features/logout/impl/src/main/kotlin/io/element/android/features/logout/impl/direct/DefaultDirectLogoutView.kt:26`, navigation `features/logout/impl/src/main/kotlin/io/element/android/features/logout/impl/direct/DefaultDirectLogoutView.kt:28` (open-overlay)

### Removing device… `overlay:ProgressDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:90`

dialog, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:90`, 3 step(s) from `activity:MainActivity`

1. automatically → **PinUnlockActivity** `activity:PinUnlockActivity`
   - trigger `app/src/main/kotlin/io/element/android/x/MainActivity.kt:138`, navigation `app/src/main/kotlin/io/element/android/x/MainActivity.kt:139` (startActivity-explicit)
2. tap "Forgot PIN?" → **This device is being removed** `overlay:ConfirmationDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:203`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:378`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:203` (open-overlay)
3. tap (unlabelled) → **Removing device…** `overlay:ProgressDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:90`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:206`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/unlock/PinUnlockView.kt:90` (open-overlay)

### ProgressDialog @ChangeServerView.kt:116 `overlay:ProgressDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:116`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:116`, 3 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. tap "Continue" → **ProgressDialog @ChangeServerView.kt:116** `overlay:ProgressDialog@features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:116`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/confirmaccountprovider/ConfirmAccountProviderView.kt:140`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/changeserver/ChangeServerView.kt:116` (open-overlay)

### ProgressDialog @LabsView.kt:51 `overlay:ProgressDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/labs/LabsView.kt:51`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/labs/LabsView.kt:51`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. automatically → **ProgressDialog @LabsView.kt:51** `overlay:ProgressDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/labs/LabsView.kt:51`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/labs/LabsView.kt:93`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/labs/LabsView.kt:51` (open-overlay)

### ProgressDialog @RoomInviteMembersNode.kt:81 `overlay:ProgressDialog@features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersNode.kt:81`

dialog, declared at `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersNode.kt:81`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **ProgressDialog @RoomInviteMembersNode.kt:81** `overlay:ProgressDialog@features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersNode.kt:81`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersView.kt:58`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersNode.kt:81` (open-overlay)

### ProgressDialog @ResetIdentityPasswordView.kt:76 `overlay:ProgressDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/password/ResetIdentityPasswordView.kt:76`

dialog, declared at `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/password/ResetIdentityPasswordView.kt:76`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Encryption** `route:SecureBackup`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:228`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:365` (appyx)
3. automatically → **ProgressDialog @ResetIdentityPasswordView.kt:76** `overlay:ProgressDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/password/ResetIdentityPasswordView.kt:76`
   - trigger `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/password/ResetIdentityPasswordView.kt:67`, navigation `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/password/ResetIdentityPasswordView.kt:76` (open-overlay)

### We couldn’t display this room preview `overlay:RetryDialog@features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:152`

dialog, declared at `features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:152`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Invited by** `route:JoinRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/components/RoomSummaryRow.kt:94`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/RoomFlowNode.kt:185` (appyx)
3. automatically → **We couldn’t display this room preview** `overlay:RetryDialog@features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:152`
   - trigger `features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomFlowNode.kt:88`, navigation `features/joinroom/impl/src/main/kotlin/io/element/android/features/joinroom/impl/JoinRoomView.kt:152` (open-overlay)

### RetryDialog @BlockUserSection.kt:51 `overlay:RetryDialog@features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserSection.kt:51`

dialog, declared at `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserSection.kt:51`, 3 step(s) from `activity:MainActivity`

1. automatically → **Verify user** `route:UserProfile`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:518`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:665` (appyx)
2. tap (unlabelled) → **BlockConfirmationDialog** `overlay:BlockConfirmationDialog`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserSection.kt:93`, navigation `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserDialogs.kt:23` (open-overlay)
3. automatically → **RetryDialog @BlockUserSection.kt:51** `overlay:RetryDialog@features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserSection.kt:51`
   - trigger `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserDialogs.kt:24`, navigation `features/userprofile/shared/src/main/kotlin/io/element/android/features/userprofile/shared/blockuser/BlockUserSection.kt:51` (open-overlay)

### SaveChangesDialog `overlay:SaveChangesDialog`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/SaveChangesDialog.kt:19`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap [icon Back] → **SaveChangesDialog** `overlay:SaveChangesDialog`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/user/editprofile/EditUserProfileView.kt:88`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/user/editprofile/EditUserProfileView.kt:160` (open-overlay)

### UserStatusPickerBottomSheet `overlay:UserStatusPickerBottomSheet`

sheet, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/userstatus/UserStatusView.kt:206`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **UserStatusPickerBottomSheet** `overlay:UserStatusPickerBottomSheet`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/userstatus/UserStatusView.kt:92`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/userstatus/UserStatusView.kt:123` (open-overlay)

### VideoQualitySelectorDialog `overlay:VideoQualitySelectorDialog`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:460`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **VideoQualitySelectorDialog** `overlay:VideoQualitySelectorDialog`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/media/MediaSettingsView.kt:132`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/media/MediaSettingsView.kt:136` (open-overlay)

### New room `route:ConfigureRoom`

compose-route, declared at `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/StartChatNavigator.kt:40`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Start chat** `route:StartChat`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:226`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:357` (appyx)
3. tap "New room" → **New room** `route:ConfigureRoom`
   - trigger `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/impl/root/StartChatView.kt:181`, navigation `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/StartChatNavigator.kt:40` (appyx)

### Delete account `route:DeactivateAccount`

compose-route, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:201`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Delete account" → **Delete account** `route:DeactivateAccount`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/account/PreferencesAccountView.kt:148`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:201` (appyx)

### Developer options `route:DeveloperSettings`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Developer options** `route:DeveloperSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:154`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444` (appyx)

### Forward message `route:Forward`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:205`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Forward message** `route:Forward`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:166`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:167` (appyx)

### Invite people `route:InvitePeople`

compose-route, declared at `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:192`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Invite" → **Invite people** `route:InvitePeople`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:448`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:192` (appyx)

### Requests to join `route:KnockRequests`

compose-route, declared at `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:220`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Requests to join" → **Requests to join** `route:KnockRequests`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:355`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:220` (appyx)

### What type of device do you want to link? `route:LinkNewDevice`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:566`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Link new device" → **What type of device do you want to link?** `route:LinkNewDevice`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:477`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:478` (appyx)

### Location sharing `route:LocationSettings`

compose-route, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/location/LocationSettingsView.kt:46`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **Location sharing** `route:LocationSettings`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/root/PreferencesRootView.kt:336`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:165` (navigate)

### Screen lock `route:LockScreenSettings`

compose-route, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:157`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Screen lock" → **Screen lock** `route:LockScreenSettings`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/root/PreferencesRootView.kt:331`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:157` (appyx)

### Matrix is an open network for secure, decentralised communication. `route:LoginPassword`

compose-route, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/loginpassword/LoginPasswordView.kt:75`, 3 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. automatically → **Matrix is an open network for secure, decentralised communication.** `route:LoginPassword`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:121`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:253` (push)

### Media and files `route:MediaGallery`

compose-route, declared at `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:104`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Media and files" → **Media and files** `route:MediaGallery`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:245`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:208` (navigate)

### Message… `route:Messages`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:180`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)

### Notifications `route:NotificationSettings`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:440`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **Notifications** `route:NotificationSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:489`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:491` (appyx)

### Troubleshoot notifications `route:NotificationTroubleshoot`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:335`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. automatically → **ErrorDialogWithDoNotShowAgain** `overlay:ErrorDialogWithDoNotShowAgain`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:58`, navigation `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:62` (open-overlay)
3. tap "Settings" → **Troubleshoot notifications** `route:NotificationTroubleshoot`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/loggedin/LoggedInView.kt:68`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:335` (appyx)

### Polls `route:PollHistory`

compose-route, declared at `features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/history/PollHistoryView.kt:58`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Polls" → **Polls** `route:PollHistory`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:814`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:204` (push)

### Edit details `route:RoomDetailsEdit`

compose-route, declared at `features/roomdetailsedit/impl/src/main/kotlin/io/element/android/features/roomdetailsedit/impl/RoomDetailsEditView.kt:61`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Edit" → **Edit details** `route:RoomDetailsEdit`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:382`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsNode.kt:113` (navigate)

### Room directory `route:RoomDirectory`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:574`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Start chat** `route:StartChat`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:226`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:357` (appyx)
3. tap "Room directory" → **Room directory** `route:RoomDirectory`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:522`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:523` (appyx)

### Security & privacy `route:SecurityAndPrivacy`

compose-route, declared at `features/securityandprivacy/impl/src/main/kotlin/io/element/android/features/securityandprivacy/impl/root/SecurityAndPrivacyView.kt:63`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Security & privacy** `route:SecurityAndPrivacy`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:310`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:224` (navigate)

### Add your first room `route:Space`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:195`, 3 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)

### AccountDeactivationActionDialog `overlay:AccountDeactivationActionDialog`

dialog, declared at `features/deactivation/impl/src/main/kotlin/io/element/android/features/logout/impl/ui/AccountDeactivationActionDialog.kt:19`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Delete account" → **Delete account** `route:DeactivateAccount`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/account/PreferencesAccountView.kt:148`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:201` (appyx)
4. tap "Delete" → **AccountDeactivationActionDialog** `overlay:AccountDeactivationActionDialog`
   - trigger `features/deactivation/impl/src/main/kotlin/io/element/android/features/logout/impl/AccountDeactivationView.kt:143`, navigation `features/deactivation/impl/src/main/kotlin/io/element/android/features/logout/impl/AccountDeactivationView.kt:117` (open-overlay)

### AlertDialog `overlay:AlertDialog`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/AlertDialog.kt:27`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. automatically → **AlertDialog** `overlay:AlertDialog`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:285`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:286` (open-overlay)

### AttachmentsBottomSheet `overlay:AttachmentsBottomSheet`

sheet, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:43`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)

### CallRingtoneDialog `overlay:CallRingtoneDialog`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:382`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **Notifications** `route:NotificationSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:489`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:491` (appyx)
4. tap (unlabelled) → **CallRingtoneDialog** `overlay:CallRingtoneDialog`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:328`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:336` (open-overlay)

### CaptionWarningBottomSheet `overlay:CaptionWarningBottomSheet`

sheet, declared at `libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/CaptionWarningBottomSheet.kt:35`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap [icon InfoSolid] → **CaptionWarningBottomSheet** `overlay:CaptionWarningBottomSheet`
   - trigger `libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/TextComposer.kt:684`, navigation `libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/TextComposer.kt:692` (open-overlay)

### ConfirmationDialog @KnockRequestsListView.kt:249 `overlay:ConfirmationDialog@features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:249`

dialog, declared at `features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:249`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Requests to join" → **Requests to join** `route:KnockRequests`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:355`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:220` (appyx)
4. tap "Decline" → **ConfirmationDialog @KnockRequestsListView.kt:249** `overlay:ConfirmationDialog@features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:249`
   - trigger `features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:407`, navigation `features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:249` (open-overlay)

### Remove PIN? `overlay:ConfirmationDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsView.kt:71`

dialog, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsView.kt:71`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Screen lock" → **Screen lock** `route:LockScreenSettings`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/root/PreferencesRootView.kt:331`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:157` (appyx)
4. tap "Remove PIN" → **Remove PIN?** `overlay:ConfirmationDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsView.kt:71`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsView.kt:53`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsView.kt:71` (open-overlay)

### ConfirmationDialog @LinkView.kt:39 `overlay:ConfirmationDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/link/LinkView.kt:39`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/link/LinkView.kt:39`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **ConfirmationDialog @LinkView.kt:39** `overlay:ConfirmationDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/link/LinkView.kt:39`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:292`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/link/LinkView.kt:39` (open-overlay)

### ConfirmationDialog @SendFailureDialogView.kt:53 `overlay:ConfirmationDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/sendfailure/SendFailureDialogView.kt:53`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/sendfailure/SendFailureDialogView.kt:53`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **ConfirmationDialog @SendFailureDialogView.kt:53** `overlay:ConfirmationDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/sendfailure/SendFailureDialogView.kt:53`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/TimelineEventTimestampView.kt:76`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/sendfailure/SendFailureDialogView.kt:53` (open-overlay)

### ConfirmationDialog @PollContentView.kt:114 `overlay:ConfirmationDialog@features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:114`

dialog, declared at `features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:114`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Polls" → **Polls** `route:PollHistory`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:814`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:204` (push)
4. tap "End poll" → **ConfirmationDialog @PollContentView.kt:114** `overlay:ConfirmationDialog@features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:114`
   - trigger `features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:222`, navigation `features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:147` (open-overlay)

### Are you sure you want to mark all the rooms as read? `overlay:ConfirmationDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:56`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:56`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Developer options** `route:DeveloperSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:154`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444` (appyx)
4. tap (unlabelled) → **Are you sure you want to mark all the rooms as read?** `overlay:ConfirmationDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:56`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:221`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:56` (open-overlay)

### ConfirmationDialog @PermissionsView.kt:32 `overlay:ConfirmationDialog@libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/PermissionsView.kt:32`

dialog, declared at `libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/PermissionsView.kt:32`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Start chat** `route:StartChat`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:226`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:357` (appyx)
3. tap "New room" → **New room** `route:ConfigureRoom`
   - trigger `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/impl/root/StartChatView.kt:181`, navigation `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/StartChatNavigator.kt:40` (appyx)
4. automatically → **ConfirmationDialog @PermissionsView.kt:32** `overlay:ConfirmationDialog@libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/PermissionsView.kt:32`
   - trigger `features/createroom/impl/src/main/kotlin/io/element/android/features/createroom/impl/configureroom/ConfigureRoomView.kt:177`, navigation `libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/PermissionsView.kt:32` (open-overlay)

### CustomReactionBottomSheet `overlay:CustomReactionBottomSheet`

sheet, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/customreaction/CustomReactionBottomSheet.kt:32`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **CustomReactionBottomSheet** `overlay:CustomReactionBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:217`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesNode.kt:344` (open-overlay)

### ErrorDialog @LinkNewDeviceRootView.kt:133 `overlay:ErrorDialog@features/linknewdevice/impl/src/main/kotlin/io/element/android/features/linknewdevice/impl/screens/root/LinkNewDeviceRootView.kt:133`

dialog, declared at `features/linknewdevice/impl/src/main/kotlin/io/element/android/features/linknewdevice/impl/screens/root/LinkNewDeviceRootView.kt:133`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Link new device" → **What type of device do you want to link?** `route:LinkNewDevice`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:477`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:478` (appyx)
4. tap "Mobile device" → **ErrorDialog @LinkNewDeviceRootView.kt:133** `overlay:ErrorDialog@features/linknewdevice/impl/src/main/kotlin/io/element/android/features/linknewdevice/impl/screens/root/LinkNewDeviceRootView.kt:133`
   - trigger `features/linknewdevice/impl/src/main/kotlin/io/element/android/features/linknewdevice/impl/screens/root/LinkNewDeviceRootView.kt:90`, navigation `features/linknewdevice/impl/src/main/kotlin/io/element/android/features/linknewdevice/impl/screens/root/LinkNewDeviceRootView.kt:133` (open-overlay)

### ErrorDialog @FocusRequestStateView.kt:38 `overlay:ErrorDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:38`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:38`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **ErrorDialog @FocusRequestStateView.kt:38** `overlay:ErrorDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:38`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:229`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:38` (open-overlay)

### ErrorDialog @DeveloperSettingsView.kt:65 `overlay:ErrorDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:65`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:65`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Developer options** `route:DeveloperSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:154`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444` (appyx)
4. automatically → **ErrorDialog @DeveloperSettingsView.kt:65** `overlay:ErrorDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:65`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:89`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:65` (open-overlay)

### ErrorDialog @NotificationSettingsView.kt:493 `overlay:ErrorDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:493`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:493`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **Notifications** `route:NotificationSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:489`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:491` (appyx)
4. automatically → **ErrorDialog @NotificationSettingsView.kt:493** `overlay:ErrorDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:493`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:89`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:493` (open-overlay)

### ErrorDialog @RolesAndPermissionsView.kt:129 `overlay:ErrorDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:129`

dialog, declared at `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:129`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **ChangeOwnRoleBottomSheet** `overlay:ChangeOwnRoleBottomSheet`
   - trigger `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:83`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:120` (open-overlay)
4. automatically → **ErrorDialog @RolesAndPermissionsView.kt:129** `overlay:ErrorDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:129`
   - trigger `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:177`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:129` (open-overlay)

### We couldn’t display this room preview `overlay:ErrorDialog@features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:94`

dialog, declared at `features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:94`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Start chat** `route:StartChat`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:226`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:357` (appyx)
3. tap "Room directory" → **Room directory** `route:RoomDirectory`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:522`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:523` (appyx)
4. automatically → **We couldn’t display this room preview** `overlay:ErrorDialog@features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:94`
   - trigger `features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:66`, navigation `features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:94` (open-overlay)

### InvitePeopleConfirmModal `overlay:InvitePeopleConfirmModal`

sheet, declared at `features/invitepeople/impl/src/main/kotlin/io/element/android/features/invitepeople/impl/InvitePeopleView.kt:260`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Invite" → **Invite people** `route:InvitePeople`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:448`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:192` (appyx)
4. tap "Invite" → **InvitePeopleConfirmModal** `overlay:InvitePeopleConfirmModal`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/invite/RoomInviteMembersView.kt:92`, navigation `features/invitepeople/impl/src/main/kotlin/io/element/android/features/invitepeople/impl/InvitePeopleView.kt:164` (open-overlay)

### JumpToPositionButton `overlay:JumpToPositionButton`

popup, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:479`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. long_press [icon ChevronUp] → **JumpToPositionButton** `overlay:JumpToPositionButton`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:451`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:523` (open-overlay)

### LeaveRoomProgressDialog `overlay:LeaveRoomProgressDialog`

dialog, declared at `features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:132`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Leave room" → **LeaveRoomConfirmationDialog** `overlay:LeaveRoomConfirmationDialog`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:333`, navigation `features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:44` (open-overlay)
4. tap "Leave" → **LeaveRoomProgressDialog** `overlay:LeaveRoomProgressDialog`
   - trigger `features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:124`, navigation `features/leaveroom/impl/src/main/kotlin/io/element/android/features/leaveroom/impl/LeaveRoomView.kt:53` (open-overlay)

### LoginErrorDialog `overlay:LoginErrorDialog`

dialog, declared at `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/loginpassword/LoginPasswordView.kt:287`, 4 step(s) from `activity:MainActivity`

1. automatically → **Be in your element** `route:Onboarding`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:162`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:143` (appyx)
2. tap "Sign in manually" → **Account provider** `route:ConfirmProvider`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/onboarding/OnBoardingView.kt:297`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:166` (push)
3. automatically → **Matrix is an open network for secure, decentralised communication.** `route:LoginPassword`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:121`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/LoginFlowNode.kt:253` (push)
4. tap "Continue" → **LoginErrorDialog** `overlay:LoginErrorDialog`
   - trigger `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/loginpassword/LoginPasswordView.kt:157`, navigation `features/login/impl/src/main/kotlin/io/element/android/features/login/impl/screens/loginpassword/LoginPasswordView.kt:168` (open-overlay)

### MediaDetailsBottomSheet `overlay:MediaDetailsBottomSheet`

sheet, declared at `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/details/MediaDetailsBottomSheet.kt:59`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Media and files" → **Media and files** `route:MediaGallery`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:245`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:208` (navigate)
4. long_press (unlabelled) → **MediaDetailsBottomSheet** `overlay:MediaDetailsBottomSheet`
   - trigger `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:352`, navigation `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:182` (open-overlay)

### Message actions `overlay:MessageActions`

bottom-sheet, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/actionlist/ActionListView.kt:160`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. long_press (unlabelled) → **Message actions** `overlay:MessageActions`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:286`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/actionlist/ActionListView.kt:160` (open-overlay)

### MessageShieldDialog `overlay:MessageShieldDialog`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:284`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **MessageShieldDialog** `overlay:MessageShieldDialog`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/TimelineEventTimestampView.kt:69`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:280` (open-overlay)

### MessageSoundDialog `overlay:MessageSoundDialog`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:342`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **Notifications** `route:NotificationSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:489`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:491` (appyx)
4. tap (unlabelled) → **MessageSoundDialog** `overlay:MessageSoundDialog`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:301`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:309` (open-overlay)

### ProgressDialog @KnockRequestsListView.kt:271 `overlay:ProgressDialog@features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:271`

dialog, declared at `features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:271`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Requests to join" → **Requests to join** `route:KnockRequests`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:355`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:220` (appyx)
4. tap "Accept" → **ProgressDialog @KnockRequestsListView.kt:271** `overlay:ProgressDialog@features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:271`
   - trigger `features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:417`, navigation `features/knockrequests/impl/src/main/kotlin/io/element/android/features/knockrequests/impl/list/KnockRequestsListView.kt:271` (open-overlay)

### ProgressDialog @FocusRequestStateView.kt:45 `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:45`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:45`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **ProgressDialog @FocusRequestStateView.kt:45** `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:45`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/TimelineView.kt:229`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/focus/FocusRequestStateView.kt:45` (open-overlay)

### ProgressDialog @RolesAndPermissionsView.kt:126 `overlay:ProgressDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:126`

dialog, declared at `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:126`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **ChangeOwnRoleBottomSheet** `overlay:ChangeOwnRoleBottomSheet`
   - trigger `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:83`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:120` (open-overlay)
4. automatically → **ProgressDialog @RolesAndPermissionsView.kt:126** `overlay:ProgressDialog@features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:126`
   - trigger `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:177`, navigation `features/rolesandpermissions/impl/src/main/kotlin/io/element/android/features/rolesandpermissions/impl/root/RolesAndPermissionsView.kt:126` (open-overlay)

### ProgressDialog @ResetIdentityFlowNode.kt:169 `overlay:ProgressDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/ResetIdentityFlowNode.kt:169`

dialog, declared at `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/ResetIdentityFlowNode.kt:169`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Encryption** `route:SecureBackup`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:228`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:365` (appyx)
3. tap (unlabelled) → **Are you sure you want to reset your digital identity?** `overlay:ConfirmationDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:62`
   - trigger `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:54`, navigation `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:62` (open-overlay)
4. automatically → **ProgressDialog @ResetIdentityFlowNode.kt:169** `overlay:ProgressDialog@features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/ResetIdentityFlowNode.kt:169`
   - trigger `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/root/ResetIdentityRootView.kt:66`, navigation `features/securebackup/impl/src/main/kotlin/io/element/android/features/securebackup/impl/reset/ResetIdentityFlowNode.kt:169` (open-overlay)

### ReadReceiptBottomSheet `overlay:ReadReceiptBottomSheet`

sheet, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/receipt/bottomsheet/ReadReceiptBottomSheet.kt:40`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **ReadReceiptBottomSheet** `overlay:ReadReceiptBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:303`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:423` (open-overlay)

### ReinviteDialog `overlay:ReinviteDialog`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:497`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. automatically → **ReinviteDialog** `overlay:ReinviteDialog`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesPresenter.kt:214`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:498` (open-overlay)

### RenderingMapsNotSupportedDialog `overlay:RenderingMapsNotSupportedDialog`

dialog, declared at `features/location/api/src/main/kotlin/io/element/android/features/location/api/RenderingMapsNotSupportedDialog.kt:18`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **RenderingMapsNotSupportedDialog** `overlay:RenderingMapsNotSupportedDialog`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:611`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:337` (open-overlay)

### We couldn’t display this room preview `overlay:RetryDialog@features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:100`

dialog, declared at `features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:100`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Start chat** `route:StartChat`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:226`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:357` (appyx)
3. tap "Room directory" → **Room directory** `route:RoomDirectory`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:522`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:523` (appyx)
4. automatically → **We couldn’t display this room preview** `overlay:RetryDialog@features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:100`
   - trigger `features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:66`, navigation `features/roomaliasresolver/impl/src/main/kotlin/io/element/android/features/roomaliasresolver/impl/RoomAliasResolverView.kt:100` (open-overlay)

### SimpleModalBottomSheet `overlay:SimpleModalBottomSheet`

sheet, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/SimpleModalBottomSheet.kt:34`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)
4. tap (unlabelled) → **SimpleModalBottomSheet** `overlay:SimpleModalBottomSheet`
   - trigger `features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:176`, navigation `features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:234` (open-overlay)

### Choose how to receive notifications `overlay:SingleSelectionDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:258`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:258`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap (unlabelled) → **Notifications** `route:NotificationSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:489`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:491` (appyx)
4. tap (unlabelled) → **Choose how to receive notifications** `overlay:SingleSelectionDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:258`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:250`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/notifications/NotificationSettingsView.kt:258` (open-overlay)

### SkinTonePicker `overlay:SkinTonePicker`

popup, declared at `libraries/emoji/impl/src/main/kotlin/io/element/android/libraries/emoji/impl/picker/EmojiItem.kt:233`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. long_press (unlabelled) → **SkinTonePicker** `overlay:SkinTonePicker`
   - trigger `libraries/emoji/impl/src/main/kotlin/io/element/android/libraries/emoji/impl/picker/EmojiItem.kt:133`, navigation `libraries/emoji/impl/src/main/kotlin/io/element/android/libraries/emoji/impl/picker/EmojiItem.kt:233` (open-overlay)

### TextComposerLinkDialog `overlay:TextComposerLinkDialog`

dialog, declared at `libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/TextComposerLinkDialog.kt:30`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap [icon Link] → **TextComposerLinkDialog** `overlay:TextComposerLinkDialog`
   - trigger `libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/components/TextFormatting.kt:150`, navigation `libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/components/TextFormatting.kt:138` (open-overlay)

### TextFieldDialog @PreferenceTextField.kt:54 `overlay:TextFieldDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/preferences/PreferenceTextField.kt:54`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/preferences/PreferenceTextField.kt:54`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Developer options** `route:DeveloperSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:154`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444` (appyx)
4. tap "Custom Element Call base URL" → **TextFieldDialog @PreferenceTextField.kt:54** `overlay:TextFieldDialog@libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/preferences/PreferenceTextField.kt:54`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/appsettings/AppDeveloperSettingsView.kt:158`, navigation `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/preferences/PreferenceTextField.kt:54` (open-overlay)

### TopicViewerBottomSheet `overlay:TopicViewerBottomSheet`

sheet, declared at `features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:229`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)
4. tap (unlabelled) → **TopicViewerBottomSheet** `overlay:TopicViewerBottomSheet`
   - trigger `features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:176`, navigation `features/space/impl/src/main/kotlin/io/element/android/features/space/impl/root/SpaceView.kt:198` (open-overlay)

### VoiceMessagePermissionRationaleDialog `overlay:VoiceMessagePermissionRationaleDialog`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/voicemessages/composer/VoiceMessagePermissionRationaleDialog.kt:17`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. automatically → **VoiceMessagePermissionRationaleDialog** `overlay:VoiceMessagePermissionRationaleDialog`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:544`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:545` (open-overlay)

### VoiceMessageSendingFailedDialog `overlay:VoiceMessageSendingFailedDialog`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/voicemessages/composer/VoiceMessageSendingFailedDialog.kt:17`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. automatically → **VoiceMessageSendingFailedDialog** `overlay:VoiceMessageSendingFailedDialog`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:555`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:556` (open-overlay)

### Invite people `route:AddPeople`

compose-route, declared at `features/createroom/impl/src/main/kotlin/io/element/android/features/createroom/impl/CreateRoomFlowNode.kt:61`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Start chat** `route:StartChat`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:226`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:357` (appyx)
3. tap "New room" → **New room** `route:ConfigureRoom`
   - trigger `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/impl/root/StartChatView.kt:181`, navigation `features/startchat/impl/src/main/kotlin/io/element/android/features/startchat/StartChatNavigator.kt:40` (appyx)
4. tap "Create" → **Invite people** `route:AddPeople`
   - trigger `features/createroom/impl/src/main/kotlin/io/element/android/features/createroom/impl/configureroom/ConfigureRoomView.kt:197`, navigation `features/createroom/impl/src/main/kotlin/io/element/android/features/createroom/impl/CreateRoomFlowNode.kt:61` (appyx)

### Create Poll `route:CreatePoll`

compose-route, declared at `features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/create/CreatePollView.kt:64`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Polls" → **Polls** `route:PollHistory`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:814`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:204` (push)
4. tap "Edit poll" → **Create Poll** `route:CreatePoll`
   - trigger `features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:216`, navigation `features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/history/PollHistoryFlowNode.kt:69` (push)

### Media viewer `route:MediaViewer`

compose-route, declared at `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/viewer/MediaViewerView.kt:125`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Media and files" → **Media and files** `route:MediaGallery`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:245`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:208` (navigate)
4. tap (unlabelled) → **Media viewer** `route:MediaViewer`
   - trigger `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:351`, navigation `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/root/MediaGalleryFlowNode.kt:102` (navigate)

### Pinned messages `route:PinnedMessages`

compose-route, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/list/PinnedMessagesListView.kt:67`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **Pinned messages** `route:PinnedMessages`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/banner/PinnedMessagesBannerView.kt:153`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:352` (push)

### Push history `route:PushHistory`

compose-route, declared at `libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:58`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Developer options** `route:DeveloperSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:154`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444` (appyx)
4. tap "Push history" → **Push history** `route:PushHistory`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:244`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:213` (navigate)

### People `route:RoomMemberList`

compose-route, declared at `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:192`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)
4. tap "People" → **People** `route:RoomMemberList`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:229`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:230` (appyx)

### Choose PIN `route:SetupPin`

compose-route, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsFlowNode.kt:122`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Screen lock" → **Screen lock** `route:LockScreenSettings`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/root/PreferencesRootView.kt:331`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:157` (appyx)
4. tap "Change PIN code" → **Choose PIN** `route:SetupPin`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsView.kt:44`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsFlowNode.kt:122` (appyx)

### Location `route:ShowLocation`

compose-route, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:797`, 4 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **Location** `route:ShowLocation`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesNode.kt:296`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:797` (appyx)

### ConfirmationDialog @MessagesView.kt:390 `overlay:ConfirmationDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:390`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:390`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. long_press (unlabelled) → **Message actions** `overlay:MessageActions`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:286`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/actionlist/ActionListView.kt:160` (open-overlay)
5. tap "End poll" → **ConfirmationDialog @MessagesView.kt:390** `overlay:ConfirmationDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:390`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/actionlist/ActionListView.kt:248`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:406` (open-overlay)

### Delete Poll `overlay:ConfirmationDialog@features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/create/CreatePollView.kt:80`

dialog, declared at `features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/create/CreatePollView.kt:80`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Polls" → **Polls** `route:PollHistory`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:814`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:204` (push)
4. tap "Edit poll" → **Create Poll** `route:CreatePoll`
   - trigger `features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:216`, navigation `features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/history/PollHistoryFlowNode.kt:69` (push)
5. tap "Delete Poll" → **Delete Poll** `overlay:ConfirmationDialog@features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/create/CreatePollView.kt:80`
   - trigger `features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/create/CreatePollView.kt:210`, navigation `features/poll/impl/src/main/kotlin/io/element/android/features/poll/impl/create/CreatePollPresenter.kt:132` (open-overlay)

### ErrorDialog @SetupPinView.kt:118 `overlay:ErrorDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/setup/pin/SetupPinView.kt:118`

dialog, declared at `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/setup/pin/SetupPinView.kt:118`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Settings** `route:Settings`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:225`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:353` (appyx)
3. tap "Screen lock" → **Screen lock** `route:LockScreenSettings`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/root/PreferencesRootView.kt:331`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:157` (appyx)
4. tap "Change PIN code" → **Choose PIN** `route:SetupPin`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsView.kt:44`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/settings/LockScreenSettingsFlowNode.kt:122` (appyx)
5. input (unlabelled) → **ErrorDialog @SetupPinView.kt:118** `overlay:ErrorDialog@features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/setup/pin/SetupPinView.kt:118`
   - trigger `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/setup/pin/SetupPinView.kt:110`, navigation `features/lockscreen/impl/src/main/kotlin/io/element/android/features/lockscreen/impl/setup/pin/SetupPinView.kt:118` (open-overlay)

### ErrorDialog @PinnedMessagesListView.kt:138 `overlay:ErrorDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/list/PinnedMessagesListView.kt:138`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/list/PinnedMessagesListView.kt:138`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **Pinned messages** `route:PinnedMessages`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/banner/PinnedMessagesBannerView.kt:153`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:352` (push)
5. automatically → **ErrorDialog @PinnedMessagesListView.kt:138** `overlay:ErrorDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/list/PinnedMessagesListView.kt:138`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/list/PinnedMessagesListView.kt:137`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/list/PinnedMessagesListView.kt:138` (open-overlay)

### Please switch account first to navigate to the event. `overlay:ErrorDialog@libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:143`

dialog, declared at `libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:143`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Developer options** `route:DeveloperSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:154`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444` (appyx)
4. tap "Push history" → **Push history** `route:PushHistory`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:244`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/PreferencesFlowNode.kt:213` (navigate)
5. tap (unlabelled) → **Please switch account first to navigate to the event.** `overlay:ErrorDialog@libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:143`
   - trigger `libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryView.kt:173`, navigation `libraries/troubleshoot/impl/src/main/kotlin/io/element/android/libraries/troubleshoot/impl/history/PushHistoryPresenter.kt:87` (open-overlay)

### LocationConstraintsDialog `overlay:LocationConstraintsDialog`

dialog, declared at `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/common/ui/LocationConstraintsDialog.kt:19`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **Location** `route:ShowLocation`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesNode.kt:296`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:797` (appyx)
5. tap (unlabelled) → **LocationConstraintsDialog** `overlay:LocationConstraintsDialog`
   - trigger `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/show/ShowLocationView.kt:192`, navigation `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/show/ShowLocationView.kt:67` (open-overlay)

### MediaDeleteConfirmationBottomSheet `overlay:MediaDeleteConfirmationBottomSheet`

sheet, declared at `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/details/MediaDeleteConfirmationBottomSheet.kt:54`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Media and files" → **Media and files** `route:MediaGallery`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:245`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:208` (navigate)
4. long_press (unlabelled) → **MediaDetailsBottomSheet** `overlay:MediaDetailsBottomSheet`
   - trigger `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:352`, navigation `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:182` (open-overlay)
5. tap "Delete file" → **MediaDeleteConfirmationBottomSheet** `overlay:MediaDeleteConfirmationBottomSheet`
   - trigger `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/details/MediaDetailsBottomSheet.kt:157`, navigation `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:214` (open-overlay)

### ProgressDialog @DeveloperSettingsView.kt:53 `overlay:ProgressDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:53`

dialog, declared at `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:53`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap (unlabelled) → **Developer options** `route:DeveloperSettings`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:154`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:444` (appyx)
4. tap (unlabelled) → **Are you sure you want to mark all the rooms as read?** `overlay:ConfirmationDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:56`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:221`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:56` (open-overlay)
5. automatically → **ProgressDialog @DeveloperSettingsView.kt:53** `overlay:ProgressDialog@features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:53`
   - trigger `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:60`, navigation `features/preferences/impl/src/main/kotlin/io/element/android/features/preferences/impl/developer/DeveloperSettingsView.kt:53` (open-overlay)

### RetryDialog @MediaViewerView.kt:742 `overlay:RetryDialog@libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/viewer/MediaViewerView.kt:742`

dialog, declared at `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/viewer/MediaViewerView.kt:742`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **Room info** `route:RoomDetails`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:230`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:374` (appyx)
3. tap "Media and files" → **Media and files** `route:MediaGallery`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsView.kt:245`, navigation `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/RoomDetailsFlowNode.kt:208` (navigate)
4. tap (unlabelled) → **Media viewer** `route:MediaViewer`
   - trigger `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/MediaGalleryView.kt:351`, navigation `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/gallery/root/MediaGalleryFlowNode.kt:102` (navigate)
5. automatically → **RetryDialog @MediaViewerView.kt:742** `overlay:RetryDialog@libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/viewer/MediaViewerView.kt:742`
   - trigger `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/viewer/MediaViewerView.kt:474`, navigation `libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/viewer/MediaViewerView.kt:742` (open-overlay)

### RoomMemberActionsBottomSheet `overlay:RoomMemberActionsBottomSheet`

sheet, declared at `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:217`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)
4. tap "People" → **People** `route:RoomMemberList`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:229`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:230` (appyx)
5. tap (unlabelled) → **RoomMemberActionsBottomSheet** `overlay:RoomMemberActionsBottomSheet`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/members/RoomMemberListView.kt:112`, navigation `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:75` (open-overlay)

### Remove message? `overlay:TextFieldDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:461`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:461`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. long_press (unlabelled) → **Message actions** `overlay:MessageActions`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:286`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/actionlist/ActionListView.kt:160` (open-overlay)
5. tap "Remove" → **Remove message?** `overlay:TextFieldDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:461`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/actionlist/ActionListView.kt:248`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:461` (open-overlay)

### Add media `route:AttachmentsPreview`

compose-route, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:97`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Photo & Video Library" → **Add media** `route:AttachmentsPreview`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:117`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:288` (push)

### Share location `route:ShareLocation`

compose-route, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:319`, 5 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Share location" → **Share location** `route:ShareLocation`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:128`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:319` (appyx)

### Your live location history will be stored in the room and visible to members after the session ends. `overlay:ConfirmationDialog@features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:91`

dialog, declared at `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:91`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Share location" → **Share location** `route:ShareLocation`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:128`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:319` (appyx)
6. tap "Share live location" → **Your live location history will be stored in the room and visible to members after the session ends.** `overlay:ConfirmationDialog@features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:91`
   - trigger `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:254`, navigation `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:91` (open-overlay)

### ListDialog `overlay:ListDialog`

dialog, declared at `libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/ListDialog.kt:34`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Photo & Video Library" → **Add media** `route:AttachmentsPreview`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:117`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:288` (push)
6. tap "Tap to change the video upload quality" → **ListDialog** `overlay:ListDialog`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:426`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:480` (open-overlay)

### LiveLocationDurationDialog `overlay:LiveLocationDurationDialog`

dialog, declared at `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:307`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Share location" → **Share location** `route:ShareLocation`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:128`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:319` (appyx)
6. tap "Share live location" → **LiveLocationDurationDialog** `overlay:LiveLocationDurationDialog`
   - trigger `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:254`, navigation `features/location/impl/src/main/kotlin/io/element/android/features/location/impl/share/ShareLocationView.kt:98` (open-overlay)

### ProgressDialog @AttachmentsPreviewView.kt:221 `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:221`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:221`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Photo & Video Library" → **Add media** `route:AttachmentsPreview`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:117`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:288` (push)
6. automatically → **ProgressDialog @AttachmentsPreviewView.kt:221** `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:221`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:220`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:221` (open-overlay)

### ProgressDialog @AttachmentsPreviewView.kt:238 `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:238`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:238`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Photo & Video Library" → **Add media** `route:AttachmentsPreview`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:117`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:288` (push)
6. tap (unlabelled) → **ProgressDialog @AttachmentsPreviewView.kt:238** `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:238`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:535`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:238` (open-overlay)

### ProgressDialog @AttachmentsPreviewView.kt:247 `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:247`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:247`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Photo & Video Library" → **Add media** `route:AttachmentsPreview`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:117`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:288` (push)
6. tap (unlabelled) → **ProgressDialog @AttachmentsPreviewView.kt:247** `overlay:ProgressDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:247`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:535`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:247` (open-overlay)

### RetryDialog @AttachmentsPreviewView.kt:255 `overlay:RetryDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:255`

dialog, declared at `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:255`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Message…** `route:Messages`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:328` (appyx)
4. tap (unlabelled) → **AttachmentsBottomSheet** `overlay:AttachmentsBottomSheet`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/MessageComposerView.kt:108`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesView.kt:537` (open-overlay)
5. tap "Photo & Video Library" → **Add media** `route:AttachmentsPreview`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/messagecomposer/AttachmentsBottomSheet.kt:117`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/MessagesFlowNode.kt:288` (push)
6. tap (unlabelled) → **RetryDialog @AttachmentsPreviewView.kt:255** `overlay:RetryDialog@features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:255`
   - trigger `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:535`, navigation `features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/AttachmentsPreviewView.kt:255` (open-overlay)

### Are you sure you want to ban this member? `overlay:TextFieldDialog@features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:139`

dialog, declared at `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:139`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)
4. tap "People" → **People** `route:RoomMemberList`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:229`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:230` (appyx)
5. tap (unlabelled) → **RoomMemberActionsBottomSheet** `overlay:RoomMemberActionsBottomSheet`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/members/RoomMemberListView.kt:112`, navigation `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:75` (open-overlay)
6. tap (unlabelled) → **Are you sure you want to ban this member?** `overlay:TextFieldDialog@features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:139`
   - trigger `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:334`, navigation `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:139` (open-overlay)

### Are you sure you want to unban this member? `overlay:TextFieldDialog@features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:178`

dialog, declared at `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:178`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)
4. tap "People" → **People** `route:RoomMemberList`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:229`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:230` (appyx)
5. tap (unlabelled) → **RoomMemberActionsBottomSheet** `overlay:RoomMemberActionsBottomSheet`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/members/RoomMemberListView.kt:112`, navigation `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:75` (open-overlay)
6. tap (unlabelled) → **Are you sure you want to unban this member?** `overlay:TextFieldDialog@features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:178`
   - trigger `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:348`, navigation `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:178` (open-overlay)

### Are you sure you want to remove this member? `overlay:TextFieldDialog@features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:99`

dialog, declared at `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:99`, 6 step(s) from `activity:MainActivity`

1. automatically → **Chats** `route:Home`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/RootFlowNode.kt:150`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:245` (appyx)
2. tap (unlabelled) → **LoadingRoom** `route:LoadingRoom`
   - trigger `features/home/impl/src/main/kotlin/io/element/android/features/home/impl/HomeFlowNode.kt:200`, navigation `appnav/src/main/kotlin/io/element/android/appnav/LoggedInFlowNode.kt:648` (appyx)
3. automatically → **Add your first room** `route:Space`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomFlowNode.kt:101`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:326` (appyx)
4. tap "People" → **People** `route:RoomMemberList`
   - trigger `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:229`, navigation `appnav/src/main/kotlin/io/element/android/appnav/room/joined/JoinedRoomLoadedFlowNode.kt:230` (appyx)
5. tap (unlabelled) → **RoomMemberActionsBottomSheet** `overlay:RoomMemberActionsBottomSheet`
   - trigger `features/roomdetails/impl/src/main/kotlin/io/element/android/features/roomdetails/impl/members/RoomMemberListView.kt:112`, navigation `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:75` (open-overlay)
6. tap (unlabelled) → **Are you sure you want to remove this member?** `overlay:TextFieldDialog@features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:99`
   - trigger `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:320`, navigation `features/roommembermoderation/impl/src/main/kotlin/io/element/android/features/roommembermoderation/impl/RoomMemberModerationView.kt:99` (open-overlay)
