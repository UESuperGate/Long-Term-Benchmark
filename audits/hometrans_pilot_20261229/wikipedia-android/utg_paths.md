# Navigation paths

Project: `D:\ltb_hometrans_pilot\workspace\android_src`

259 pages, 1090 edges, 251 reachable from `activity:MainActivity`.

## Pages

### CreateAccountEncourageActivity `activity:CreateAccountEncourageActivity`

activity, declared at `app/src/main/java/org/wikipedia/createaccount/CreateAccountEncourageActivity.kt:19`, 1 step(s) from `activity:MainActivity`

1. automatically → **CreateAccountEncourageActivity** `activity:CreateAccountEncourageActivity`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:388`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:389` (startActivity-explicit)

### InitialOnboardingActivity `activity:InitialOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:31`, 1 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)

### ReadingChallengeOnboardingActivity `activity:ReadingChallengeOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:58`, 1 step(s) from `activity:MainActivity`

1. automatically → **ReadingChallengeOnboardingActivity** `activity:ReadingChallengeOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:383`, navigation `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:261` (startActivity-explicit)

### MaterialAlertDialogBuilder in BaseActivity `dialog:BaseActivity@196`

dialog, declared at `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:196`, 1 step(s) from `activity:MainActivity`

1. automatically → **MaterialAlertDialogBuilder in BaseActivity** `dialog:BaseActivity@196`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:196` (open-overlay)

### Logged out `dialog:BaseActivity@337`

dialog, declared at `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:337`, 1 step(s) from `activity:MainActivity`

1. automatically → **Logged out** `dialog:BaseActivity@337`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:178`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:337` (open-overlay)

### Reading list sync turned off `dialog:ReadingListSyncBehaviorDialogs@20`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:20`, 1 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)

### MainFragment `fragment:MainFragment`

fragment, declared at `app/src/main/java/org/wikipedia/main/MainFragment.kt:99`, 1 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)

### ReadingChallengeInstallWidgetDialog `sheet:ReadingChallengeInstallWidgetDialog`

sheet, declared at `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeInstallWidgetDialog.kt:42`, 1 step(s) from `activity:MainActivity`

1. automatically → **ReadingChallengeInstallWidgetDialog** `sheet:ReadingChallengeInstallWidgetDialog`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:90`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:93` (open-overlay)

### ActivityTabOnboardingActivity `activity:ActivityTabOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/activitytab/ActivityTabOnboardingActivity.kt:61`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **ActivityTabOnboardingActivity** `activity:ActivityTabOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/activitytab/ActivityTabOnboardingActivity.kt:88` (startActivity-explicit)

### LoginActivity `activity:LoginActivity`

activity, declared at `app/src/main/java/org/wikipedia/login/LoginActivity.kt:48`, 2 step(s) from `activity:MainActivity`

1. automatically → **Logged out** `dialog:BaseActivity@337`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:178`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:337` (open-overlay)
2. tap "Log in" → **LoginActivity** `activity:LoginActivity`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:341`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:343` (startActivity-explicit)

### NotificationActivity `activity:NotificationActivity`

activity, declared at `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:71`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)

### PageActivity `activity:PageActivity`

activity, declared at `app/src/main/java/org/wikipedia/page/PageActivity.kt:112`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)

### PersonalizationActivity `activity:PersonalizationActivity`

activity, declared at `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationActivity.kt:18`, 2 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap (unlabelled) → **PersonalizationActivity** `activity:PersonalizationActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:68`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:71` (startActivity-explicit)

### SearchActivity `activity:SearchActivity`

activity, declared at `app/src/main/java/org/wikipedia/search/SearchActivity.kt:16`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchActivity** `activity:SearchActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:74` (startActivity-explicit)

### SettingsActivity `activity:SettingsActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:11`, 2 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)

### TabActivity `activity:TabActivity`

activity, declared at `app/src/main/java/org/wikipedia/page/tabs/TabActivity.kt:36`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **TabActivity** `activity:TabActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:327` (startActivity-explicit)

### WikipediaLanguagesActivity `activity:WikipediaLanguagesActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:11`, 2 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap "Add or edit your languages" → **WikipediaLanguagesActivity** `activity:WikipediaLanguagesActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingScreen.kt:356`, navigation `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:25` (startActivity-explicit)

### A reading list has been shared with you `dialog:MainFragment@560`

dialog, declared at `app/src/main/java/org/wikipedia/main/MainFragment.kt:560`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. automatically → **A reading list has been shared with you** `dialog:MainFragment@560`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:165`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:560` (open-overlay)

### ActivityTabFragment `fragment:ActivityTabFragment`

fragment, declared at `app/src/main/java/org/wikipedia/activitytab/ActivityTabFragment.kt:83`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)

### HistoryFragment `fragment:HistoryFragment`

fragment, declared at `app/src/main/java/org/wikipedia/history/HistoryFragment.kt:52`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Search" → **HistoryFragment** `fragment:HistoryFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:25` (fragment-embed)

### HomeFragment `fragment:HomeFragment`

fragment, declared at `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:92`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)

### ReadingListsFragment `fragment:ReadingListsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:76`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)

### Log in to join the challenge `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:101`

dialog, declared at `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:101`, 2 step(s) from `activity:MainActivity`

1. automatically → **ReadingChallengeOnboardingActivity** `activity:ReadingChallengeOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:383`, navigation `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:261` (startActivity-explicit)
2. tap "Join the challenge" → **Log in to join the challenge** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:101` (when showLoginDialog)
   - trigger `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:135`, navigation `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeOnboardingActivity.kt:135` (open-overlay)

### MenuNavTabDialog `sheet:MenuNavTabDialog`

sheet, declared at `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:28`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)

### SearchWidgetInstallDialog `sheet:SearchWidgetInstallDialog`

sheet, declared at `app/src/main/java/org/wikipedia/widgets/SearchWidgetInstallDialog.kt:32`, 2 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)

### ActivityTabCustomizationActivity `activity:ActivityTabCustomizationActivity`

activity, declared at `app/src/main/java/org/wikipedia/activitytab/ActivityTabCustomizationActivity.kt:40`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. tap "Switch them on" → **ActivityTabCustomizationActivity** `activity:ActivityTabCustomizationActivity`
   - trigger `app/src/main/java/org/wikipedia/activitytab/ActivityTabFragment.kt:237`, navigation `app/src/main/java/org/wikipedia/activitytab/ActivityTabCustomizationActivity.kt:88` (startActivity-explicit)

### ArticleEditDetailsActivity `activity:ArticleEditDetailsActivity`

activity, declared at `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:14`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)

### CategoryActivity `activity:CategoryActivity`

activity, declared at `app/src/main/java/org/wikipedia/categories/CategoryActivity.kt:42`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. tap (unlabelled) → **CategoryActivity** `activity:CategoryActivity`
   - trigger `app/src/main/java/org/wikipedia/activitytab/ReadingHistoryModule.kt:444`, navigation `app/src/main/java/org/wikipedia/categories/CategoryActivity.kt:244` (startActivity-explicit)

### CreateAccountActivity `activity:CreateAccountActivity`

activity, declared at `app/src/main/java/org/wikipedia/createaccount/CreateAccountActivity.kt:43`, 3 step(s) from `activity:MainActivity`

1. automatically → **Logged out** `dialog:BaseActivity@337`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:178`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:337` (open-overlay)
2. tap "Log in" → **LoginActivity** `activity:LoginActivity`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:341`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:343` (startActivity-explicit)
3. tap "Join Wikipedia" → **CreateAccountActivity** `activity:CreateAccountActivity`
   - trigger `app/src/main/java/org/wikipedia/login/LoginActivity.kt:189`, navigation `app/src/main/java/org/wikipedia/createaccount/CreateAccountActivity.kt:440` (startActivity-explicit)

### DidYouKnowActivity `activity:DidYouKnowActivity`

activity, declared at `app/src/main/java/org/wikipedia/feed/didyouknow/DidYouKnowActivity.kt:41`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **DidYouKnowActivity** `activity:DidYouKnowActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/didyouknow/DidYouKnowActivity.kt:91` (startActivity-explicit)

### EditSectionActivity `activity:EditSectionActivity`

activity, declared at `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:80`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)

### ExploreFeedBuildingActivity `activity:ExploreFeedBuildingActivity`

activity, declared at `app/src/main/java/org/wikipedia/feed/onboarding/ExploreFeedBuildingActivity.kt:41`, 3 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap (unlabelled) → **PersonalizationActivity** `activity:PersonalizationActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:68`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:71` (startActivity-explicit)
3. tap "Next" → **ExploreFeedBuildingActivity** `activity:ExploreFeedBuildingActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:218`, navigation `app/src/main/java/org/wikipedia/feed/onboarding/ExploreFeedBuildingActivity.kt:58` (startActivity-explicit)

### ExploreFeedUpdatePromptActivity `activity:ExploreFeedUpdatePromptActivity`

activity, declared at `app/src/main/java/org/wikipedia/feed/onboarding/ExploreFeedUpdatePromptActivity.kt:60`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. automatically → **ExploreFeedUpdatePromptActivity** `activity:ExploreFeedUpdatePromptActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:131`, navigation `app/src/main/java/org/wikipedia/feed/onboarding/ExploreFeedUpdatePromptActivity.kt:90` (startActivity-explicit)

### FilePageActivity `activity:FilePageActivity`

activity, declared at `app/src/main/java/org/wikipedia/commons/FilePageActivity.kt:13`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **FilePageActivity** `activity:FilePageActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:190` (startActivity-explicit)

### GalleryActivity `activity:GalleryActivity`

activity, declared at `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:69`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)

### GamesHubActivity `activity:GamesHubActivity`

activity, declared at `app/src/main/java/org/wikipedia/games/GamesHubActivity.kt:24`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_games_hub_container → **GamesHubActivity** `activity:GamesHubActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:67`, navigation `app/src/main/java/org/wikipedia/games/GamesHubActivity.kt:119` (startActivity-explicit)

### HomeFeedSettingsActivity `activity:HomeFeedSettingsActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:12`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)

### NewsActivity `activity:NewsActivity`

activity, declared at `app/src/main/java/org/wikipedia/feed/news/NewsActivity.kt:15`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **NewsActivity** `activity:NewsActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/news/NewsActivity.kt:35` (startActivity-explicit)

### NotificationFilterActivity `activity:NotificationFilterActivity`

activity, declared at `app/src/main/java/org/wikipedia/notifications/NotificationFilterActivity.kt:21`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap "Mark all as read" → **NotificationFilterActivity** `activity:NotificationFilterActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:183`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationFilterActivity.kt:196` (startActivity-explicit)

### NotificationSettingsActivity `activity:NotificationSettingsActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/NotificationSettingsActivity.kt:7`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap "Notification preferences" → **NotificationSettingsActivity** `activity:NotificationSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:191`, navigation `app/src/main/java/org/wikipedia/settings/NotificationSettingsActivity.kt:16` (startActivity-explicit)

### OnThisDayActivity `activity:OnThisDayActivity`

activity, declared at `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:11`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayActivity** `activity:OnThisDayActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:26` (startActivity-explicit)

### OnThisDayGameActivity `activity:OnThisDayGameActivity`

activity, declared at `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:40`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayGameActivity** `activity:OnThisDayGameActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:214` (startActivity-explicit)

### PlacesActivity `activity:PlacesActivity`

activity, declared at `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:12`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_places_container → **PlacesActivity** `activity:PlacesActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:73`, navigation `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:26` (startActivity-explicit)

### RandomActivity `activity:RandomActivity`

activity, declared at `app/src/main/java/org/wikipedia/random/RandomActivity.kt:43`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RandomActivity** `activity:RandomActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/random/RandomActivity.kt:115` (startActivity-explicit)

### ReadingListActivity `activity:ReadingListActivity`

activity, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:23`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **ReadingListActivity** `activity:ReadingListActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:86` (startActivity-explicit)

### RecommendedReadingListOnboardingActivity `activity:RecommendedReadingListOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:8`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListOnboardingActivity** `activity:RecommendedReadingListOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:25` (startActivity-explicit)

### RecommendedReadingListSettingsActivity `activity:RecommendedReadingListSettingsActivity`

activity, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsActivity.kt:31`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListSettingsActivity** `activity:RecommendedReadingListSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsActivity.kt:179` (startActivity-explicit)

### ResetPasswordActivity `activity:ResetPasswordActivity`

activity, declared at `app/src/main/java/org/wikipedia/login/ResetPasswordActivity.kt:26`, 3 step(s) from `activity:MainActivity`

1. automatically → **Logged out** `dialog:BaseActivity@337`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:178`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:337` (open-overlay)
2. tap "Log in" → **LoginActivity** `activity:LoginActivity`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:341`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:343` (startActivity-explicit)
3. tap "Log in" → **ResetPasswordActivity** `activity:ResetPasswordActivity`
   - trigger `app/src/main/java/org/wikipedia/login/LoginActivity.kt:185`, navigation `app/src/main/java/org/wikipedia/login/ResetPasswordActivity.kt:184` (startActivity-explicit)

### SingleWebViewActivity `activity:SingleWebViewActivity`

activity, declared at `app/src/main/java/org/wikipedia/activity/SingleWebViewActivity.kt:42`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **TabActivity** `activity:TabActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:327` (startActivity-explicit)
3. tap "New tab" → **SingleWebViewActivity** `activity:SingleWebViewActivity`
   - trigger `app/src/main/java/org/wikipedia/page/tabs/TabActivity.kt:89`, navigation `app/src/main/java/org/wikipedia/activity/SingleWebViewActivity.kt:230` (startActivity-explicit)

### SuggestedEditsTasksActivity `activity:SuggestedEditsTasksActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:7`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_edit_container → **SuggestedEditsTasksActivity** `activity:SuggestedEditsTasksActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:98`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:19` (startActivity-explicit)

### SuggestionsActivity `activity:SuggestionsActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:12`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)

### TalkTopicsActivity `activity:TalkTopicsActivity`

activity, declared at `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:71`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)

### TopReadArticlesActivity `activity:TopReadArticlesActivity`

activity, declared at `app/src/main/java/org/wikipedia/feed/topread/TopReadArticlesActivity.kt:12`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **TopReadArticlesActivity** `activity:TopReadArticlesActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/topread/TopReadArticlesActivity.kt:28` (startActivity-explicit)

### UserContribListActivity `activity:UserContribListActivity`

activity, declared at `app/src/main/java/org/wikipedia/usercontrib/UserContribListActivity.kt:55`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerContribsContainer → **UserContribListActivity** `activity:UserContribListActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:85`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:491` (startActivity-explicit)

### WatchlistActivity `activity:WatchlistActivity`

activity, declared at `app/src/main/java/org/wikipedia/watchlist/WatchlistActivity.kt:7`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerWatchlistContainer → **WatchlistActivity** `activity:WatchlistActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:61`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:485` (startActivity-explicit)

### YearInReviewOnboardingActivity `activity:YearInReviewOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:43`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. tap "Get started" → **YearInReviewOnboardingActivity** `activity:YearInReviewOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewEntryCard.kt:114`, navigation `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:169` (startActivity-explicit)

### MaterialAlertDialogBuilder in EditorChoiceDialog.kt `dialog:EditorChoiceDialog.kt@68`

dialog, declared at `app/src/main/java/org/wikipedia/edit/EditorChoiceDialog.kt:68`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **MaterialAlertDialogBuilder in EditorChoiceDialog.kt** `dialog:EditorChoiceDialog.kt@68`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:566`, navigation `app/src/main/java/org/wikipedia/edit/EditorChoiceDialog.kt:68` (open-overlay)

### MaterialAlertDialogBuilder in EditSectionActivity `dialog:EditSectionActivity@779`

dialog, declared at `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:779`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **MaterialAlertDialogBuilder in EditSectionActivity** `dialog:EditSectionActivity@779`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:312`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:779` (open-overlay)

### Reverted edit `dialog:PageActivity@882`

dialog, declared at `app/src/main/java/org/wikipedia/page/PageActivity.kt:882`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **Reverted edit** `dialog:PageActivity@882`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:312`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:882` (open-overlay)

### MaterialAlertDialogBuilder in ReadingListBehaviorsUtil `dialog:ReadingListBehaviorsUtil@121`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:121`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. automatically → **MaterialAlertDialogBuilder in ReadingListBehaviorsUtil** `dialog:ReadingListBehaviorsUtil@121`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:281`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:121` (open-overlay)

### Confirm download using mobile data? `dialog:ReadingListBehaviorsUtil@471`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:471`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. tap #menu_save_for_offline → **Confirm download using mobile data?** `dialog:ReadingListBehaviorsUtil@471`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:746`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:471` (open-overlay)

### Turn on reading list sync? `dialog:ReadingListSyncBehaviorDialogs@45`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:45`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. automatically → **Turn on reading list sync?** `dialog:ReadingListSyncBehaviorDialogs@45`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:144`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:45` (open-overlay)

### MaterialAlertDialogBuilder in SurveyDialog `dialog:SurveyDialog@61`

dialog, declared at `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:61`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. automatically → **MaterialAlertDialogBuilder in SurveyDialog** `dialog:SurveyDialog@61`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:219`, navigation `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:61` (open-overlay)

### MaterialAlertDialogBuilder in TabActivity `dialog:TabActivity@95`

dialog, declared at `app/src/main/java/org/wikipedia/page/tabs/TabActivity.kt:95`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **TabActivity** `activity:TabActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:327` (startActivity-explicit)
3. tap "Close all tabs" → **MaterialAlertDialogBuilder in TabActivity** `dialog:TabActivity@95`
   - trigger `app/src/main/java/org/wikipedia/page/tabs/TabActivity.kt:93`, navigation `app/src/main/java/org/wikipedia/page/tabs/TabActivity.kt:95` (open-overlay)

### MaterialAlertDialogBuilder in TextInputDialog.kt `dialog:TextInputDialog.kt@15`

dialog, declared at `app/src/main/java/org/wikipedia/views/TextInputDialog.kt:15`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. tap (unlabelled) → **MaterialAlertDialogBuilder in TextInputDialog.kt** `dialog:TextInputDialog.kt@15`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:381`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:385` (open-overlay)

### PageFragment `fragment:PageFragment`

fragment, declared at `app/src/main/java/org/wikipedia/page/PageFragment.kt:123`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)

### SearchFragment `fragment:SearchFragment`

fragment, declared at `app/src/main/java/org/wikipedia/search/SearchFragment.kt:47`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchActivity** `activity:SearchActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:74` (startActivity-explicit)
3. automatically → **SearchFragment** `fragment:SearchFragment`
   - trigger `app/src/main/java/org/wikipedia/search/SearchActivity.kt:45`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:57` (fragment-embed)

### SettingsFragment `fragment:SettingsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:23`, 3 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)

### WikipediaLanguagesFragment `fragment:WikipediaLanguagesFragment`

fragment, declared at `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesFragment.kt:31`, 3 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap "Add or edit your languages" → **WikipediaLanguagesActivity** `activity:WikipediaLanguagesActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingScreen.kt:356`, navigation `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:25` (startActivity-explicit)
3. automatically → **WikipediaLanguagesFragment** `fragment:WikipediaLanguagesFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:12`, navigation `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:13` (fragment-embed)

### Hide this card `overlay:CommunityModuleContainer@110`

menu, declared at `app/src/main/java/org/wikipedia/feed/CommunityModuleContainer.kt:110`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap "More options" → **Hide this card** `overlay:CommunityModuleContainer@110` (when expanded)
   - trigger `app/src/main/java/org/wikipedia/feed/CommunityModuleContainer.kt:99`, navigation `app/src/main/java/org/wikipedia/feed/CommunityModuleContainer.kt:100` (open-overlay)

### ForYouCardDropdownMenu `overlay:ForYouCardDropdownMenu`

menu, declared at `app/src/main/java/org/wikipedia/feed/ForYouCard.kt:363`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **ForYouCardDropdownMenu** `overlay:ForYouCardDropdownMenu`
   - trigger `app/src/main/java/org/wikipedia/feed/ForYouCard.kt:180`, navigation `app/src/main/java/org/wikipedia/feed/ForYouCard.kt:183` (open-overlay)

### LanguageDropDownMenu `overlay:LanguageDropDownMenu`

menu, declared at `app/src/main/java/org/wikipedia/feed/HomeScreen.kt:336`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **LanguageDropDownMenu** `overlay:LanguageDropDownMenu`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeScreen.kt:347`, navigation `app/src/main/java/org/wikipedia/feed/HomeScreen.kt:326` (open-overlay)

### PageOverflowMenu `overlay:PageOverflowMenu`

menu, declared at `app/src/main/java/org/wikipedia/compose/components/menu/PageOverflowMenu.kt:32`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **PageOverflowMenu** `overlay:PageOverflowMenu`
   - trigger `app/src/main/java/org/wikipedia/feed/CommunityContentTab.kt:171`, navigation `app/src/main/java/org/wikipedia/feed/CommunityContentTab.kt:151` (open-overlay)

### About this experiment `overlay:ReadAloudCardContent@335`

menu, declared at `app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudLeadSectionModule.kt:335`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **About this experiment** `overlay:ReadAloudCardContent@335`
   - trigger `app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudLeadSectionModule.kt:324`, navigation `app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudLeadSectionModule.kt:325` (open-overlay)

### ReadAloudSurveyDialog `overlay:ReadAloudSurveyDialog`

dialog, declared at `app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudSurveyDialog.kt:86`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **ReadAloudSurveyDialog** `overlay:ReadAloudSurveyDialog` (when showReadAloudSurveyDialog)
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:167` (open-overlay)

### ReadingListItemMenu `overlay:ReadingListItemMenu`

menu, declared at `app/src/main/java/org/wikipedia/readinglist/compose/ReadingListRow.kt:161`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. long_press (unlabelled) → **ReadingListItemMenu** `overlay:ReadingListItemMenu` (when menuExpanded)
   - trigger `app/src/main/java/org/wikipedia/readinglist/compose/ReadingListRow.kt:69`, navigation `app/src/main/java/org/wikipedia/readinglist/compose/ReadingListRow.kt:69` (open-overlay)

### Swipe to explore `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/feed/HomeFragment.kt:179`

dialog, declared at `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:179`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. automatically → **Swipe to explore** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/feed/HomeFragment.kt:179`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:174`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:179` (open-overlay)

### HomePreferenceScreen `pager:HomePreferenceScreen`

pager-page, declared at `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:146`, 3 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap (unlabelled) → **PersonalizationActivity** `activity:PersonalizationActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:68`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:71` (startActivity-explicit)
3. swipe (unlabelled) → **HomePreferenceScreen** `pager:HomePreferenceScreen`
   - trigger `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:110`, navigation `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:110` (pager-swipe)

### InterestOnboardingScreen `pager:InterestOnboardingScreen`

pager-page, declared at `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:116`, 3 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap (unlabelled) → **PersonalizationActivity** `activity:PersonalizationActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:68`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:71` (startActivity-explicit)
3. swipe (unlabelled) → **InterestOnboardingScreen** `pager:InterestOnboardingScreen`
   - trigger `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:110`, navigation `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:110` (pager-swipe)

### OnboardingCuriosityScreen `pager:OnboardingCuriosityScreen`

pager-page, declared at `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:113`, 3 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap (unlabelled) → **PersonalizationActivity** `activity:PersonalizationActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:68`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:71` (startActivity-explicit)
3. swipe (unlabelled) → **OnboardingCuriosityScreen** `pager:OnboardingCuriosityScreen`
   - trigger `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:110`, navigation `app/src/main/java/org/wikipedia/feed/personalization/PersonalizationScreen.kt:110` (pager-swipe)

### PopupWindow in NotificationActionsOverflowView `popup:NotificationActionsOverflowView@51`

popup, declared at `app/src/main/java/org/wikipedia/views/NotificationActionsOverflowView.kt:51`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **PopupWindow in NotificationActionsOverflowView** `popup:NotificationActionsOverflowView@51`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:478`, navigation `app/src/main/java/org/wikipedia/views/NotificationActionsOverflowView.kt:51` (open-popup)

### PopupWindow in ReadingListsAllArticlesFilterOverflowView `popup:ReadingListsAllArticlesFilterOverflowView@36`

popup, declared at `app/src/main/java/org/wikipedia/views/ReadingListsAllArticlesFilterOverflowView.kt:36`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. tap #menu_filter_reading_lists_articles → **PopupWindow in ReadingListsAllArticlesFilterOverflowView** `popup:ReadingListsAllArticlesFilterOverflowView@36`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:287`, navigation `app/src/main/java/org/wikipedia/views/ReadingListsAllArticlesFilterOverflowView.kt:36` (open-popup)

### PopupWindow in ReadingListsOverflowView `popup:ReadingListsOverflowView@70`

popup, declared at `app/src/main/java/org/wikipedia/views/ReadingListsOverflowView.kt:70`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. tap #menu_overflow_button → **PopupWindow in ReadingListsOverflowView** `popup:ReadingListsOverflowView@70`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:299`, navigation `app/src/main/java/org/wikipedia/views/ReadingListsOverflowView.kt:70` (open-popup)

### AddToReadingListDialog `sheet:AddToReadingListDialog`

sheet, declared at `app/src/main/java/org/wikipedia/readinglist/AddToReadingListDialog.kt:35`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. tap #menu_add_to_another_list → **AddToReadingListDialog** `sheet:AddToReadingListDialog`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:750`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:809` (open-overlay)

### DonateDialog `sheet:DonateDialog`

sheet, declared at `app/src/main/java/org/wikipedia/donate/DonateDialog.kt:29`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. tap "Last donation in app" → **DonateDialog** `sheet:DonateDialog`
   - trigger `app/src/main/java/org/wikipedia/activitytab/DonationModule.kt:28`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:306` (open-overlay)

### LinkPreviewDialog `sheet:LinkPreviewDialog`

sheet, declared at `app/src/main/java/org/wikipedia/page/linkpreview/LinkPreviewDialog.kt:56`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **LinkPreviewDialog** `sheet:LinkPreviewDialog`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:520`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:521` (open-overlay)

### ReadingChallengeRewardDialog `sheet:ReadingChallengeRewardDialog`

sheet, declared at `app/src/main/java/org/wikipedia/widgets/readingchallenge/ReadingChallengeRewardDialog.kt:48`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. automatically → **ReadingChallengeRewardDialog** `sheet:ReadingChallengeRewardDialog`
   - trigger `app/src/main/java/org/wikipedia/activitytab/ActivityTabFragment.kt:198`, navigation `app/src/main/java/org/wikipedia/activitytab/ActivityTabFragment.kt:207` (open-overlay)

### ReadingListItemActionsDialog `sheet:ReadingListItemActionsDialog`

sheet, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListItemActionsDialog.kt:17`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. long_press (unlabelled) → **ReadingListItemActionsDialog** `sheet:ReadingListItemActionsDialog`
   - trigger `app/src/main/java/org/wikipedia/readinglist/compose/ReadingListPageRow.kt:68`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:517` (open-overlay)

### SaveArticleSheetDialog `sheet:SaveArticleSheetDialog`

sheet, declared at `app/src/main/java/org/wikipedia/readinglist/SaveArticleSheetDialog.kt:34`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **SaveArticleSheetDialog** `sheet:SaveArticleSheetDialog`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:305` (open-overlay)

### SemanticSearchFeedbackDialog `sheet:SemanticSearchFeedbackDialog`

sheet, declared at `app/src/main/java/org/wikipedia/search/semantic/SemanticSearchFeedbackDialog.kt:23`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **SemanticSearchFeedbackDialog** `sheet:SemanticSearchFeedbackDialog`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:312`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:481` (open-overlay)

### SortReadingListsDialog `sheet:SortReadingListsDialog`

sheet, declared at `app/src/main/java/org/wikipedia/readinglist/SortReadingListsDialog.kt:16`, 3 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Saved" → **ReadingListsFragment** `fragment:ReadingListsFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:20` (fragment-embed)
3. tap (unlabelled) → **SortReadingListsDialog** `sheet:SortReadingListsDialog`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:371`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt:374` (open-overlay)

### AboutActivity `activity:AboutActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/AboutActivity.kt:53`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "About the Wikipedia app" → **AboutActivity** `activity:AboutActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:113`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:114` (startActivity-explicit)

### AddLanguagesListActivity `activity:AddLanguagesListActivity`

activity, declared at `app/src/main/java/org/wikipedia/language/addlanguages/AddLanguagesListActivity.kt:20`, 4 step(s) from `activity:MainActivity`

1. automatically → **InitialOnboardingActivity** `activity:InitialOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:91`, navigation `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingActivity.kt:83` (startActivity-explicit)
2. tap "Add or edit your languages" → **WikipediaLanguagesActivity** `activity:WikipediaLanguagesActivity`
   - trigger `app/src/main/java/org/wikipedia/onboarding/InitialOnboardingScreen.kt:356`, navigation `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:25` (startActivity-explicit)
3. automatically → **WikipediaLanguagesFragment** `fragment:WikipediaLanguagesFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:12`, navigation `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesActivity.kt:13` (fragment-embed)
4. tap "Add language" → **AddLanguagesListActivity** `activity:AddLanguagesListActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesFragment.kt:191`, navigation `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesFragment.kt:192` (startActivity-explicit)

### ArchivedTalkPagesActivity `activity:ArchivedTalkPagesActivity`

activity, declared at `app/src/main/java/org/wikipedia/talk/ArchivedTalkPagesActivity.kt:40`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap "Archive" → **ArchivedTalkPagesActivity** `activity:ArchivedTalkPagesActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:303`, navigation `app/src/main/java/org/wikipedia/talk/ArchivedTalkPagesActivity.kt:196` (startActivity-explicit)

### DescriptionEditActivity `activity:DescriptionEditActivity`

activity, declared at `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:21`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)

### DeveloperSettingsActivity `activity:DeveloperSettingsActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:8`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)

### DonationReminderActivity `activity:DonationReminderActivity`

activity, declared at `app/src/main/java/org/wikipedia/donate/donationreminder/DonationReminderActivity.kt:20`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "Donation reminders" → **DonationReminderActivity** `activity:DonationReminderActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:145`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:150` (startActivity-explicit)

### EditHistoryListActivity `activity:EditHistoryListActivity`

activity, declared at `app/src/main/java/org/wikipedia/page/edithistory/EditHistoryListActivity.kt:57`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap "Article edit history" → **EditHistoryListActivity** `activity:EditHistoryListActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:283`, navigation `app/src/main/java/org/wikipedia/page/edithistory/EditHistoryListActivity.kt:531` (startActivity-explicit)

### InsertMediaActivity `activity:InsertMediaActivity`

activity, declared at `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:50`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **InsertMediaActivity** `activity:InsertMediaActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:211`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:385` (startActivity-explicit)

### LangLinksActivity `activity:LangLinksActivity`

activity, declared at `app/src/main/java/org/wikipedia/language/LangLinksActivity.kt:23`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap "Language" → **LangLinksActivity** `activity:LangLinksActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageFragment.kt:1417`, navigation `app/src/main/java/org/wikipedia/language/LangLinksActivity.kt:71` (startActivity-explicit)

### SuggestedEditsImageTagEditActivity `activity:SuggestedEditsImageTagEditActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagEditActivity.kt:22`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap #cta_button → **SuggestedEditsImageTagEditActivity** `activity:SuggestedEditsImageTagEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:196`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagEditActivity.kt:97` (startActivity-explicit)

### TalkReplyActivity `activity:TalkReplyActivity`

activity, declared at `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:55`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap "New topic" → **TalkReplyActivity** `activity:TalkReplyActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:180`, navigation `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:673` (startActivity-explicit)

### TalkTopicActivity `activity:TalkTopicActivity`

activity, declared at `app/src/main/java/org/wikipedia/talk/TalkTopicActivity.kt:49`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap (unlabelled) → **TalkTopicActivity** `activity:TalkTopicActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicHolder.kt:113`, navigation `app/src/main/java/org/wikipedia/talk/TalkTopicHolder.kt:115` (startActivity-explicit)

### TemplatesSearchActivity `activity:TemplatesSearchActivity`

activity, declared at `app/src/main/java/org/wikipedia/edit/templates/TemplatesSearchActivity.kt:40`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. tap (unlabelled) → **TemplatesSearchActivity** `activity:TemplatesSearchActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/SyntaxHighlightViewAdapter.kt:84`, navigation `app/src/main/java/org/wikipedia/edit/templates/TemplatesSearchActivity.kt:227` (startActivity-explicit)

### ThemeFittingRoomActivity `activity:ThemeFittingRoomActivity`

activity, declared at `app/src/main/java/org/wikipedia/theme/ThemeFittingRoomActivity.kt:12`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "App theme" → **ThemeFittingRoomActivity** `activity:ThemeFittingRoomActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:59`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:60` (startActivity-explicit)

### UserContribFilterActivity `activity:UserContribFilterActivity`

activity, declared at `app/src/main/java/org/wikipedia/usercontrib/UserContribFilterActivity.kt:25`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerContribsContainer → **UserContribListActivity** `activity:UserContribListActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:85`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:491` (startActivity-explicit)
4. tap "Filter by" → **UserContribFilterActivity** `activity:UserContribFilterActivity`
   - trigger `app/src/main/java/org/wikipedia/usercontrib/UserContribListActivity.kt:307`, navigation `app/src/main/java/org/wikipedia/usercontrib/UserContribFilterActivity.kt:189` (startActivity-explicit)

### VisualEditorSettingsActivity `activity:VisualEditorSettingsActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/VisualEditorSettingsActivity.kt:25`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "Editing preference" → **VisualEditorSettingsActivity** `activity:VisualEditorSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:66`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:73` (startActivity-explicit)

### YearInReviewActivity `activity:YearInReviewActivity`

activity, declared at `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewActivity.kt:39`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RandomActivity** `activity:RandomActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/random/RandomActivity.kt:115` (startActivity-explicit)
4. tap "Continue without logging in" → **YearInReviewActivity** `activity:YearInReviewActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikipediaAlertDialog.kt:64`, navigation `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewActivity.kt:180` (startActivity-explicit)

### AlertDialog.Builder in CampaignDialog.kt `dialog:CampaignDialog.kt@23`

dialog, declared at `app/src/main/java/org/wikipedia/page/campaign/CampaignDialog.kt:23`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. automatically → **AlertDialog.Builder in CampaignDialog.kt** `dialog:CampaignDialog.kt@23`
   - trigger `app/src/main/java/org/wikipedia/page/PageFragment.kt:705`, navigation `app/src/main/java/org/wikipedia/page/campaign/CampaignDialog.kt:23` (open-overlay)

### Create account with no email address? `dialog:CreateAccountActivity@351`

dialog, declared at `app/src/main/java/org/wikipedia/createaccount/CreateAccountActivity.kt:351`, 4 step(s) from `activity:MainActivity`

1. automatically → **Logged out** `dialog:BaseActivity@337`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:178`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:337` (open-overlay)
2. tap "Log in" → **LoginActivity** `activity:LoginActivity`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:341`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:343` (startActivity-explicit)
3. tap "Join Wikipedia" → **CreateAccountActivity** `activity:CreateAccountActivity`
   - trigger `app/src/main/java/org/wikipedia/login/LoginActivity.kt:189`, navigation `app/src/main/java/org/wikipedia/createaccount/CreateAccountActivity.kt:440` (startActivity-explicit)
4. automatically → **Create account with no email address?** `dialog:CreateAccountActivity@351`
   - trigger `app/src/main/java/org/wikipedia/createaccount/CreateAccountActivity.kt:89`, navigation `app/src/main/java/org/wikipedia/createaccount/CreateAccountActivity.kt:351` (open-overlay)

### MaterialAlertDialogBuilder in EditNoticesDialog.kt `dialog:EditNoticesDialog.kt@28`

dialog, declared at `app/src/main/java/org/wikipedia/views/EditNoticesDialog.kt:28`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **MaterialAlertDialogBuilder in EditNoticesDialog.kt** `dialog:EditNoticesDialog.kt@28`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:237`, navigation `app/src/main/java/org/wikipedia/views/EditNoticesDialog.kt:28` (open-overlay)

### Edit failed! `dialog:EditSectionActivity@416`

dialog, declared at `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:416`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **Edit failed!** `dialog:EditSectionActivity@416`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:272`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:416` (open-overlay)

### Edit conflict `dialog:EditSectionActivity@441`

dialog, declared at `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:441`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **Edit conflict** `dialog:EditSectionActivity@441`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:272`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:441` (open-overlay)

### MaterialAlertDialogBuilder in EditSectionActivity `dialog:EditSectionActivity@684`

dialog, declared at `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:684`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **MaterialAlertDialogBuilder in EditSectionActivity** `dialog:EditSectionActivity@684`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:233`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:684` (open-overlay)

### MaterialAlertDialogBuilder in EditSectionActivity `dialog:EditSectionActivity@798`

dialog, declared at `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:798`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **MaterialAlertDialogBuilder in EditSectionActivity** `dialog:EditSectionActivity@798`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:235`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:798` (open-overlay)

### This page is protected `dialog:GalleryActivity@278`

dialog, declared at `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:278`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **This page is protected** `dialog:GalleryActivity@278`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:278` (open-overlay)

### MaterialAlertDialogBuilder in LogoutPreference `dialog:LogoutPreference@56`

dialog, declared at `app/src/main/java/org/wikipedia/settings/LogoutPreference.kt:56`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap (unlabelled) → **MaterialAlertDialogBuilder in LogoutPreference** `dialog:LogoutPreference@56`
   - trigger `app/src/main/java/org/wikipedia/settings/LogoutPreference.kt:49`, navigation `app/src/main/java/org/wikipedia/settings/LogoutPreference.kt:56` (open-overlay)

### Turn off game notifications? `dialog:OnThisDayGameNotificationManager@46`

dialog, declared at `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameNotificationManager.kt:46`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayGameActivity** `activity:OnThisDayGameActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:214` (startActivity-explicit)
4. tap "Notifications" → **Turn off game notifications?** `dialog:OnThisDayGameNotificationManager@46`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:147`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameNotificationManager.kt:46` (open-overlay)

### Turn on game notifications? `dialog:OnThisDayGameNotificationManager@66`

dialog, declared at `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameNotificationManager.kt:66`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayGameActivity** `activity:OnThisDayGameActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:214` (startActivity-explicit)
4. tap "Notifications" → **Turn on game notifications?** `dialog:OnThisDayGameNotificationManager@66`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:147`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameNotificationManager.kt:66` (open-overlay)

### MaterialAlertDialogBuilder in PageFragment `dialog:PageFragment@1255`

dialog, declared at `app/src/main/java/org/wikipedia/page/PageFragment.kt:1255`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap (unlabelled) → **MaterialAlertDialogBuilder in PageFragment** `dialog:PageFragment@1255`
   - trigger `app/src/main/java/org/wikipedia/edit/EditHandler.kt:65`, navigation `app/src/main/java/org/wikipedia/page/PageFragment.kt:1255` (open-overlay)

### MaterialAlertDialogBuilder in PageIssuesDialog.kt `dialog:PageIssuesDialog.kt@25`

dialog, declared at `app/src/main/java/org/wikipedia/page/issues/PageIssuesDialog.kt:25`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap (unlabelled) → **MaterialAlertDialogBuilder in PageIssuesDialog.kt** `dialog:PageIssuesDialog.kt@25`
   - trigger `app/src/main/java/org/wikipedia/page/PageFragment.kt:893`, navigation `app/src/main/java/org/wikipedia/page/PageFragment.kt:899` (open-overlay)

### Are you sure you want to turn off Year in Review? `dialog:SettingsPreferenceLoader@97`

dialog, declared at `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:97`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "Year In Review" → **Are you sure you want to turn off Year in Review?** `dialog:SettingsPreferenceLoader@97`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:89`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:97` (open-overlay)

### MaterialAlertDialogBuilder in SingleWebViewActivity `dialog:SingleWebViewActivity@132`

dialog, declared at `app/src/main/java/org/wikipedia/activity/SingleWebViewActivity.kt:132`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **TabActivity** `activity:TabActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:327` (startActivity-explicit)
3. tap "New tab" → **SingleWebViewActivity** `activity:SingleWebViewActivity`
   - trigger `app/src/main/java/org/wikipedia/page/tabs/TabActivity.kt:89`, navigation `app/src/main/java/org/wikipedia/activity/SingleWebViewActivity.kt:230` (startActivity-explicit)
4. automatically → **MaterialAlertDialogBuilder in SingleWebViewActivity** `dialog:SingleWebViewActivity@132`
   - trigger `app/src/main/java/org/wikipedia/activity/SingleWebViewActivity.kt:131`, navigation `app/src/main/java/org/wikipedia/activity/SingleWebViewActivity.kt:132` (open-overlay)

### MaterialAlertDialogBuilder in SurveyDialog `dialog:SurveyDialog@110`

dialog, declared at `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:110`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap (unlabelled) → **MaterialAlertDialogBuilder in SurveyDialog** `dialog:SurveyDialog@110`
   - trigger `app/src/main/java/org/wikipedia/page/leadimages/LeadImagesHandler.kt:211`, navigation `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:110` (open-overlay)

### MaterialAlertDialogBuilder in SyncReadingListsListener `dialog:SyncReadingListsListener@234`

dialog, declared at `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:234`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap (unlabelled) → **MaterialAlertDialogBuilder in SyncReadingListsListener** `dialog:SyncReadingListsListener@234`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:228`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:234` (open-overlay)

### Log in to enable sync `dialog:SyncReadingListsListener@242`

dialog, declared at `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:242`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap (unlabelled) → **Log in to enable sync** `dialog:SyncReadingListsListener@242`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:228`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:242` (open-overlay)

### ArticleEditDetailsFragment `fragment:ArticleEditDetailsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:71`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)

### EditPreviewFragment `fragment:EditPreviewFragment`

fragment, declared at `app/src/main/java/org/wikipedia/edit/preview/EditPreviewFragment.kt:45`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **EditPreviewFragment** `fragment:EditPreviewFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:166`, navigation `app/src/main/res/layout/activity_edit_section.xml:74` (fragment-embed)

### EditSummaryFragment `fragment:EditSummaryFragment`

fragment, declared at `app/src/main/java/org/wikipedia/edit/summaries/EditSummaryFragment.kt:47`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **EditSummaryFragment** `fragment:EditSummaryFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:167`, navigation `app/src/main/res/layout/activity_edit_section.xml:85` (fragment-embed)

### FilePageFragment `fragment:FilePageFragment`

fragment, declared at `app/src/main/java/org/wikipedia/commons/FilePageFragment.kt:45`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **FilePageActivity** `activity:FilePageActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:190` (startActivity-explicit)
4. automatically → **FilePageFragment** `fragment:FilePageFragment`
   - trigger `app/src/main/java/org/wikipedia/commons/FilePageActivity.kt:23`, navigation `app/src/main/java/org/wikipedia/commons/FilePageActivity.kt:23` (fragment-embed)

### GalleryItemFragment `fragment:GalleryItemFragment`

fragment, declared at `app/src/main/java/org/wikipedia/gallery/GalleryItemFragment.kt:47`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. automatically → **GalleryItemFragment** `fragment:GalleryItemFragment`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:641`, navigation `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:641` (fragment-embed)

### GamesHubFragment `fragment:GamesHubFragment`

fragment, declared at `app/src/main/java/org/wikipedia/games/GamesHubFragment.kt:28`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_games_hub_container → **GamesHubActivity** `activity:GamesHubActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:67`, navigation `app/src/main/java/org/wikipedia/games/GamesHubActivity.kt:119` (startActivity-explicit)
4. automatically → **GamesHubFragment** `fragment:GamesHubFragment`
   - trigger `app/src/main/java/org/wikipedia/games/GamesHubActivity.kt:114`, navigation `app/src/main/java/org/wikipedia/games/GamesHubActivity.kt:114` (fragment-embed)

### NewsFragment `fragment:NewsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/feed/news/NewsFragment.kt:37`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **NewsActivity** `activity:NewsActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/news/NewsActivity.kt:35` (startActivity-explicit)
4. automatically → **NewsFragment** `fragment:NewsFragment`
   - trigger `app/src/main/java/org/wikipedia/feed/news/NewsActivity.kt:22`, navigation `app/src/main/java/org/wikipedia/feed/news/NewsActivity.kt:23` (fragment-embed)

### NotificationSettingsFragment `fragment:NotificationSettingsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/settings/NotificationSettingsFragment.kt:9`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap "Notification preferences" → **NotificationSettingsActivity** `activity:NotificationSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:191`, navigation `app/src/main/java/org/wikipedia/settings/NotificationSettingsActivity.kt:16` (startActivity-explicit)
4. automatically → **NotificationSettingsFragment** `fragment:NotificationSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/NotificationSettingsActivity.kt:12`, navigation `app/src/main/java/org/wikipedia/settings/NotificationSettingsActivity.kt:12` (fragment-embed)

### OnThisDayFragment `fragment:OnThisDayFragment`

fragment, declared at `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayFragment.kt:39`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayActivity** `activity:OnThisDayActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:26` (startActivity-explicit)
4. automatically → **OnThisDayFragment** `fragment:OnThisDayFragment`
   - trigger `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:14` (fragment-embed)

### OnThisDayGameMainMenuFragment `fragment:OnThisDayGameMainMenuFragment`

fragment, declared at `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameMainMenuFragment.kt:20`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayGameActivity** `activity:OnThisDayGameActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:214` (startActivity-explicit)
4. automatically → **OnThisDayGameMainMenuFragment** `fragment:OnThisDayGameMainMenuFragment`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81` (fragment-transaction)

### PlacesFragment `fragment:PlacesFragment`

fragment, declared at `app/src/main/java/org/wikipedia/places/PlacesFragment.kt:102`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_places_container → **PlacesActivity** `activity:PlacesActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:73`, navigation `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:26` (startActivity-explicit)
4. automatically → **PlacesFragment** `fragment:PlacesFragment`
   - trigger `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:20`, navigation `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:20` (fragment-embed)

### ReadingListFragment `fragment:ReadingListFragment`

fragment, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:86`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **ReadingListActivity** `activity:ReadingListActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:86` (startActivity-explicit)
4. automatically → **ReadingListFragment** `fragment:ReadingListFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:36`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:42` (fragment-embed)

### RecentSearchesFragment `fragment:RecentSearchesFragment`

fragment, declared at `app/src/main/java/org/wikipedia/search/RecentSearchesFragment.kt:33`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchActivity** `activity:SearchActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:74` (startActivity-explicit)
3. automatically → **SearchFragment** `fragment:SearchFragment`
   - trigger `app/src/main/java/org/wikipedia/search/SearchActivity.kt:45`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:57` (fragment-embed)
4. automatically → **RecentSearchesFragment** `fragment:RecentSearchesFragment`
   - trigger `app/src/main/java/org/wikipedia/search/SearchFragment.kt:112`, navigation `app/src/main/res/layout/fragment_search.xml:105` (fragment-embed)

### RecommendedReadingListSourceFragment `fragment:RecommendedReadingListSourceFragment`

fragment, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceFragment.kt:21`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListOnboardingActivity** `activity:RecommendedReadingListOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:25` (startActivity-explicit)
4. automatically → **RecommendedReadingListSourceFragment** `fragment:RecommendedReadingListSourceFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14` (fragment-embed)

### SearchResultsFragment `fragment:SearchResultsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/search/SearchResultsFragment.kt:34`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchActivity** `activity:SearchActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:74` (startActivity-explicit)
3. automatically → **SearchFragment** `fragment:SearchFragment`
   - trigger `app/src/main/java/org/wikipedia/search/SearchActivity.kt:45`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:57` (fragment-embed)
4. automatically → **SearchResultsFragment** `fragment:SearchResultsFragment`
   - trigger `app/src/main/java/org/wikipedia/search/SearchFragment.kt:112`, navigation `app/src/main/res/layout/fragment_search.xml:99` (fragment-embed)

### SuggestedEditsCardsFragment `fragment:SuggestedEditsCardsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:49`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)

### SuggestedEditsTasksFragment `fragment:SuggestedEditsTasksFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksFragment.kt:56`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_edit_container → **SuggestedEditsTasksActivity** `activity:SuggestedEditsTasksActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:98`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:19` (startActivity-explicit)
4. automatically → **SuggestedEditsTasksFragment** `fragment:SuggestedEditsTasksFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14` (fragment-embed)

### TopReadFragment `fragment:TopReadFragment`

fragment, declared at `app/src/main/java/org/wikipedia/feed/topread/TopReadFragment.kt:32`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **TopReadArticlesActivity** `activity:TopReadArticlesActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/topread/TopReadArticlesActivity.kt:28` (startActivity-explicit)
4. automatically → **TopReadFragment** `fragment:TopReadFragment`
   - trigger `app/src/main/java/org/wikipedia/feed/topread/TopReadArticlesActivity.kt:22`, navigation `app/src/main/java/org/wikipedia/feed/topread/TopReadArticlesActivity.kt:22` (fragment-embed)

### WatchlistFragment `fragment:WatchlistFragment`

fragment, declared at `app/src/main/java/org/wikipedia/watchlist/WatchlistFragment.kt:57`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerWatchlistContainer → **WatchlistActivity** `activity:WatchlistActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:61`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:485` (startActivity-explicit)
4. automatically → **WatchlistFragment** `fragment:WatchlistFragment`
   - trigger `app/src/main/java/org/wikipedia/watchlist/WatchlistActivity.kt:9`, navigation `app/src/main/java/org/wikipedia/watchlist/WatchlistActivity.kt:9` (fragment-embed)

### RadioListDialog `overlay:RadioListDialog`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:618`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListSettingsActivity** `activity:RecommendedReadingListSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsActivity.kt:179` (startActivity-explicit)
4. tap "articles" → **RadioListDialog** `overlay:RadioListDialog` (when showDialog)
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:384`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:386` (open-overlay)

### Shake to shuffle `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/random/RandomActivity.kt:73`

dialog, declared at `app/src/main/java/org/wikipedia/random/RandomActivity.kt:73`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RandomActivity** `activity:RandomActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/random/RandomActivity.kt:115` (startActivity-explicit)
4. automatically → **Shake to shuffle** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/random/RandomActivity.kt:73`
   - trigger `app/src/main/java/org/wikipedia/random/RandomActivity.kt:68`, navigation `app/src/main/java/org/wikipedia/random/RandomActivity.kt:73` (open-overlay)

### Turn off Discover? `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:174`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:174`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListSettingsActivity** `activity:RecommendedReadingListSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsActivity.kt:179` (startActivity-explicit)
4. tap "Discover reading list" → **Turn off Discover?** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:174` (when showAlertDialog)
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:444`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:147` (open-overlay)

### Turn off notifications? `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:595`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:595`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListSettingsActivity** `activity:RecommendedReadingListSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsActivity.kt:179` (startActivity-explicit)
4. tap "How Discover is built" → **Turn off notifications?** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:595` (when showAlertDialog)
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:577`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSettingsScreen.kt:579` (open-overlay)

### Your Year in Review is best with an account `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:99`

dialog, declared at `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:99`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. tap "Get started" → **YearInReviewOnboardingActivity** `activity:YearInReviewOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewEntryCard.kt:114`, navigation `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:169` (startActivity-explicit)
4. tap "Explore" → **Your Year in Review is best with an account** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:99`
   - trigger `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:139`, navigation `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:142` (open-overlay)

### YearInReviewTopBar `overlay:YearInReviewTopBar`

menu, declared at `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewScreen.kt:431`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. tap "Get started" → **YearInReviewOnboardingActivity** `activity:YearInReviewOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewEntryCard.kt:114`, navigation `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewOnboardingActivity.kt:169` (startActivity-explicit)
4. tap (unlabelled) → **YearInReviewTopBar** `overlay:YearInReviewTopBar`
   - trigger `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewScreen.kt:474`, navigation `app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewScreen.kt:475` (open-overlay)

### PopupMenu: Edit article description / Edit introduction `popup:EditHandler@42`

menu, declared at `app/src/main/java/org/wikipedia/edit/EditHandler.kt:42`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap (unlabelled) → **PopupMenu: Edit article description / Edit introduction** `popup:EditHandler@42`
   - trigger `app/src/main/java/org/wikipedia/edit/EditHandler.kt:29`, navigation `app/src/main/java/org/wikipedia/edit/EditHandler.kt:42` (open-popup)

### PopupMenu: Add to reading list / Share link / Watch `popup:LinkPreviewDialog@199`

menu, declared at `app/src/main/java/org/wikipedia/page/linkpreview/LinkPreviewDialog.kt:199`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **LinkPreviewDialog** `sheet:LinkPreviewDialog`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:520`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:521` (open-overlay)
4. tap #link_preview_overflow_button → **PopupMenu: Add to reading list / Share link / Watch** `popup:LinkPreviewDialog@199`
   - trigger `app/src/main/java/org/wikipedia/page/linkpreview/LinkPreviewDialog.kt:158`, navigation `app/src/main/java/org/wikipedia/page/linkpreview/LinkPreviewDialog.kt:199` (open-popup)

### PopupWindow in PageActionOverflowView `popup:PageActionOverflowView@59`

popup, declared at `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:59`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap #pageToolbarButtonShowOverflowMenu → **PopupWindow in PageActionOverflowView** `popup:PageActionOverflowView@59`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:265`, navigation `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:59` (open-popup)

### PopupMenu: Subscribe / Mark as read / Share `popup:TalkTopicHolder@140`

menu, declared at `app/src/main/java/org/wikipedia/talk/TalkTopicHolder.kt:140`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap #topicOverflowMenu → **PopupMenu: Subscribe / Mark as read / Share** `popup:TalkTopicHolder@140`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicHolder.kt:55`, navigation `app/src/main/java/org/wikipedia/talk/TalkTopicHolder.kt:140` (open-popup)

### PopupWindow in TalkTopicsSortOverflowView `popup:TalkTopicsSortOverflowView@33`

popup, declared at `app/src/main/java/org/wikipedia/views/TalkTopicsSortOverflowView.kt:33`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap #talkSortButton → **PopupWindow in TalkTopicsSortOverflowView** `popup:TalkTopicsSortOverflowView@33`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:481`, navigation `app/src/main/java/org/wikipedia/views/TalkTopicsSortOverflowView.kt:33` (open-popup)

### CommunityModulesScreen `route:HomeFeedSettingsDestination.CommunityModuleScreen`

compose-route, declared at `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:76`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)
4. automatically → **CommunityModulesScreen** `route:HomeFeedSettingsDestination.CommunityModuleScreen`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:32` (compose-navigate)

### HomeFeedDefaultViewScreen `route:HomeFeedSettingsDestination.DefaultFeedViewScreen`

compose-route, declared at `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:117`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)
4. automatically → **HomeFeedDefaultViewScreen** `route:HomeFeedSettingsDestination.DefaultFeedViewScreen`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:34` (compose-navigate)

### ForYouModulesScreen `route:HomeFeedSettingsDestination.ForYouModuleScreen`

compose-route, declared at `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:82`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)
4. automatically → **ForYouModulesScreen** `route:HomeFeedSettingsDestination.ForYouModuleScreen`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:33` (compose-navigate)

### HomeFeedSettingsScreen `route:HomeFeedSettingsDestination.Root`

compose-route, declared at `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:52`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)
4. automatically → **HomeFeedSettingsScreen** `route:HomeFeedSettingsDestination.Root`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:31` (compose-navigate)

### AppIconDialog `sheet:AppIconDialog`

sheet, declared at `app/src/main/java/org/wikipedia/settings/AppIconDialog.kt:22`, 4 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "App icon" → **AppIconDialog** `sheet:AppIconDialog`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:81`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:82` (open-overlay)

### CategoryDialog `sheet:CategoryDialog`

sheet, declared at `app/src/main/java/org/wikipedia/categories/CategoryDialog.kt:26`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Activity" → **ActivityTabFragment** `fragment:ActivityTabFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:30` (fragment-embed)
3. tap (unlabelled) → **CategoryActivity** `activity:CategoryActivity`
   - trigger `app/src/main/java/org/wikipedia/activitytab/ReadingHistoryModule.kt:444`, navigation `app/src/main/java/org/wikipedia/categories/CategoryActivity.kt:244` (startActivity-explicit)
4. tap "Categories" → **CategoryDialog** `sheet:CategoryDialog`
   - trigger `app/src/main/java/org/wikipedia/categories/CategoryActivity.kt:130`, navigation `app/src/main/java/org/wikipedia/categories/CategoryActivity.kt:131` (open-overlay)

### ReferenceDialog `sheet:ReferenceDialog`

sheet, declared at `app/src/main/java/org/wikipedia/page/references/ReferenceDialog.kt:26`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. automatically → **ReferenceDialog** `sheet:ReferenceDialog`
   - trigger `app/src/main/java/org/wikipedia/page/PageFragment.kt:232`, navigation `app/src/main/java/org/wikipedia/page/PageFragment.kt:819` (open-overlay)

### SemanticSearchInfoDialog `sheet:SemanticSearchInfoDialog`

sheet, declared at `app/src/main/java/org/wikipedia/search/semantic/SemanticSearchInfoDialog.kt:49`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchActivity** `activity:SearchActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:74` (startActivity-explicit)
3. automatically → **SearchFragment** `fragment:SearchFragment`
   - trigger `app/src/main/java/org/wikipedia/search/SearchActivity.kt:45`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:57` (fragment-embed)
4. tap (unlabelled) → **SemanticSearchInfoDialog** `sheet:SemanticSearchInfoDialog`
   - trigger `app/src/main/java/org/wikipedia/search/SearchFragment.kt:260`, navigation `app/src/main/java/org/wikipedia/search/SearchFragment.kt:262` (open-overlay)

### SemanticSearchResultsDialog `sheet:SemanticSearchResultsDialog`

sheet, declared at `app/src/main/java/org/wikipedia/search/semantic/SemanticSearchResultsDialog.kt:28`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchActivity** `activity:SearchActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:74` (startActivity-explicit)
3. automatically → **SearchFragment** `fragment:SearchFragment`
   - trigger `app/src/main/java/org/wikipedia/search/SearchActivity.kt:45`, navigation `app/src/main/java/org/wikipedia/search/SearchActivity.kt:57` (fragment-embed)
4. tap (unlabelled) → **SemanticSearchResultsDialog** `sheet:SemanticSearchResultsDialog`
   - trigger `app/src/main/java/org/wikipedia/search/SearchFragment.kt:254`, navigation `app/src/main/java/org/wikipedia/search/SearchFragment.kt:256` (open-overlay)

### ThemeChooserDialog `sheet:ThemeChooserDialog`

sheet, declared at `app/src/main/java/org/wikipedia/theme/ThemeChooserDialog.kt:37`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. tap "Font and theme" → **ThemeChooserDialog** `sheet:ThemeChooserDialog`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:520`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:522` (open-overlay)

### WatchlistExpiryDialog `sheet:WatchlistExpiryDialog`

sheet, declared at `app/src/main/java/org/wikipedia/watchlist/WatchlistExpiryDialog.kt:53`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. automatically → **WatchlistExpiryDialog** `sheet:WatchlistExpiryDialog`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:213`, navigation `app/src/main/java/org/wikipedia/watchlist/WatchlistViewModel.kt:241` (open-overlay)

### WiktionaryDialog `sheet:WiktionaryDialog`

sheet, declared at `app/src/main/java/org/wikipedia/wiktionary/WiktionaryDialog.kt:17`, 4 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap (unlabelled) → **WiktionaryDialog** `sheet:WiktionaryDialog`
   - trigger `app/src/main/java/org/wikipedia/page/PageFragment.kt:378`, navigation `app/src/main/java/org/wikipedia/page/shareafact/ShareHandler.kt:37` (open-overlay)

### CustomizeToolbarActivity `activity:CustomizeToolbarActivity`

activity, declared at `app/src/main/java/org/wikipedia/page/customize/CustomizeToolbarActivity.kt:7`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap #pageToolbarButtonShowOverflowMenu → **PopupWindow in PageActionOverflowView** `popup:PageActionOverflowView@59`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:265`, navigation `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:59` (open-popup)
5. tap #customizeToolbar → **CustomizeToolbarActivity** `activity:CustomizeToolbarActivity`
   - trigger `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:51`, navigation `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:53` (startActivity-explicit)

### DescriptionEditTutorialActivity `activity:DescriptionEditTutorialActivity`

activity, declared at `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:8`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditTutorialActivity** `activity:DescriptionEditTutorialActivity`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:42`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:23` (startActivity-explicit)

### LicenseActivity `activity:LicenseActivity`

activity, declared at `app/src/main/java/org/wikipedia/settings/LicenseActivity.kt:24`, 5 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "About the Wikipedia app" → **AboutActivity** `activity:AboutActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:113`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:114` (startActivity-explicit)
5. tap "(license)" → **LicenseActivity** `activity:LicenseActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/LicenseLinkText.kt:39`, navigation `app/src/main/java/org/wikipedia/compose/components/LicenseLinkText.kt:43` (startActivity-explicit)

### PlacesFilterActivity `activity:PlacesFilterActivity`

activity, declared at `app/src/main/java/org/wikipedia/places/PlacesFilterActivity.kt:25`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_places_container → **PlacesActivity** `activity:PlacesActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:73`, navigation `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:26` (startActivity-explicit)
4. automatically → **PlacesFragment** `fragment:PlacesFragment`
   - trigger `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:20`, navigation `app/src/main/java/org/wikipedia/places/PlacesActivity.kt:20` (fragment-embed)
5. tap "Filter language" → **PlacesFilterActivity** `activity:PlacesFilterActivity`
   - trigger `app/src/main/java/org/wikipedia/places/PlacesFragment.kt:242`, navigation `app/src/main/java/org/wikipedia/places/PlacesFilterActivity.kt:149` (startActivity-explicit)

### SuggestedEditsImageRecsOnboardingActivity `activity:SuggestedEditsImageRecsOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageRecsOnboardingActivity.kt:12`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsImageRecsOnboardingActivity** `activity:SuggestedEditsImageRecsOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:137`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageRecsOnboardingActivity.kt:31` (startActivity-explicit)

### SuggestedEditsImageTagsOnboardingActivity `activity:SuggestedEditsImageTagsOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsOnboardingActivity.kt:10`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap #cta_button → **SuggestedEditsImageTagEditActivity** `activity:SuggestedEditsImageTagEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:196`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagEditActivity.kt:97` (startActivity-explicit)
5. automatically → **SuggestedEditsImageTagsOnboardingActivity** `activity:SuggestedEditsImageTagsOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagEditActivity.kt:50`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsOnboardingActivity.kt:23` (startActivity-explicit)

### SuggestedEditsRecentEditsActivity `activity:SuggestedEditsRecentEditsActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:11`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_edit_container → **SuggestedEditsTasksActivity** `activity:SuggestedEditsTasksActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:98`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:19` (startActivity-explicit)
4. automatically → **SuggestedEditsTasksFragment** `fragment:SuggestedEditsTasksFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14` (fragment-embed)
5. tap #vandalismPatrolTask → **SuggestedEditsRecentEditsActivity** `activity:SuggestedEditsRecentEditsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksFragment.kt:412`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:41` (startActivity-explicit)

### TalkTemplatesActivity `activity:TalkTemplatesActivity`

activity, declared at `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:12`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap "Warn" → **TalkTemplatesActivity** `activity:TalkTemplatesActivity`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:368`, navigation `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:22` (startActivity-explicit)

### WatchlistFilterActivity `activity:WatchlistFilterActivity`

activity, declared at `app/src/main/java/org/wikipedia/watchlist/WatchlistFilterActivity.kt:24`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerWatchlistContainer → **WatchlistActivity** `activity:WatchlistActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:61`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:485` (startActivity-explicit)
4. automatically → **WatchlistFragment** `fragment:WatchlistFragment`
   - trigger `app/src/main/java/org/wikipedia/watchlist/WatchlistActivity.kt:9`, navigation `app/src/main/java/org/wikipedia/watchlist/WatchlistActivity.kt:9` (fragment-embed)
5. tap "Watchlist filter" → **WatchlistFilterActivity** `activity:WatchlistFilterActivity`
   - trigger `app/src/main/java/org/wikipedia/watchlist/WatchlistFragment.kt:237`, navigation `app/src/main/java/org/wikipedia/watchlist/WatchlistFilterActivity.kt:236` (startActivity-explicit)

### MaterialAlertDialogBuilder in ArticleEditDetailsFragment `dialog:ArticleEditDetailsFragment@618`

dialog, declared at `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:618`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap "Thank" → **MaterialAlertDialogBuilder in ArticleEditDetailsFragment** `dialog:ArticleEditDetailsFragment@618`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:322`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:618` (open-overlay)

### CustomDatePicker `dialog:CustomDatePicker`

dialog, declared at `app/src/main/java/org/wikipedia/views/CustomDatePicker.kt:22`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayActivity** `activity:OnThisDayActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:26` (startActivity-explicit)
4. automatically → **OnThisDayFragment** `fragment:OnThisDayFragment`
   - trigger `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:14` (fragment-embed)
5. tap "Open date picker" → **CustomDatePicker** `dialog:CustomDatePicker`
   - trigger `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayFragment.kt:66`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayFragment.kt:171` (open-overlay)

### MaterialAlertDialogBuilder in EditLinkHandler `dialog:EditLinkHandler@215`

dialog, declared at `app/src/main/java/org/wikipedia/edit/preview/EditPreviewFragment.kt:215`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **EditPreviewFragment** `fragment:EditPreviewFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:166`, navigation `app/src/main/res/layout/activity_edit_section.xml:74` (fragment-embed)
5. tap (unlabelled) → **MaterialAlertDialogBuilder in EditLinkHandler** `dialog:EditLinkHandler@215`
   - trigger `app/src/main/java/org/wikipedia/edit/preview/EditPreviewFragment.kt:182`, navigation `app/src/main/java/org/wikipedia/edit/preview/EditPreviewFragment.kt:215` (open-overlay)

### Log in to subscribe to topics `dialog:HeaderViewHolder@327`

dialog, declared at `app/src/main/java/org/wikipedia/talk/TalkTopicActivity.kt:327`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap (unlabelled) → **TalkTopicActivity** `activity:TalkTopicActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicHolder.kt:113`, navigation `app/src/main/java/org/wikipedia/talk/TalkTopicHolder.kt:115` (startActivity-explicit)
5. tap (unlabelled) → **Log in to subscribe to topics** `dialog:HeaderViewHolder@327`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicActivity.kt:323`, navigation `app/src/main/java/org/wikipedia/talk/TalkTopicActivity.kt:327` (open-overlay)

### Article appears in multiple lists `dialog:ReadingListBehaviorsUtil@384`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:384`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **ReadingListActivity** `activity:ReadingListActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:86` (startActivity-explicit)
4. automatically → **ReadingListFragment** `fragment:ReadingListFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:36`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:42` (fragment-embed)
5. tap (unlabelled) → **Article appears in multiple lists** `dialog:ReadingListBehaviorsUtil@384`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:735`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:384` (open-overlay)

### MaterialAlertDialogBuilder in ReadingListFragment `dialog:ReadingListFragment@664`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:664`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **ReadingListActivity** `activity:ReadingListActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:86` (startActivity-explicit)
4. automatically → **ReadingListFragment** `fragment:ReadingListFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:36`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:42` (fragment-embed)
5. automatically → **MaterialAlertDialogBuilder in ReadingListFragment** `dialog:ReadingListFragment@664`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:132`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:664` (open-overlay)

### Turn off notifications? `dialog:ReadingListFragment@796`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:796`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **ReadingListActivity** `activity:ReadingListActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:86` (startActivity-explicit)
4. automatically → **ReadingListFragment** `fragment:ReadingListFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:36`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:42` (fragment-embed)
5. tap (unlabelled) → **Turn off notifications?** `dialog:ReadingListFragment@796`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:1024`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:796` (open-overlay)

### Adjust how Discover is built? `dialog:RecommendedReadingListSourceFragment@60`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceFragment.kt:60`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListOnboardingActivity** `activity:RecommendedReadingListOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:25` (startActivity-explicit)
4. automatically → **RecommendedReadingListSourceFragment** `fragment:RecommendedReadingListSourceFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14` (fragment-embed)
5. tap "Let me choose based on my interests" → **Adjust how Discover is built?** `dialog:RecommendedReadingListSourceFragment@60`
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceScreen.kt:199`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceFragment.kt:60` (open-overlay)

### MaterialAlertDialogBuilder in SurveyDialog `dialog:SurveyDialog@169`

dialog, declared at `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:169`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap (unlabelled) → **MaterialAlertDialogBuilder in SurveyDialog** `dialog:SurveyDialog@169`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:413`, navigation `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:169` (open-overlay)

### MaterialAlertDialogBuilder in TalkReplyActivity `dialog:TalkReplyActivity@537`

dialog, declared at `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:537`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap "New topic" → **TalkReplyActivity** `activity:TalkReplyActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:180`, navigation `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:673` (startActivity-explicit)
5. automatically → **MaterialAlertDialogBuilder in TalkReplyActivity** `dialog:TalkReplyActivity@537`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:199`, navigation `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:537` (open-overlay)

### Are you sure you want to exit? `dialog:TalkReplyActivity@581`

dialog, declared at `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:581`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap "New topic" → **TalkReplyActivity** `activity:TalkReplyActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:180`, navigation `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:673` (startActivity-explicit)
5. back (unlabelled) → **Are you sure you want to exit?** `dialog:TalkReplyActivity@581`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:570`, navigation `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:581` (open-overlay)

### MaterialAlertDialogBuilder in TalkTemplatesTextInputDialog.kt `dialog:TalkTemplatesTextInputDialog.kt@19`

dialog, declared at `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesTextInputDialog.kt:19`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap "New topic" → **TalkReplyActivity** `activity:TalkReplyActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:180`, navigation `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:673` (startActivity-explicit)
5. tap #replyNextButton → **MaterialAlertDialogBuilder in TalkTemplatesTextInputDialog.kt** `dialog:TalkTemplatesTextInputDialog.kt@19`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkReplyActivity.kt:141`, navigation `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesTextInputDialog.kt:19` (open-overlay)

### UserInformationDialog `dialog:UserInformationDialog`

dialog, declared at `app/src/main/java/org/wikipedia/usercontrib/UserInformationDialog.kt:27`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap #menu_user_information → **UserInformationDialog** `dialog:UserInformationDialog`
   - trigger `app/src/main/java/org/wikipedia/talk/UserTalkPopupHelper.kt:118`, navigation `app/src/main/java/org/wikipedia/talk/UserTalkPopupHelper.kt:120` (open-overlay)

### MaterialAlertDialogBuilder in UserTalkPopupHelper `dialog:UserTalkPopupHelper@73`

dialog, declared at `app/src/main/java/org/wikipedia/talk/UserTalkPopupHelper.kt:73`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerWatchlistContainer → **WatchlistActivity** `activity:WatchlistActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:61`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:485` (startActivity-explicit)
4. automatically → **WatchlistFragment** `fragment:WatchlistFragment`
   - trigger `app/src/main/java/org/wikipedia/watchlist/WatchlistActivity.kt:9`, navigation `app/src/main/java/org/wikipedia/watchlist/WatchlistActivity.kt:9` (fragment-embed)
5. tap #menu_user_thank → **MaterialAlertDialogBuilder in UserTalkPopupHelper** `dialog:UserTalkPopupHelper@73`
   - trigger `app/src/main/java/org/wikipedia/talk/UserTalkPopupHelper.kt:126`, navigation `app/src/main/java/org/wikipedia/talk/UserTalkPopupHelper.kt:73` (open-overlay)

### DescriptionEditFragment `fragment:DescriptionEditFragment`

fragment, declared at `app/src/main/java/org/wikipedia/descriptions/DescriptionEditFragment.kt:51`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditFragment** `fragment:DescriptionEditFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47` (fragment-embed)

### DeveloperSettingsFragment `fragment:DeveloperSettingsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsFragment.kt:20`, 5 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)

### InsertMediaAdvancedSettingsFragment `fragment:InsertMediaAdvancedSettingsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaAdvancedSettingsFragment.kt:15`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **InsertMediaActivity** `activity:InsertMediaActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:211`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:385` (startActivity-explicit)
5. automatically → **InsertMediaAdvancedSettingsFragment** `fragment:InsertMediaAdvancedSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:102`, navigation `app/src/main/res/layout/activity_insert_media.xml:182` (fragment-embed)

### InsertMediaSettingsFragment `fragment:InsertMediaSettingsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaSettingsFragment.kt:33`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **InsertMediaActivity** `activity:InsertMediaActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:211`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:385` (startActivity-explicit)
5. automatically → **InsertMediaSettingsFragment** `fragment:InsertMediaSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:101`, navigation `app/src/main/res/layout/activity_insert_media.xml:169` (fragment-embed)

### InsertTemplateFragment `fragment:InsertTemplateFragment`

fragment, declared at `app/src/main/java/org/wikipedia/edit/templates/InsertTemplateFragment.kt:23`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. tap (unlabelled) → **TemplatesSearchActivity** `activity:TemplatesSearchActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/SyntaxHighlightViewAdapter.kt:84`, navigation `app/src/main/java/org/wikipedia/edit/templates/TemplatesSearchActivity.kt:227` (startActivity-explicit)
5. automatically → **InsertTemplateFragment** `fragment:InsertTemplateFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/templates/TemplatesSearchActivity.kt:79`, navigation `app/src/main/res/layout/activity_templates_search.xml:93` (fragment-embed)

### OnThisDayGamePlayFragment `fragment:OnThisDayGamePlayFragment`

fragment, declared at `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGamePlayFragment.kt:44`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayGameActivity** `activity:OnThisDayGameActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:214` (startActivity-explicit)
4. automatically → **OnThisDayGameMainMenuFragment** `fragment:OnThisDayGameMainMenuFragment`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81` (fragment-transaction)
5. tap "Play" → **OnThisDayGamePlayFragment** `fragment:OnThisDayGamePlayFragment`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameMainMenuFragment.kt:86`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameMainMenuFragment.kt:89` (fragment-transaction)

### OnThisDayGameResultFragment `fragment:OnThisDayGameResultFragment`

fragment, declared at `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameResultFragment.kt:69`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayGameActivity** `activity:OnThisDayGameActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:214` (startActivity-explicit)
4. automatically → **OnThisDayGameMainMenuFragment** `fragment:OnThisDayGameMainMenuFragment`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81` (fragment-transaction)
5. tap "Play" → **OnThisDayGameResultFragment** `fragment:OnThisDayGameResultFragment`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameMainMenuFragment.kt:123`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameMainMenuFragment.kt:143` (fragment-transaction)

### RecommendedReadingListInterestsFragment `fragment:RecommendedReadingListInterestsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListInterestsFragment.kt:88`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListOnboardingActivity** `activity:RecommendedReadingListOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:25` (startActivity-explicit)
4. automatically → **RecommendedReadingListSourceFragment** `fragment:RecommendedReadingListSourceFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14` (fragment-embed)
5. tap "Let me choose based on my interests" → **RecommendedReadingListInterestsFragment** `fragment:RecommendedReadingListInterestsFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceScreen.kt:199`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceFragment.kt:74` (fragment-transaction)

### SuggestedEditsCardsItemFragment `fragment:SuggestedEditsCardsItemFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsItemFragment.kt:28`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsCardsItemFragment** `fragment:SuggestedEditsCardsItemFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:382`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:394` (fragment-embed)

### SuggestedEditsImageRecsFragment `fragment:SuggestedEditsImageRecsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageRecsFragment.kt:61`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsImageRecsFragment** `fragment:SuggestedEditsImageRecsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:382`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:391` (fragment-embed)

### SuggestedEditsImageTagsFragment `fragment:SuggestedEditsImageTagsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsFragment.kt:54`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsImageTagsFragment** `fragment:SuggestedEditsImageTagsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:388`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:388` (fragment-embed)

### SuggestedEditsVandalismPatrolFragment `fragment:SuggestedEditsVandalismPatrolFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsVandalismPatrolFragment.kt:14`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsVandalismPatrolFragment** `fragment:SuggestedEditsVandalismPatrolFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:385`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:385` (fragment-embed)

### ThemeFittingRoomFragment `fragment:ThemeFittingRoomFragment`

fragment, declared at `app/src/main/java/org/wikipedia/theme/ThemeFittingRoomFragment.kt:22`, 5 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "App theme" → **ThemeFittingRoomActivity** `activity:ThemeFittingRoomActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:59`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:60` (startActivity-explicit)
5. automatically → **ThemeFittingRoomFragment** `fragment:ThemeFittingRoomFragment`
   - trigger `app/src/main/java/org/wikipedia/theme/ThemeFittingRoomActivity.kt:28`, navigation `app/src/main/java/org/wikipedia/theme/ThemeFittingRoomActivity.kt:28` (fragment-embed)

### DropdownMenu in DonationReminderAppBar `overlay:DonationReminderAppBar@285`

menu, declared at `app/src/main/java/org/wikipedia/donate/donationreminder/DonationReminderScreen.kt:285`, 5 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap "Donation reminders" → **DonationReminderActivity** `activity:DonationReminderActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:145`, navigation `app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt:150` (startActivity-explicit)
5. tap [icon ic_more_vert_white_24dp] → **DropdownMenu in DonationReminderAppBar** `overlay:DonationReminderAppBar@285` (when expanded)
   - trigger `app/src/main/java/org/wikipedia/donate/donationreminder/DonationReminderScreen.kt:280`, navigation `app/src/main/java/org/wikipedia/donate/donationreminder/DonationReminderScreen.kt:280` (open-overlay)

### Your Community feed will be empty `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/settings/homefeed/CommunityModulesScreen.kt:87`

dialog, declared at `app/src/main/java/org/wikipedia/settings/homefeed/CommunityModulesScreen.kt:87`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)
4. automatically → **CommunityModulesScreen** `route:HomeFeedSettingsDestination.CommunityModuleScreen`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:32` (compose-navigate)
5. tap "Community" → **Your Community feed will be empty** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/settings/homefeed/CommunityModulesScreen.kt:87` (when showAllOffDialog)
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/CommunityModulesScreen.kt:66`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/CommunityModulesScreen.kt:78` (open-overlay)

### Your "For you" feed will be empty `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/settings/homefeed/ForYouModulesScreen.kt:111`

dialog, declared at `app/src/main/java/org/wikipedia/settings/homefeed/ForYouModulesScreen.kt:111`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)
4. automatically → **ForYouModulesScreen** `route:HomeFeedSettingsDestination.ForYouModuleScreen`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:33` (compose-navigate)
5. tap "For you" → **Your "For you" feed will be empty** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/settings/homefeed/ForYouModulesScreen.kt:111` (when showAllOffDialog)
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/ForYouModulesScreen.kt:85`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/ForYouModulesScreen.kt:97` (open-overlay)

### PopupMenu: Rollback / Undo `popup:ArticleEditDetailsFragment@336`

menu, declared at `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:336`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap "Undo" → **PopupMenu: Rollback / Undo** `popup:ArticleEditDetailsFragment@336`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:327`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:336` (open-popup)

### PopupWindow in EditHistoryFilterOverflowView `popup:EditHistoryFilterOverflowView@36`

popup, declared at `app/src/main/java/org/wikipedia/views/EditHistoryFilterOverflowView.kt:36`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #mainDrawerTalkContainer → **TalkTopicsActivity** `activity:TalkTopicsActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:55`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:473` (startActivity-explicit)
4. tap "Article edit history" → **EditHistoryListActivity** `activity:EditHistoryListActivity`
   - trigger `app/src/main/java/org/wikipedia/talk/TalkTopicsActivity.kt:283`, navigation `app/src/main/java/org/wikipedia/page/edithistory/EditHistoryListActivity.kt:531` (startActivity-explicit)
5. tap (unlabelled) → **PopupWindow in EditHistoryFilterOverflowView** `popup:EditHistoryFilterOverflowView@36`
   - trigger `app/src/main/java/org/wikipedia/page/edithistory/EditHistoryListActivity.kt:473`, navigation `app/src/main/java/org/wikipedia/views/EditHistoryFilterOverflowView.kt:36` (open-popup)

### PopupMenu in LongPressMenu `popup:LongPressMenu@52`

menu, declared at `app/src/main/java/org/wikipedia/readinglist/LongPressMenu.kt:52`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayActivity** `activity:OnThisDayActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:26` (startActivity-explicit)
4. automatically → **OnThisDayFragment** `fragment:OnThisDayFragment`
   - trigger `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayActivity.kt:14` (fragment-embed)
5. long_press (unlabelled) → **PopupMenu in LongPressMenu** `popup:LongPressMenu@52`
   - trigger `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayPagesViewHolder.kt:39`, navigation `app/src/main/java/org/wikipedia/feed/onthisday/OnThisDayPagesViewHolder.kt:88` (open-popup)

### FeedConfigurationScreen `route:HomeFeedSettingsDestination.FeedConfiguration`

compose-route, declared at `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:92`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap "Home" → **HomeFragment** `fragment:HomeFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/navtab/NavTab.kt:15` (fragment-embed)
3. tap (unlabelled) → **HomeFeedSettingsActivity** `activity:HomeFeedSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:415`, navigation `app/src/main/java/org/wikipedia/feed/HomeFragment.kt:424` (startActivity-explicit)
4. automatically → **HomeFeedSettingsScreen** `route:HomeFeedSettingsDestination.Root`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:31` (compose-navigate)
5. tap "What's driving your feed" → **FeedConfigurationScreen** `route:HomeFeedSettingsDestination.FeedConfiguration`
   - trigger `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsScreen.kt:74`, navigation `app/src/main/java/org/wikipedia/settings/homefeed/HomeFeedSettingsNavHost.kt:67` (compose-navigate)

### ImagePreviewDialog `sheet:ImagePreviewDialog`

sheet, declared at `app/src/main/java/org/wikipedia/commons/ImagePreviewDialog.kt:25`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. tap (unlabelled) → **ImagePreviewDialog** `sheet:ImagePreviewDialog`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:54`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:60` (open-overlay)

### MoveToReadingListDialog `sheet:MoveToReadingListDialog`

sheet, declared at `app/src/main/java/org/wikipedia/readinglist/MoveToReadingListDialog.kt:24`, 5 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **ReadingListActivity** `activity:ReadingListActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:86` (startActivity-explicit)
4. automatically → **ReadingListFragment** `fragment:ReadingListFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:36`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListActivity.kt:42` (fragment-embed)
5. tap #menu_move_to_another_list → **MoveToReadingListDialog** `sheet:MoveToReadingListDialog`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:1207`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListFragment.kt:721` (open-overlay)

### DescriptionEditSuccessActivity `activity:DescriptionEditSuccessActivity`

activity, declared at `app/src/main/java/org/wikipedia/descriptions/DescriptionEditSuccessActivity.kt:9`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditFragment** `fragment:DescriptionEditFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47` (fragment-embed)
6. automatically → **DescriptionEditSuccessActivity** `activity:DescriptionEditSuccessActivity`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditFragment.kt:94`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditFragment.kt:95` (startActivity-explicit)

### SuggestedEditsRecentEditsOnboardingActivity `activity:SuggestedEditsRecentEditsOnboardingActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsOnboardingActivity.kt:12`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_edit_container → **SuggestedEditsTasksActivity** `activity:SuggestedEditsTasksActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:98`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:19` (startActivity-explicit)
4. automatically → **SuggestedEditsTasksFragment** `fragment:SuggestedEditsTasksFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14` (fragment-embed)
5. tap #vandalismPatrolTask → **SuggestedEditsRecentEditsActivity** `activity:SuggestedEditsRecentEditsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksFragment.kt:412`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:41` (startActivity-explicit)
6. automatically → **SuggestedEditsRecentEditsOnboardingActivity** `activity:SuggestedEditsRecentEditsOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:15`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsOnboardingActivity.kt:37` (startActivity-explicit)

### MaterialAlertDialogBuilder in ArticleEditDetailsFragment `dialog:ArticleEditDetailsFragment@663`

dialog, declared at `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:663`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap "Undo" → **PopupMenu: Rollback / Undo** `popup:ArticleEditDetailsFragment@336`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:327`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:336` (open-popup)
6. tap "Undo" → **MaterialAlertDialogBuilder in ArticleEditDetailsFragment** `dialog:ArticleEditDetailsFragment@663`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:327`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:663` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@141`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:141`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@141`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:135`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:141` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@152`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:152`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@152`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:150`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:152` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@158`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:158`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@158`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:150`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:158` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@172`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:172`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@172`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:170`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:172` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@179`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:179`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@179`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:170`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:179` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@403`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:403`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@403`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:107`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:403` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@427`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:427`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@427`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:100`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:427` (open-overlay)

### MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader `dialog:DeveloperSettingsPreferenceLoader@453`

dialog, declared at `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:453`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in DeveloperSettingsPreferenceLoader** `dialog:DeveloperSettingsPreferenceLoader@453`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:128`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:453` (open-overlay)

### MaterialAlertDialogBuilder in NotificationsExperimentTimePickerDialog.kt `dialog:NotificationsExperimentTimePickerDialog.kt@43`

dialog, declared at `app/src/main/java/org/wikipedia/notifications/experiment/NotificationsExperimentTimePickerDialog.kt:43`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in NotificationsExperimentTimePickerDialog.kt** `dialog:NotificationsExperimentTimePickerDialog.kt@43`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:333`, navigation `app/src/main/java/org/wikipedia/notifications/experiment/NotificationsExperimentTimePickerDialog.kt:45` (open-overlay)

### MaterialAlertDialogBuilder in SuggestedArticleDescriptionsDialog.kt `dialog:SuggestedArticleDescriptionsDialog.kt@18`

dialog, declared at `app/src/main/java/org/wikipedia/views/SuggestedArticleDescriptionsDialog.kt:18`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditFragment** `fragment:DescriptionEditFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in SuggestedArticleDescriptionsDialog.kt** `dialog:SuggestedArticleDescriptionsDialog.kt@18`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditView.kt:462`, navigation `app/src/main/java/org/wikipedia/views/SuggestedArticleDescriptionsDialog.kt:18` (open-overlay)

### SuggestedEditsImageRecsDialog `dialog:SuggestedEditsImageRecsDialog`

dialog, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageRecsDialog.kt:16`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsImageRecsFragment** `fragment:SuggestedEditsImageRecsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:382`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:391` (fragment-embed)
6. tap "No" → **SuggestedEditsImageRecsDialog** `dialog:SuggestedEditsImageRecsDialog`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageRecsFragment.kt:142`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageRecsFragment.kt:145` (open-overlay)

### SuggestedEditsImageTagDialog `dialog:SuggestedEditsImageTagDialog`

dialog, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagDialog.kt:39`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsImageTagsFragment** `fragment:SuggestedEditsImageTagsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:388`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:388` (fragment-embed)
6. tap [icon ic_chip_add_24px] → **SuggestedEditsImageTagDialog** `dialog:SuggestedEditsImageTagDialog`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsFragment.kt:301`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsFragment.kt:307` (open-overlay)

### Are you sure you want to exit? `dialog:SuggestedEditsImageTagsFragment@291`

dialog, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsFragment.kt:291`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap "Get started" → **SuggestionsActivity** `activity:SuggestionsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:64`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsSnackbars.kt:65` (startActivity-explicit)
4. automatically → **SuggestedEditsCardsFragment** `fragment:SuggestedEditsCardsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:26`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestionsActivity.kt:27` (fragment-embed)
5. automatically → **SuggestedEditsImageTagsFragment** `fragment:SuggestedEditsImageTagsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:388`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsCardsFragment.kt:388` (fragment-embed)
6. back (unlabelled) → **Are you sure you want to exit?** `dialog:SuggestedEditsImageTagsFragment@291`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsFragment.kt:287`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsImageTagsFragment.kt:291` (open-overlay)

### How can we improve the feature? `dialog:SurveyDialog@179`

dialog, declared at `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:179`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap (unlabelled) → **MaterialAlertDialogBuilder in SurveyDialog** `dialog:SurveyDialog@169`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:413`, navigation `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:169` (open-overlay)
6. tap (unlabelled) → **How can we improve the feature?** `dialog:SurveyDialog@179`
   - trigger `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:164`, navigation `app/src/main/java/org/wikipedia/views/SurveyDialog.kt:179` (open-overlay)

### MaterialAlertDialogBuilder in UndoEditDialog.kt `dialog:UndoEditDialog.kt@18`

dialog, declared at `app/src/main/java/org/wikipedia/diff/UndoEditDialog.kt:18`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap "Undo" → **PopupMenu: Rollback / Undo** `popup:ArticleEditDetailsFragment@336`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:327`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:336` (open-popup)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in UndoEditDialog.kt** `dialog:UndoEditDialog.kt@18`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/diff/UndoEditDialog.kt:18` (open-overlay)

### CustomizeToolbarFragment `fragment:CustomizeToolbarFragment`

fragment, declared at `app/src/main/java/org/wikipedia/page/customize/CustomizeToolbarFragment.kt:20`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. automatically → **PageFragment** `fragment:PageFragment`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:201`, navigation `app/src/main/res/layout/activity_page.xml:19` (fragment-embed)
4. tap #pageToolbarButtonShowOverflowMenu → **PopupWindow in PageActionOverflowView** `popup:PageActionOverflowView@59`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:265`, navigation `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:59` (open-popup)
5. tap #customizeToolbar → **CustomizeToolbarActivity** `activity:CustomizeToolbarActivity`
   - trigger `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:51`, navigation `app/src/main/java/org/wikipedia/views/PageActionOverflowView.kt:53` (startActivity-explicit)
6. automatically → **CustomizeToolbarFragment** `fragment:CustomizeToolbarFragment`
   - trigger `app/src/main/java/org/wikipedia/page/customize/CustomizeToolbarActivity.kt:9`, navigation `app/src/main/java/org/wikipedia/page/customize/CustomizeToolbarActivity.kt:9` (fragment-embed)

### DescriptionEditTutorialFragment `fragment:DescriptionEditTutorialFragment`

fragment, declared at `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialFragment.kt:15`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditTutorialActivity** `activity:DescriptionEditTutorialActivity`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:42`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:23` (startActivity-explicit)
6. automatically → **DescriptionEditTutorialFragment** `fragment:DescriptionEditTutorialFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:17`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:17` (fragment-embed)

### SuggestedEditsRecentEditsFragment `fragment:SuggestedEditsRecentEditsFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsFragment.kt:60`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_edit_container → **SuggestedEditsTasksActivity** `activity:SuggestedEditsTasksActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:98`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:19` (startActivity-explicit)
4. automatically → **SuggestedEditsTasksFragment** `fragment:SuggestedEditsTasksFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14` (fragment-embed)
5. tap #vandalismPatrolTask → **SuggestedEditsRecentEditsActivity** `activity:SuggestedEditsRecentEditsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksFragment.kt:412`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:41` (startActivity-explicit)
6. automatically → **SuggestedEditsRecentEditsFragment** `fragment:SuggestedEditsRecentEditsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:25` (fragment-embed)

### TalkTemplatesFragment `fragment:TalkTemplatesFragment`

fragment, declared at `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesFragment.kt:51`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap "Warn" → **TalkTemplatesActivity** `activity:TalkTemplatesActivity`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:368`, navigation `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:22` (startActivity-explicit)
6. automatically → **TalkTemplatesFragment** `fragment:TalkTemplatesFragment`
   - trigger `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:14` (fragment-embed)

### Are you sure you want to randomize your selection? `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListInterestsFragment.kt:200`

dialog, declared at `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListInterestsFragment.kt:200`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **RecommendedReadingListOnboardingActivity** `activity:RecommendedReadingListOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:25` (startActivity-explicit)
4. automatically → **RecommendedReadingListSourceFragment** `fragment:RecommendedReadingListSourceFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListOnboardingActivity.kt:14` (fragment-embed)
5. tap "Let me choose based on my interests" → **RecommendedReadingListInterestsFragment** `fragment:RecommendedReadingListInterestsFragment`
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceScreen.kt:199`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListSourceFragment.kt:74` (fragment-transaction)
6. tap "Randomly select" → **Are you sure you want to randomize your selection?** `overlay:WikipediaAlertDialog@app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListInterestsFragment.kt:200` (when showRandomizeDialog)
   - trigger `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListInterestsFragment.kt:393`, navigation `app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListInterestsFragment.kt:308` (open-overlay)

### InsertMediaImagePositionDialog `sheet:InsertMediaImagePositionDialog`

sheet, declared at `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaImagePositionDialog.kt:14`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **InsertMediaActivity** `activity:InsertMediaActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:211`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:385` (startActivity-explicit)
5. automatically → **InsertMediaAdvancedSettingsFragment** `fragment:InsertMediaAdvancedSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:102`, navigation `app/src/main/res/layout/activity_insert_media.xml:182` (fragment-embed)
6. tap "Right" → **InsertMediaImagePositionDialog** `sheet:InsertMediaImagePositionDialog`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaAdvancedSettingsFragment.kt:29`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaAdvancedSettingsFragment.kt:30` (open-overlay)

### InsertMediaImageSizeDialog `sheet:InsertMediaImageSizeDialog`

sheet, declared at `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaImageSizeDialog.kt:12`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **InsertMediaActivity** `activity:InsertMediaActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:211`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:385` (startActivity-explicit)
5. automatically → **InsertMediaAdvancedSettingsFragment** `fragment:InsertMediaAdvancedSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:102`, navigation `app/src/main/res/layout/activity_insert_media.xml:182` (fragment-embed)
6. tap "Custom" → **InsertMediaImageSizeDialog** `sheet:InsertMediaImageSizeDialog`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaAdvancedSettingsFragment.kt:37`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaAdvancedSettingsFragment.kt:38` (open-overlay)

### InsertMediaImageTypeDialog `sheet:InsertMediaImageTypeDialog`

sheet, declared at `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaImageTypeDialog.kt:14`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "visual" → **EditSectionActivity** `activity:EditSectionActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:898` (startActivity-explicit)
4. automatically → **InsertMediaActivity** `activity:InsertMediaActivity`
   - trigger `app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt:211`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:385` (startActivity-explicit)
5. automatically → **InsertMediaAdvancedSettingsFragment** `fragment:InsertMediaAdvancedSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaActivity.kt:102`, navigation `app/src/main/res/layout/activity_insert_media.xml:182` (fragment-embed)
6. tap "Thumbnail" → **InsertMediaImageTypeDialog** `sheet:InsertMediaImageTypeDialog`
   - trigger `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaAdvancedSettingsFragment.kt:33`, navigation `app/src/main/java/org/wikipedia/edit/insertmedia/InsertMediaAdvancedSettingsFragment.kt:34` (open-overlay)

### OnThisDayGameArticleBottomSheet `sheet:OnThisDayGameArticleBottomSheet`

sheet, declared at `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameArticleBottomSheet.kt:41`, 6 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **SearchWidgetInstallDialog** `sheet:SearchWidgetInstallDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:571` (open-overlay)
3. tap "Your feed is empty" → **OnThisDayGameActivity** `activity:OnThisDayGameActivity`
   - trigger `app/src/main/java/org/wikipedia/compose/components/WikiButtons.kt:38`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:214` (startActivity-explicit)
4. automatically → **OnThisDayGameMainMenuFragment** `fragment:OnThisDayGameMainMenuFragment`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameActivity.kt:81` (fragment-transaction)
5. tap "Play" → **OnThisDayGameResultFragment** `fragment:OnThisDayGameResultFragment`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameMainMenuFragment.kt:123`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameMainMenuFragment.kt:143` (fragment-transaction)
6. tap (unlabelled) → **OnThisDayGameArticleBottomSheet** `sheet:OnThisDayGameArticleBottomSheet`
   - trigger `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameResultFragment.kt:379`, navigation `app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameResultFragment.kt:381` (open-overlay)

### ReadingChallengePlayGroundDialog `sheet:ReadingChallengePlayGroundDialog`

sheet, declared at `app/src/main/java/org/wikipedia/settings/dev/playground/ReadingChallengePlaygroundDialog.kt:58`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **ReadingChallengePlayGroundDialog** `sheet:ReadingChallengePlayGroundDialog`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:308`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:309` (open-overlay)

### YearInReviewPlaygroundDialog `sheet:YearInReviewPlaygroundDialog`

sheet, declared at `app/src/main/java/org/wikipedia/settings/dev/playground/YearInReviewPlaygroundDialog.kt:73`, 6 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **YearInReviewPlaygroundDialog** `sheet:YearInReviewPlaygroundDialog`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:301`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:302` (open-overlay)

### SuggestedEditsRecentEditsFilterActivity `activity:SuggestedEditsRecentEditsFilterActivity`

activity, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsFilterActivity.kt:24`, 7 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_edit_container → **SuggestedEditsTasksActivity** `activity:SuggestedEditsTasksActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:98`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:19` (startActivity-explicit)
4. automatically → **SuggestedEditsTasksFragment** `fragment:SuggestedEditsTasksFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14` (fragment-embed)
5. tap #vandalismPatrolTask → **SuggestedEditsRecentEditsActivity** `activity:SuggestedEditsRecentEditsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksFragment.kt:412`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:41` (startActivity-explicit)
6. automatically → **SuggestedEditsRecentEditsFragment** `fragment:SuggestedEditsRecentEditsFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:25`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:25` (fragment-embed)
7. tap "Filter by" → **SuggestedEditsRecentEditsFilterActivity** `activity:SuggestedEditsRecentEditsFilterActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsFragment.kt:357`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsFilterActivity.kt:238` (startActivity-explicit)

### MaterialAlertDialogBuilder in MultiSelectCallback `dialog:MultiSelectCallback@468`

dialog, declared at `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesFragment.kt:468`, 7 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #notificationButtonView → **NotificationActivity** `activity:NotificationActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:341`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationActivity.kt:714` (startActivity-explicit)
3. tap (unlabelled) → **ArticleEditDetailsActivity** `activity:ArticleEditDetailsActivity`
   - trigger `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:24`, navigation `app/src/main/java/org/wikipedia/notifications/NotificationLinkHandler.kt:25` (startActivity-explicit)
4. automatically → **ArticleEditDetailsFragment** `fragment:ArticleEditDetailsFragment`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:24`, navigation `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsActivity.kt:31` (fragment-embed)
5. tap "Warn" → **TalkTemplatesActivity** `activity:TalkTemplatesActivity`
   - trigger `app/src/main/java/org/wikipedia/diff/ArticleEditDetailsFragment.kt:368`, navigation `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:22` (startActivity-explicit)
6. automatically → **TalkTemplatesFragment** `fragment:TalkTemplatesFragment`
   - trigger `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesActivity.kt:14` (fragment-embed)
7. tap (unlabelled) → **MaterialAlertDialogBuilder in MultiSelectCallback** `dialog:MultiSelectCallback@468`
   - trigger `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesFragment.kt:461`, navigation `app/src/main/java/org/wikipedia/talk/template/TalkTemplatesFragment.kt:468` (open-overlay)

### MaterialAlertDialogBuilder in SuggestedArticleDescriptionsReportDialog.kt `dialog:SuggestedArticleDescriptionsReportDialog.kt@18`

dialog, declared at `app/src/main/java/org/wikipedia/views/SuggestedArticleDescriptionsReportDialog.kt:18`, 7 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditFragment** `fragment:DescriptionEditFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in SuggestedArticleDescriptionsDialog.kt** `dialog:SuggestedArticleDescriptionsDialog.kt@18`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditView.kt:462`, navigation `app/src/main/java/org/wikipedia/views/SuggestedArticleDescriptionsDialog.kt:18` (open-overlay)
7. tap (unlabelled) → **MaterialAlertDialogBuilder in SuggestedArticleDescriptionsReportDialog.kt** `dialog:SuggestedArticleDescriptionsReportDialog.kt@18`
   - trigger `app/src/main/java/org/wikipedia/views/SuggestedArticleDescriptionsDialog.kt:46`, navigation `app/src/main/java/org/wikipedia/views/SuggestedArticleDescriptionsReportDialog.kt:18` (open-overlay)

### DescriptionEditSuccessFragment `fragment:DescriptionEditSuccessFragment`

fragment, declared at `app/src/main/java/org/wikipedia/descriptions/DescriptionEditSuccessFragment.kt:11`, 7 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditFragment** `fragment:DescriptionEditFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:47` (fragment-embed)
6. automatically → **DescriptionEditSuccessActivity** `activity:DescriptionEditSuccessActivity`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditFragment.kt:94`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditFragment.kt:95` (startActivity-explicit)
7. automatically → **DescriptionEditSuccessFragment** `fragment:DescriptionEditSuccessFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditSuccessActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditSuccessActivity.kt:11` (fragment-embed)

### ItemFragment `fragment:ItemFragment`

fragment, declared at `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialFragment.kt:38`, 7 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #tabCountsView → **PageActivity** `activity:PageActivity`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:323`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:325` (startActivity-explicit)
3. tap (unlabelled) → **GalleryActivity** `activity:GalleryActivity`
   - trigger `app/src/main/java/org/wikipedia/page/PageActivity.kt:184`, navigation `app/src/main/java/org/wikipedia/page/PageActivity.kt:193` (startActivity-explicit)
4. tap "Edit image caption" → **DescriptionEditActivity** `activity:DescriptionEditActivity`
   - trigger `app/src/main/java/org/wikipedia/gallery/GalleryActivity.kt:195`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:89` (startActivity-explicit)
5. automatically → **DescriptionEditTutorialActivity** `activity:DescriptionEditTutorialActivity`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditActivity.kt:42`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:23` (startActivity-explicit)
6. automatically → **DescriptionEditTutorialFragment** `fragment:DescriptionEditTutorialFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:17`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialActivity.kt:17` (fragment-embed)
7. automatically → **ItemFragment** `fragment:ItemFragment`
   - trigger `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialFragment.kt:34`, navigation `app/src/main/java/org/wikipedia/descriptions/DescriptionEditTutorialFragment.kt:34` (fragment-embed)

### SuggestedEditsRecentEditsOnboardingFragment `fragment:SuggestedEditsRecentEditsOnboardingFragment`

fragment, declared at `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsOnboardingFragment.kt:19`, 7 step(s) from `activity:MainActivity`

1. automatically → **MainFragment** `fragment:MainFragment`
   - trigger `app/src/main/java/org/wikipedia/main/MainActivity.kt:106`, navigation `app/src/main/java/org/wikipedia/main/MainActivity.kt:106` (fragment-embed)
2. tap #main_nav_tab_layout → **MenuNavTabDialog** `sheet:MenuNavTabDialog`
   - trigger `app/src/main/java/org/wikipedia/main/MainFragment.kt:184`, navigation `app/src/main/java/org/wikipedia/main/MainFragment.kt:198` (open-overlay)
3. tap #main_drawer_edit_container → **SuggestedEditsTasksActivity** `activity:SuggestedEditsTasksActivity`
   - trigger `app/src/main/java/org/wikipedia/navtab/MenuNavTabDialog.kt:98`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:19` (startActivity-explicit)
4. automatically → **SuggestedEditsTasksFragment** `fragment:SuggestedEditsTasksFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksActivity.kt:14` (fragment-embed)
5. tap #vandalismPatrolTask → **SuggestedEditsRecentEditsActivity** `activity:SuggestedEditsRecentEditsActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsTasksFragment.kt:412`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:41` (startActivity-explicit)
6. automatically → **SuggestedEditsRecentEditsOnboardingActivity** `activity:SuggestedEditsRecentEditsOnboardingActivity`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsActivity.kt:15`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsOnboardingActivity.kt:37` (startActivity-explicit)
7. automatically → **SuggestedEditsRecentEditsOnboardingFragment** `fragment:SuggestedEditsRecentEditsOnboardingFragment`
   - trigger `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsOnboardingActivity.kt:32`, navigation `app/src/main/java/org/wikipedia/suggestededits/SuggestedEditsRecentEditsOnboardingActivity.kt:32` (fragment-embed)

### DevSettingsTimePicker `overlay:DevSettingsTimePicker`

dialog, declared at `app/src/main/java/org/wikipedia/notifications/experiment/NotificationsExperimentTimePickerDialog.kt:74`, 7 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **MaterialAlertDialogBuilder in NotificationsExperimentTimePickerDialog.kt** `dialog:NotificationsExperimentTimePickerDialog.kt@43`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:333`, navigation `app/src/main/java/org/wikipedia/notifications/experiment/NotificationsExperimentTimePickerDialog.kt:45` (open-overlay)
7. automatically → **DevSettingsTimePicker** `overlay:DevSettingsTimePicker`
   - trigger `app/src/main/java/org/wikipedia/notifications/experiment/NotificationsExperimentTimePickerDialog.kt:52`, navigation `app/src/main/java/org/wikipedia/notifications/experiment/NotificationsExperimentTimePickerDialog.kt:54` (open-overlay)

### PreviewSlidePicker `overlay:PreviewSlidePicker`

menu, declared at `app/src/main/java/org/wikipedia/settings/dev/playground/YearInReviewPlaygroundDialog.kt:321`, 7 step(s) from `activity:MainActivity`

1. automatically → **Reading list sync turned off** `dialog:ReadingListSyncBehaviorDialogs@20`
   - trigger `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:201`, navigation `app/src/main/java/org/wikipedia/activity/BaseActivity.kt:202` (open-overlay)
2. tap "Settings" → **SettingsActivity** `activity:SettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:27`, navigation `app/src/main/java/org/wikipedia/readinglist/ReadingListSyncBehaviorDialogs.kt:29` (startActivity-explicit)
3. automatically → **SettingsFragment** `fragment:SettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18`, navigation `app/src/main/java/org/wikipedia/settings/SettingsActivity.kt:18` (fragment-embed)
4. tap #developer_settings → **DeveloperSettingsActivity** `activity:DeveloperSettingsActivity`
   - trigger `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:80`, navigation `app/src/main/java/org/wikipedia/settings/SettingsFragment.kt:88` (startActivity-explicit)
5. automatically → **DeveloperSettingsFragment** `fragment:DeveloperSettingsFragment`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsActivity.kt:11` (fragment-embed)
6. tap (unlabelled) → **YearInReviewPlaygroundDialog** `sheet:YearInReviewPlaygroundDialog`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:301`, navigation `app/src/main/java/org/wikipedia/settings/dev/DeveloperSettingsPreferenceLoader.kt:302` (open-overlay)
7. tap (unlabelled) → **PreviewSlidePicker** `overlay:PreviewSlidePicker`
   - trigger `app/src/main/java/org/wikipedia/settings/dev/playground/YearInReviewPlaygroundDialog.kt:331`, navigation `app/src/main/java/org/wikipedia/settings/dev/playground/YearInReviewPlaygroundDialog.kt:311` (open-overlay)

## Unreachable

- **GooglePayActivity** `activity:GooglePayActivity` (activity, `app/src/extra/java/org/wikipedia/donate/GooglePayActivity.kt:40`): no inbound edge
- **Clear browsing history** `dialog:HistoryFragment@458` (dialog, `app/src/main/java/org/wikipedia/history/HistoryFragment.kt:458`): no inbound edge
- **Delete selected list(s)?** `dialog:ReadingListBehaviorsUtil@131` (dialog, `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:131`): no inbound edge
- **Unsave article?** `dialog:ReadingListBehaviorsUtil@191` (dialog, `app/src/main/java/org/wikipedia/readinglist/ReadingListBehaviorsUtil.kt:191`): no inbound edge
- **Remove from reading lists** `dialog:RemoveFromReadingListsDialog@41` (dialog, `app/src/main/java/org/wikipedia/readinglist/RemoveFromReadingListsDialog.kt:41`): no inbound edge
- **MaterialAlertDialogBuilder in RecentSearchesFragment** `dialog:RecentSearchesFragment@52` (dialog, `app/src/main/java/org/wikipedia/search/RecentSearchesFragment.kt:52`): no inbound edge
- **Can't remove all languages** `dialog:WikipediaLanguagesFragment@323` (dialog, `app/src/main/java/org/wikipedia/settings/languages/WikipediaLanguagesFragment.kt:323`): no inbound edge
- **Vanish account warning** `dialog:LogoutPreference@81` (dialog, `app/src/main/java/org/wikipedia/settings/LogoutPreference.kt:81`): no inbound edge
