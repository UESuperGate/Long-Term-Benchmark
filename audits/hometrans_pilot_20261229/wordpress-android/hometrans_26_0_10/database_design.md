# database_design

## 存储总览

| 数据库 | 用途 |
|---|---|
| WPAndroidDatabase | WPAndroidDatabase 的持久化数据 |
| WellSqlConfig | WellSqlConfig 的持久化数据 |
| WordPressDB | WordPressDB 的持久化数据 |
| wpreader.db | wpreader.db 的持久化数据 |

## 数据库表

### `WPAndroidDatabase`

#### `BlazeCampaigns`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| siteId | INTEGER | PK | NOT NULL |
| campaignId | TEXT | PK | NOT NULL |
| title | TEXT |  | NOT NULL |
| imageUrl | TEXT |  |  |
| startTime | TEXT |  | NOT NULL |
| durationInDays | INTEGER |  | NOT NULL |
| uiStatus | TEXT |  | NOT NULL |
| impressions | INTEGER |  | NOT NULL |
| clicks | INTEGER |  | NOT NULL |
| targetUrn | TEXT |  |  |
| totalBudget | REAL |  | NOT NULL |
| spentBudget | REAL |  | NOT NULL |
| isEndlessCampaign | INTEGER |  | NOT NULL, DEFAULT 0 |

#### `BloggingPrompts`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER |  | NOT NULL |
| siteLocalId | INTEGER |  | NOT NULL |
| text | TEXT |  | NOT NULL |
| date | TEXT | PK | NOT NULL |
| isAnswered | INTEGER |  | NOT NULL |
| respondentsCount | INTEGER |  | NOT NULL |
| attribution | TEXT |  | NOT NULL |
| respondentsAvatars | TEXT |  | NOT NULL |
| answeredLink | TEXT |  | NOT NULL |
| bloganuaryId | TEXT |  |  |

#### `BloggingReminders`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| localSiteId | INTEGER | PK | NOT NULL |
| monday | INTEGER |  | NOT NULL |
| tuesday | INTEGER |  | NOT NULL |
| wednesday | INTEGER |  | NOT NULL |
| thursday | INTEGER |  | NOT NULL |
| friday | INTEGER |  | NOT NULL |
| saturday | INTEGER |  | NOT NULL |
| sunday | INTEGER |  | NOT NULL |
| hour | INTEGER |  | NOT NULL |
| minute | INTEGER |  | NOT NULL |
| isPromptRemindersOptedIn | INTEGER |  | NOT NULL |
| isPromptsCardOptedIn | INTEGER |  | NOT NULL, DEFAULT 1 |

#### `Comments`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| remoteCommentId | INTEGER |  | NOT NULL |
| remotePostId | INTEGER |  | NOT NULL |
| localSiteId | INTEGER |  | NOT NULL |
| remoteSiteId | INTEGER |  | NOT NULL |
| authorUrl | TEXT |  |  |
| authorName | TEXT |  |  |
| authorEmail | TEXT |  |  |
| authorProfileImageUrl | TEXT |  |  |
| authorId | INTEGER |  | NOT NULL |
| postTitle | TEXT |  |  |
| status | TEXT |  |  |
| datePublished | TEXT |  |  |
| publishedTimestamp | INTEGER |  | NOT NULL |
| content | TEXT |  |  |
| url | TEXT |  |  |
| hasParent | INTEGER |  | NOT NULL |
| parentId | INTEGER |  | NOT NULL |
| iLike | INTEGER |  | NOT NULL |

#### `DashboardCards`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| siteLocalId | INTEGER | PK | NOT NULL |
| type | TEXT | PK | NOT NULL |
| date | TEXT |  | NOT NULL |
| json | TEXT |  | NOT NULL |

#### `FeatureFlagConfigurations`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| key | TEXT | PK | NOT NULL |
| value | INTEGER |  | NOT NULL |
| created_at | INTEGER |  | NOT NULL |
| modified_at | INTEGER |  | NOT NULL |
| source | TEXT |  | NOT NULL |

#### `JetpackCPConnectedSites`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| remoteSiteId | INTEGER | PK |  |
| localSiteId | INTEGER |  | NOT NULL |
| url | TEXT |  | NOT NULL |
| name | TEXT |  | NOT NULL |
| description | TEXT |  | NOT NULL |
| activeJetpackConnectionPlugins | TEXT |  | NOT NULL |

#### `JetpackSocial`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| siteLocalId | INTEGER | PK | NOT NULL |
| isShareLimitEnabled | INTEGER |  | NOT NULL |
| toBePublicizedCount | INTEGER |  | NOT NULL |
| shareLimit | INTEGER |  | NOT NULL |
| publicizedCount | INTEGER |  | NOT NULL |
| sharedPostsCount | INTEGER |  | NOT NULL |
| sharesRemaining | INTEGER |  | NOT NULL |
| isEnhancedPublishingEnabled | INTEGER |  | NOT NULL |
| isSocialImageGeneratorEnabled | INTEGER |  | NOT NULL |

#### `PlanOfferFeatures`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| internalPlanId | INTEGER | FK -> PlanOffers.internalPlanId | NOT NULL, ON DELETE CASCADE, ON UPDATE NO ACTION |
| stringId | TEXT |  |  |
| name | TEXT |  |  |
| description | TEXT |  |  |

#### `PlanOfferIds`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| productId | INTEGER |  | NOT NULL |
| internalPlanId | INTEGER | FK -> PlanOffers.internalPlanId | NOT NULL, ON DELETE CASCADE, ON UPDATE NO ACTION |

#### `PlanOffers`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| internalPlanId | INTEGER |  | NOT NULL, UNIQUE |
| name | TEXT |  |  |
| shortName | TEXT |  |  |
| tagline | TEXT |  |  |
| description | TEXT |  |  |
| icon | TEXT |  |  |

#### `RemoteConfigurations`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| key | TEXT | PK | NOT NULL |
| value | TEXT |  | NOT NULL |
| created_at | INTEGER |  | NOT NULL |
| modified_at | INTEGER |  | NOT NULL |
| source | TEXT |  | NOT NULL |

### `WellSqlConfig`

#### `AccountModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| USER_NAME | TEXT |  |  |
| USER_ID | INTEGER |  |  |
| DISPLAY_NAME | TEXT |  |  |
| PROFILE_URL | TEXT |  |  |
| AVATAR_URL | TEXT |  |  |
| EMAIL | TEXT |  |  |
| PRIMARY_SITE_ID | INTEGER |  |  |
| SITE_COUNT | INTEGER |  |  |
| VISIBLE_SITE_COUNT | INTEGER |  |  |
| HAS_UNSEEN_NOTES | INTEGER |  |  |
| FIRST_NAME | TEXT |  |  |
| LAST_NAME | TEXT |  |  |
| ABOUT_ME | TEXT |  |  |
| DATE | TEXT |  |  |
| NEW_EMAIL | TEXT |  |  |
| PENDING_EMAIL_CHANGE | INTEGER |  |  |
| WEB_ADDRESS | TEXT |  |  |

#### `ActivityLog`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| ACTIVITY_ID | TEXT |  | NOT NULL |
| SUMMARY | TEXT |  | NOT NULL |
| TEXT | TEXT |  | NOT NULL |
| NAME | TEXT |  |  |
| TYPE | TEXT |  |  |
| GRIDICON | TEXT |  |  |
| STATUS | TEXT |  |  |
| REWINDABLE | INTEGER |  |  |
| REWIND_ID | TEXT |  |  |
| PUBLISHED | INTEGER |  |  |
| DISCARDED | INTEGER |  |  |
| DISPLAY_NAME | TEXT |  |  |
| ACTOR_TYPE | TEXT |  |  |
| WPCOM_USER_ID | INTEGER |  |  |
| AVATAR_URL | TEXT |  |  |
| ROLE | TEXT |  |  |

#### `ActivityLogModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| ACTIVITY_ID | TEXT |  | NOT NULL |
| SUMMARY | TEXT |  | NOT NULL |
| TEXT | TEXT |  | NOT NULL |
| NAME | TEXT |  |  |
| TYPE | TEXT |  |  |
| GRIDICON | TEXT |  |  |
| STATUS | TEXT |  |  |
| REWINDABLE | INTEGER |  |  |
| REWIND_ID | TEXT |  |  |
| PUBLISHED | TEXT |  | NOT NULL |
| DISCARDED | INTEGER |  |  |
| DISPLAY_NAME | TEXT |  |  |
| ACTOR_TYPE | TEXT |  |  |
| WPCOM_USER_ID | INTEGER |  |  |
| AVATAR_URL | TEXT |  |  |
| ROLE | TEXT |  |  |

#### `BackupDownloadStatus`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| DOWNLOAD_ID | INTEGER |  |  |
| REWIND_ID | TEXT |  | NOT NULL |
| BACKUP_POINT | INTEGER |  |  |
| STARTED_AT | INTEGER |  |  |
| PROGRESS | INTEGER |  |  |
| DOWNLOAD_COUNT | INTEGER |  |  |
| VALID_UNTIL | INTEGER |  |  |
| URL | TEXT |  |  |

#### `DynamicCard`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SITE_ID | INTEGER |  |  |
| DYNAMIC_CARD_TYPE | TEXT |  |  |
| STATE | TEXT |  |  |

#### `EditorSettings`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | NOT NULL, ON DELETE CASCADE |
| RAW_SETTINGS | TEXT |  |  |

#### `EditorTheme`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| STYLESHEET | TEXT |  |  |
| VERSION | TEXT |  |  |

#### `EditorThemeElement`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| THEME_ID | INTEGER | FK -> EditorTheme._id | ON DELETE CASCADE |
| TYPE | TEXT |  | NOT NULL |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  | NOT NULL |
| VALUE | TEXT |  | NOT NULL |

#### `EditorTheme_new`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| STYLESHEET | TEXT |  |  |
| VERSION | TEXT |  |  |
| RAW_STYLES | TEXT |  |  |
| RAW_FEATURES | TEXT |  |  |
| HAS_BLOCK_TEMPLATES | INTEGER |  |  |
| IS_BLOCK_BASED_THEME | INTEGER |  |  |
| GALLERY_WITH_IMAGE_BLOCKS | INTEGER |  |  |
| QUOTE_BLOCK_V2 | INTEGER |  |  |
| LIST_BLOCK_V2 | INTEGER |  |  |

#### `EncryptedLogModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| UUID | TEXT |  |  |
| FILE_PATH | TEXT |  |  |
| DATE_CREATED | TEXT |  |  |
| UPLOAD_STATE_DB_VALUE | INTEGER |  |  |
| FAILED_COUNT | INTEGER |  |  |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `GutenbergLayoutCategoriesModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LAYOUT_ID | INTEGER |  |  |
| CATEGORY_ID | INTEGER |  |  |
| SITE_ID | INTEGER |  |  |

#### `GutenbergLayoutCategoryModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SLUG | TEXT |  | NOT NULL |
| SITE_ID | INTEGER |  |  |
| TITLE | TEXT |  | NOT NULL |
| DESCRIPTION | TEXT |  | NOT NULL |
| EMOJI | TEXT |  | NOT NULL |

#### `GutenbergLayoutModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SLUG | TEXT |  | NOT NULL |
| SITE_ID | INTEGER |  |  |
| TITLE | TEXT |  | NOT NULL |
| PREVIEW | TEXT |  | NOT NULL |
| CONTENT | TEXT |  | NOT NULL |

#### `HTTPAuthModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| ROOT_URL | TEXT |  |  |
| REALM | TEXT |  |  |
| USERNAME | TEXT |  |  |
| PASSWORD | TEXT |  |  |

#### `InsightTypes`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| INSIGHT_TYPE | TEXT |  | NOT NULL |
| POSITION | INTEGER |  |  |
| STATUS | TEXT |  | NOT NULL |

#### `LikeModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| TYPE | TEXT |  | NOT NULL |
| REMOTE_SITE_ID | INTEGER |  |  |
| REMOTE_ITEM_ID | INTEGER |  |  |
| REMOTE_LIKE_ID | INTEGER |  |  |
| LIKER_NAME | TEXT |  |  |
| LIKER_LOGIN | TEXT |  |  |
| LIKER_AVATAR_URL | TEXT |  |  |
| LIKER_SITE_ID | INTEGER |  |  |
| LIKER_SITE_URL | TEXT |  |  |

#### `ListItemModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LIST_ID | INTEGER | FK -> ListModel._id | ON DELETE CASCADE |
| REMOTE_ITEM_ID | INTEGER |  |  |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `ListModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LAST_MODIFIED | TEXT |  |  |
| DESCRIPTOR_UNIQUE_IDENTIFIER_DB_VALUE | INTEGER |  |  |
| DESCRIPTOR_TYPE_IDENTIFIER_DB_VALUE | INTEGER |  |  |
| STATE_DB_VALUE | INTEGER |  |  |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `LocalDiffModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| REVISION_ID | INTEGER |  |  |
| POST_ID | INTEGER |  |  |
| SITE_ID | INTEGER |  |  |
| OPERATION | TEXT |  |  |
| VALUE | TEXT |  |  |
| DIFF_TYPE | TEXT |  |  |

#### `LocalRevisionModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| REVISION_ID | INTEGER |  |  |
| POST_ID | INTEGER |  |  |
| SITE_ID | INTEGER |  |  |
| DIFF_FROM_VERSION | INTEGER |  |  |
| TOTAL_ADDITIONS | INTEGER |  |  |
| TOTAL_DELETIONS | INTEGER |  |  |
| POST_CONTENT | TEXT |  |  |
| POST_EXCERPT | TEXT |  |  |
| POST_TITLE | TEXT |  |  |
| POST_DATE_GMT | TEXT |  |  |
| POST_MODIFIED_GMT | TEXT |  |  |
| POST_AUTHOR_ID | TEXT |  |  |

#### `MediaModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| MEDIA_ID | INTEGER |  |  |
| POST_ID | INTEGER |  |  |
| AUTHOR_ID | INTEGER |  |  |
| GUID | TEXT |  |  |
| UPLOAD_DATE | TEXT |  |  |
| URL | TEXT |  |  |
| THUMBNAIL_URL | TEXT |  |  |
| FILE_NAME | TEXT |  |  |
| FILE_PATH | TEXT |  |  |
| FILE_EXTENSION | TEXT |  |  |
| MIME_TYPE | TEXT |  |  |
| TITLE | TEXT |  |  |
| CAPTION | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| ALT | TEXT |  |  |
| WIDTH | INTEGER |  |  |
| HEIGHT | INTEGER |  |  |
| LENGTH | INTEGER |  |  |
| VIDEO_PRESS_GUID | TEXT |  |  |
| VIDEO_PRESS_PROCESSING_DONE | INTEGER |  |  |
| UPLOAD_STATE | TEXT |  |  |
| HORIZONTAL_ALIGNMENT | INTEGER |  |  |
| VERTICAL_ALIGNMENT | INTEGER |  |  |
| FEATURED | INTEGER |  |  |
| FEATURED_IN_POST | INTEGER |  |  |

#### `MediaUploadModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK, FK -> MediaModel._id | ON DELETE CASCADE |
| UPLOAD_STATE | INTEGER |  |  |
| PROGRESS | REAL |  |  |
| ERROR_TYPE | TEXT |  |  |
| ERROR_MESSAGE | TEXT |  |  |

#### `NotificationModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| REMOTE_NOTE_ID | INTEGER |  |  |
| LOCAL_SITE_ID | INTEGER |  |  |
| NOTE_HASH | INTEGER |  |  |
| TYPE | TEXT |  |  |
| SUBTYPE | TEXT |  |  |
| READ | INTEGER |  |  |
| ICON | TEXT |  |  |
| NOTICON | TEXT |  |  |
| TIMESTAMP | TEXT |  |  |
| URL | TEXT |  |  |
| TITLE | TEXT |  |  |
| FORMATTABLE_BODY | TEXT |  |  |
| FORMATTABLE_SUBJECT | TEXT |  |  |
| FORMATTABLE_META | TEXT |  |  |

#### `PlanOffers`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| INTERNAL_PLAN_ID | INTEGER |  |  |
| NAME | TEXT |  |  |
| SHORT_NAME | TEXT |  |  |
| TAGLINE | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| ICON | TEXT |  |  |

#### `PlanOffersFeature`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| INTERNAL_PLAN_ID | INTEGER |  |  |
| STRING_ID | TEXT |  | UNIQUE |
| NAME | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |

#### `PlanOffersFeatureTemp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| INTERNAL_PLAN_ID | INTEGER |  |  |
| STRING_ID | TEXT |  |  |
| NAME | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |

#### `PlanOffersId`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| PRODUCT_ID | INTEGER |  |  |
| INTERNAL_PLAN_ID | INTEGER |  |  |

#### `PluginDirectoryModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SLUG | TEXT |  |  |
| DIRECTORY_TYPE | TEXT |  |  |
| PAGE | INTEGER |  |  |

#### `PluginInfoModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| NAME | TEXT |  |  |
| SLUG | TEXT |  |  |
| VERSION | TEXT |  |  |
| RATING | TEXT |  |  |
| ICON | TEXT |  |  |

#### `PluginModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| NAME | TEXT |  |  |
| DISPLAY_NAME | TEXT |  |  |
| PLUGIN_URL | TEXT |  |  |
| VERSION | TEXT |  |  |
| SLUG | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| AUTHOR_NAME | TEXT |  |  |
| AUTHOR_URL | TEXT |  |  |
| IS_ACTIVE | INTEGER |  |  |
| IS_AUTO_UPDATE_ENABLED | INTEGER |  |  |

#### `PostFormatModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| SITE_ID | INTEGER |  |  |
| SLUG | TEXT |  |  |
| DISPLAY_NAME | TEXT |  |  |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `PostModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| REMOTE_POST_ID | INTEGER |  |  |
| TITLE | TEXT |  |  |
| CONTENT | TEXT |  |  |
| DATE_CREATED | TEXT |  |  |
| CATEGORY_IDS | TEXT |  |  |
| CUSTOM_FIELDS | TEXT |  |  |
| LINK | TEXT |  |  |
| EXCERPT | TEXT |  |  |
| TAG_NAMES | TEXT |  |  |
| STATUS | TEXT |  |  |
| PASSWORD | TEXT |  |  |
| FEATURED_IMAGE_ID | INTEGER |  |  |
| POST_FORMAT | TEXT |  |  |
| SLUG | TEXT |  |  |
| LATITUDE | REAL |  |  |
| LONGITUDE | REAL |  |  |
| IS_PAGE | INTEGER |  |  |
| PARENT_ID | INTEGER |  |  |
| PARENT_TITLE | TEXT |  |  |
| IS_LOCAL_DRAFT | INTEGER |  |  |
| IS_LOCALLY_CHANGED | INTEGER |  |  |
| DATE_LOCALLY_CHANGED | TEXT |  |  |
| LAST_KNOWN_REMOTE_FEATURED_IMAGE_ID | INTEGER |  |  |
| HAS_CAPABILITY_PUBLISH_POST | INTEGER |  |  |
| HAS_CAPABILITY_EDIT_POST | INTEGER |  |  |
| HAS_CAPABILITY_DELETE_POST | INTEGER |  |  |

#### `PostSchedulingReminder`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| POST_ID | INTEGER |  |  |
| SCHEDULED_TIME | TEXT |  | NOT NULL |

#### `PostSummaryModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| REMOTE_ID | INTEGER |  |  |
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| STATUS | TEXT |  |  |
| DATE_CREATED | TEXT |  |  |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `PostUploadModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK, FK -> PostModel._id | ON DELETE CASCADE |
| UPLOAD_STATE | INTEGER |  |  |
| ASSOCIATED_MEDIA_IDS | TEXT |  |  |
| ERROR_TYPE | TEXT |  |  |
| ERROR_MESSAGE | TEXT |  |  |

#### `QuickStartStatusModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SITE_ID | INTEGER |  |  |
| IS_COMPLETED | INTEGER |  |  |
| IS_NOTIFICATION_RECEIVED | INTEGER |  |  |

#### `QuickStartTaskModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SITE_ID | INTEGER |  |  |
| TASK_NAME | TEXT |  |  |
| IS_DONE | INTEGER |  |  |
| IS_SHOWN | INTEGER |  |  |

#### `RewindStatus`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| REWIND_STATE | TEXT |  |  |
| REASON | TEXT |  |  |
| RESTORE_ID | TEXT |  |  |
| RESTORE_STATE | TEXT |  |  |
| RESTORE_PROGRESS | INTEGER |  |  |
| RESTORE_MESSAGE | TEXT |  |  |
| RESTORE_ERROR_CODE | TEXT |  |  |
| RESTORE_FAILURE_REASON | TEXT |  |  |

#### `RewindStatusCredentials`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| REWIND_STATE_ID | INTEGER |  |  |
| TYPE | TEXT |  | NOT NULL |
| ROLE | TEXT |  | NOT NULL |
| STILL_VALID | INTEGER |  |  |
| HOST | TEXT |  |  |
| PORT | INTEGER |  |  |

#### `RoleModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SITE_ID | INTEGER |  |  |
| NAME | TEXT |  |  |
| DISPLAY_NAME | TEXT |  |  |

#### `ScanState`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| START_DATE | INTEGER |  |  |
| DURATION | INTEGER |  |  |
| PROGRESS | INTEGER |  |  |
| SCAN_STATE | TEXT |  |  |
| ERROR | TEXT |  |  |
| INITIAL | BOOLEAN |  |  |
| REASON | TEXT |  |  |

#### `SiteModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SITE_ID | INTEGER |  |  |
| URL | TEXT |  |  |
| ADMIN_URL | TEXT |  |  |
| LOGIN_URL | TEXT |  |  |
| NAME | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| IS_WPCOM | INTEGER |  |  |
| IS_FEATURED_IMAGE_SUPPORTED | INTEGER |  |  |
| DEFAULT_COMMENT_STATUS | TEXT |  |  |
| TIMEZONE | TEXT |  |  |
| SELF_HOSTED_SITE_ID | INTEGER |  |  |
| USERNAME | TEXT |  |  |
| PASSWORD | TEXT |  |  |
| XMLRPC_URL | TEXT |  |  |
| SOFTWARE_VERSION | TEXT |  |  |
| IS_SELF_HOSTED_ADMIN | INTEGER |  |  |
| IS_JETPACK_INSTALLED | INTEGER |  |  |
| IS_JETPACK_CONNECTED | INTEGER |  |  |
| IS_AUTOMATED_TRANSFER | INTEGER |  |  |
| IS_VISIBLE | INTEGER |  |  |
| IS_PRIVATE | INTEGER |  |  |
| IS_VIDEO_PRESS_SUPPORTED | INTEGER |  |  |
| PLAN_ID | INTEGER |  |  |
| PLAN_SHORT_NAME | TEXT |  |  |
| ICON_URL | TEXT |  |  |
| HAS_CAPABILITY_EDIT_PAGES | INTEGER |  |  |
| HAS_CAPABILITY_EDIT_POSTS | INTEGER |  |  |
| HAS_CAPABILITY_EDIT_OTHERS_POSTS | INTEGER |  |  |
| HAS_CAPABILITY_EDIT_OTHERS_PAGES | INTEGER |  |  |
| HAS_CAPABILITY_DELETE_POSTS | INTEGER |  |  |
| HAS_CAPABILITY_DELETE_OTHERS_POSTS | INTEGER |  |  |
| HAS_CAPABILITY_EDIT_THEME_OPTIONS | INTEGER |  |  |
| HAS_CAPABILITY_EDIT_USERS | INTEGER |  |  |
| HAS_CAPABILITY_LIST_USERS | INTEGER |  |  |
| HAS_CAPABILITY_MANAGE_CATEGORIES | INTEGER |  |  |
| HAS_CAPABILITY_MANAGE_OPTIONS | INTEGER |  |  |
| HAS_CAPABILITY_ACTIVATE_WORDADS | INTEGER |  |  |
| HAS_CAPABILITY_PROMOTE_USERS | INTEGER |  |  |
| HAS_CAPABILITY_PUBLISH_POSTS | INTEGER |  |  |
| HAS_CAPABILITY_UPLOAD_FILES | INTEGER |  |  |
| HAS_CAPABILITY_DELETE_USER | INTEGER |  |  |
| HAS_CAPABILITY_REMOVE_USERS | INTEGER |  |  |
| HAS_CAPABILITY_VIEW_STATS | INTEGER |  |  |

#### `SitePluginModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| NAME | TEXT |  |  |
| DISPLAY_NAME | TEXT |  |  |
| PLUGIN_URL | TEXT |  |  |
| VERSION | TEXT |  |  |
| SLUG | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| AUTHOR_NAME | TEXT |  |  |
| AUTHOR_URL | TEXT |  |  |
| SETTINGS_URL | TEXT |  |  |
| IS_ACTIVE | INTEGER |  |  |
| IS_AUTO_UPDATE_ENABLED | INTEGER |  |  |

#### `StatsBlock`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| TYPE | TEXT |  | NOT NULL |
| JSON | TEXT |  | NOT NULL |

#### `StatsRequest`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| BLOCK_TYPE | TEXT |  | NOT NULL |
| STATS_TYPE | TEXT |  | NOT NULL |
| DATE | TEXT |  |  |
| TIME_STAMP | INTEGER |  |  |
| REQUESTED_ITEMS | INTEGER |  |  |

#### `StockMedia`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| ITEM_ID | TEXT |  |  |
| NAME | TEXT |  |  |
| TITLE | TEXT |  |  |
| URL | TEXT |  |  |
| DATE | TEXT |  |  |
| THUMBNAIL | TEXT |  |  |

#### `StockMediaPage`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| PAGE | INTEGER |  |  |
| NEXT_PAGE | INTEGER |  |  |

#### `SubscriptionModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SUBSCRIPTION_ID | TEXT |  |  |
| BLOG_ID | TEXT |  |  |
| BLOG_NAME | TEXT |  |  |
| FEED_ID | TEXT |  |  |
| URL | TEXT |  |  |
| SHOULD_NOTIFY_POSTS | INTEGER |  |  |
| SHOULD_EMAIL_POSTS | INTEGER |  |  |
| EMAIL_POSTS_FREQUENCY | TEXT |  |  |
| SHOULD_EMAIL_COMMENTS | INTEGER |  |  |

#### `TermModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_TERM_ID | INTEGER |  |  |
| TAXONOMY | TEXT |  |  |
| NAME | TEXT |  |  |
| SLUG | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| PARENT_REMOTE_ID | INTEGER |  |  |

#### `ThemeModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| THEME_ID | TEXT |  |  |
| NAME | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| SLUG | TEXT |  |  |
| VERSION | TEXT |  |  |
| AUTHOR_NAME | TEXT |  |  |
| AUTHOR_URL | TEXT |  |  |
| THEME_URL | TEXT |  |  |
| SCREENSHOT_URL | TEXT |  |  |
| DEMO_URL | TEXT |  |  |
| DOWNLOAD_URL | TEXT |  |  |
| STYLESHEET | TEXT |  |  |
| CURRENCY | TEXT |  |  |
| PRICE | REAL |  |  |
| ACTIVE | INTEGER |  |  |
| AUTO_UPDATE | INTEGER |  |  |
| AUTO_UPDATE_TRANSLATION | INTEGER |  |  |
| IS_WP_COM_THEME | INTEGER |  |  |

#### `ThreatModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_SITE_ID | INTEGER |  |  |
| THREAT_ID | INTEGER |  |  |
| SIGNATURE | TEXT |  | NOT NULL |
| DESCRIPTION | TEXT |  | NOT NULL |
| STATUS | TEXT |  | NOT NULL |
| FIRST_DETECTED | INTEGER |  |  |
| FIXED_ON | INTEGER |  |  |
| FIXABLE_FILE | TEXT |  |  |
| FIXABLE_FIXER | TEXT |  |  |
| FIXABLE_TARGET | TEXT |  |  |
| FILE_NAME | TEXT |  |  |
| DIFF | TEXT |  |  |
| EXTENSION | TEXT |  |  |
| ROWS | TEXT |  |  |
| CONTEXT | TEXT |  |  |

#### `WCAttributeTermModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| REMOTE_ID | INTEGER |  |  |
| LOCAL_SITE_ID | INTEGER |  |  |
| ATTRIBUTE_ID | INTEGER |  |  |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  |  |
| DESCRIPTION | TEXT |  |  |
| COUNT | INTEGER |  |  |
| MENU_ORDER | INTEGER |  |  |

#### `WCCustomerModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| AVATAR_URL | TEXT |  | NOT NULL |
| DATE_CREATED | TEXT |  | NOT NULL |
| DATE_CREATED_GMT | TEXT |  | NOT NULL |
| DATE_MODIFIED | TEXT |  | NOT NULL |
| DATE_MODIFIED_GMT | TEXT |  | NOT NULL |
| EMAIL | TEXT |  | NOT NULL |
| FIRST_NAME | TEXT |  | NOT NULL |
| REMOTE_CUSTOMER_ID | INTEGER |  |  |
| IS_PAYING_CUSTOMER | INTEGER |  |  |
| LAST_NAME | TEXT |  | NOT NULL |
| ROLE | TEXT |  | NOT NULL |
| USERNAME | TEXT |  | NOT NULL |
| LOCAL_SITE_ID | INTEGER |  |  |
| BILLING_ADDRESS1 | TEXT |  | NOT NULL |
| BILLING_ADDRESS2 | TEXT |  | NOT NULL |
| BILLING_CITY | TEXT |  | NOT NULL |
| BILLING_COMPANY | TEXT |  | NOT NULL |
| BILLING_COUNTRY | TEXT |  | NOT NULL |
| BILLING_EMAIL | TEXT |  | NOT NULL |
| BILLING_FIRST_NAME | TEXT |  | NOT NULL |
| BILLING_LAST_NAME | TEXT |  | NOT NULL |
| BILLING_PHONE | TEXT |  | NOT NULL |
| BILLING_POSTCODE | TEXT |  | NOT NULL |
| BILLING_STATE | TEXT |  | NOT NULL |
| SHIPPING_ADDRESS1 | TEXT |  | NOT NULL |
| SHIPPING_ADDRESS2 | TEXT |  | NOT NULL |
| SHIPPING_CITY | TEXT |  | NOT NULL |
| SHIPPING_COMPANY | TEXT |  | NOT NULL |
| SHIPPING_COUNTRY | TEXT |  | NOT NULL |
| SHIPPING_FIRST_NAME | TEXT |  | NOT NULL |
| SHIPPING_LAST_NAME | TEXT |  | NOT NULL |
| SHIPPING_POSTCODE | TEXT |  | NOT NULL |
| SHIPPING_STATE | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCGateways`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| GATEWAY_ID | TEXT |  | NOT NULL |
| DATA | TEXT |  | NOT NULL |

#### `WCLocations`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| PARENT_CODE | TEXT |  | NOT NULL |
| CODE | TEXT |  | NOT NULL |
| NAME | TEXT |  | NOT NULL |

#### `WCNewVisitorStatsModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER |  |  |
| GRANULARITY | TEXT |  | NOT NULL |
| DATE | TEXT |  | NOT NULL |
| START_DATE | TEXT |  | NOT NULL |
| END_DATE | TEXT |  | NOT NULL |
| QUANTITY | TEXT |  | NOT NULL |
| IS_CUSTOM_FIELD | INTEGER |  |  |
| FIELDS | TEXT |  | NOT NULL |
| DATA | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCOrderModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_ORDER_ID | INTEGER |  |  |
| NUMBER | TEXT |  | NOT NULL |
| STATUS | TEXT |  | NOT NULL |
| CURRENCY | TEXT |  | NOT NULL |
| DATE_CREATED | TEXT |  | NOT NULL |
| TOTAL | TEXT |  | NOT NULL |
| TOTAL_TAX | TEXT |  | NOT NULL |
| SHIPPING_TOTAL | TEXT |  | NOT NULL |
| PAYMENT_METHOD | TEXT |  | NOT NULL |
| PAYMENT_METHOD_TITLE | TEXT |  | NOT NULL |
| PRICES_INCLUDE_TAX | INTEGER |  |  |
| CUSTOMER_NOTE | TEXT |  | NOT NULL |
| DISCOUNT_TOTAL | TEXT |  | NOT NULL |
| DISCOUNT_CODES | TEXT |  | NOT NULL |
| REFUND_TOTAL | REAL |  |  |
| BILLING_FIRST_NAME | TEXT |  | NOT NULL |
| BILLING_LAST_NAME | TEXT |  | NOT NULL |
| BILLING_COMPANY | TEXT |  | NOT NULL |
| BILLING_ADDRESS1 | TEXT |  | NOT NULL |
| BILLING_ADDRESS2 | TEXT |  | NOT NULL |
| BILLING_CITY | TEXT |  | NOT NULL |
| BILLING_STATE | TEXT |  | NOT NULL |
| BILLING_POSTCODE | TEXT |  | NOT NULL |
| BILLING_COUNTRY | TEXT |  | NOT NULL |
| BILLING_EMAIL | TEXT |  | NOT NULL |
| BILLING_PHONE | TEXT |  | NOT NULL |
| SHIPPING_FIRST_NAME | TEXT |  | NOT NULL |
| SHIPPING_LAST_NAME | TEXT |  | NOT NULL |
| SHIPPING_COMPANY | TEXT |  | NOT NULL |
| SHIPPING_ADDRESS1 | TEXT |  | NOT NULL |
| SHIPPING_ADDRESS2 | TEXT |  | NOT NULL |
| SHIPPING_CITY | TEXT |  | NOT NULL |
| SHIPPING_STATE | TEXT |  | NOT NULL |
| SHIPPING_POSTCODE | TEXT |  | NOT NULL |
| SHIPPING_COUNTRY | TEXT |  | NOT NULL |
| LINE_ITEMS | TEXT |  | NOT NULL |

#### `WCOrderNoteModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| LOCAL_ORDER_ID | INTEGER |  |  |
| REMOTE_NOTE_ID | INTEGER |  |  |
| DATE_CREATED | TEXT |  | NOT NULL |
| NOTE | TEXT |  | NOT NULL |
| IS_CUSTOMER_NOTE | INTEGER |  |  |

#### `WCOrderShipmentProviderModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER |  |  |
| COUNTRY | TEXT |  | NOT NULL |
| CARRIER_NAME | TEXT |  | NOT NULL |
| CARRIER_LINK | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCOrderShipmentTrackingModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| LOCAL_ORDER_ID | INTEGER |  |  |
| REMOTE_TRACKING_ID | TEXT |  | NOT NULL |
| TRACKING_NUMBER | TEXT |  | NOT NULL |
| TRACKING_PROVIDER | TEXT |  | NOT NULL |
| TRACKING_LINK | TEXT |  | NOT NULL |
| DATE_SHIPPED | TEXT |  | NOT NULL |

#### `WCOrderStatsModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| UNIT | TEXT |  | NOT NULL |
| FIELDS | TEXT |  | NOT NULL |
| DATA | TEXT |  | NOT NULL |

#### `WCOrderStatusModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| STATUS_KEY | TEXT |  | NOT NULL |
| LABEL | TEXT |  | NOT NULL |

#### `WCOrderSummaryModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| REMOTE_ORDER_ID | INTEGER |  |  |
| DATE_CREATED | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCPlugins`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| ACTIVE | BOOLEAN |  | NOT NULL |
| DISPLAY_NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  | NOT NULL |
| VERSION | TEXT |  | NOT NULL |

#### `WCProductAttributeModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| LOCAL_SITE_ID | INTEGER |  |  |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  |  |
| TYPE | TEXT |  |  |
| ORDER_BY | TEXT |  |  |
| HAS_ARCHIVES | BOOLEAN |  | NOT NULL |

#### `WCProductCategoryModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| REMOTE_CATEGORY_ID | INTEGER |  |  |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  | NOT NULL |
| PARENT | INTEGER |  |  |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCProductModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_PRODUCT_ID | INTEGER |  |  |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  | NOT NULL |
| PERMALINK | TEXT |  | NOT NULL |
| DATE_CREATED | TEXT |  | NOT NULL |
| DATE_MODIFIED | TEXT |  | NOT NULL |
| TYPE | TEXT |  | NOT NULL |
| STATUS | TEXT |  | NOT NULL |
| FEATURED | INTEGER |  |  |
| CATALOG_VISIBILITY | TEXT |  | NOT NULL |
| DESCRIPTION | TEXT |  | NOT NULL |
| SHORT_DESCRIPTION | TEXT |  | NOT NULL |
| SKU | TEXT |  | NOT NULL |
| PRICE | TEXT |  | NOT NULL |
| REGULAR_PRICE | TEXT |  | NOT NULL |
| SALE_PRICE | TEXT |  | NOT NULL |
| ON_SALE | INTEGER |  |  |
| TOTAL_SALES | INTEGER |  |  |
| VIRTUAL | INTEGER |  |  |
| DOWNLOADABLE | INTEGER |  |  |
| TAX_STATUS | TEXT |  | NOT NULL |
| TAX_CLASS | TEXT |  | NOT NULL |
| MANAGE_STOCK | INTEGER |  |  |
| STOCK_QUANTITY | INTEGER |  |  |
| STOCK_STATUS | TEXT |  | NOT NULL |
| BACKORDERS | TEXT |  | NOT NULL |
| BACKORDERS_ALLOWED | INTEGER |  |  |
| BACKORDERED | INTEGER |  |  |
| SOLD_INDIVIDUALLY | INTEGER |  |  |
| WEIGHT | TEXT |  | NOT NULL |
| LENGTH | TEXT |  | NOT NULL |
| WIDTH | TEXT |  | NOT NULL |
| HEIGHT | TEXT |  | NOT NULL |
| SHIPPING_REQUIRED | INTEGER |  |  |
| SHIPPING_TAXABLE | INTEGER |  |  |
| SHIPPING_CLASS | TEXT |  | NOT NULL |
| SHIPPING_CLASS_ID | INTEGER |  |  |
| REVIEWS_ALLOWED | INTEGER |  |  |
| AVERAGE_RATING | TEXT |  | NOT NULL |
| RATING_COUNT | INTEGER |  |  |
| PARENT_ID | INTEGER |  |  |
| PURCHASE_NOTE | TEXT |  | NOT NULL |
| CATEGORIES | TEXT |  | NOT NULL |
| TAGS | TEXT |  | NOT NULL |
| IMAGES | TEXT |  | NOT NULL |
| ATTRIBUTES | TEXT |  | NOT NULL |
| VARIATIONS | TEXT |  | NOT NULL |

#### `WCProductReviewModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| REMOTE_PRODUCT_REVIEW_ID | INTEGER |  |  |
| REMOTE_PRODUCT_ID | INTEGER |  |  |
| DATE_CREATED | TEXT |  | NOT NULL |
| STATUS | TEXT |  | NOT NULL |
| REVIEWER_NAME | TEXT |  | NOT NULL |
| REVIEWER_EMAIL | TEXT |  | NOT NULL |
| REVIEW | TEXT |  | NOT NULL |
| RATING | INTEGER |  |  |
| VERIFIED | INTEGER |  |  |
| REVIEWER_AVATARS_JSON | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCProductSettingsModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| WEIGHT_UNIT | TEXT |  | NOT NULL |
| DIMENSION_UNIT | TEXT |  | NOT NULL |

#### `WCProductShippingClassModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| REMOTE_SHIPPING_CLASS_ID | INTEGER |  |  |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  | NOT NULL |
| DESCRIPTION | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCProductTagModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| REMOTE_TAG_ID | INTEGER |  |  |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  | NOT NULL |
| DESCRIPTION | TEXT |  |  |
| COUNT | INTEGER |  |  |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCProductVariationModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_PRODUCT_ID | INTEGER |  |  |
| REMOTE_VARIATION_ID | INTEGER |  |  |
| DATE_CREATED | TEXT |  | NOT NULL |
| DATE_MODIFIED | TEXT |  | NOT NULL |
| DESCRIPTION | TEXT |  | NOT NULL |
| PERMALINK | TEXT |  | NOT NULL |
| SKU | TEXT |  | NOT NULL |
| STATUS | TEXT |  | NOT NULL |
| PRICE | TEXT |  | NOT NULL |
| REGULAR_PRICE | TEXT |  | NOT NULL |
| SALE_PRICE | TEXT |  | NOT NULL |
| ON_SALE | INTEGER |  |  |
| PURCHASABLE | INTEGER |  |  |
| VIRTUAL | INTEGER |  |  |
| DOWNLOADABLE | INTEGER |  |  |
| MANAGE_STOCK | INTEGER |  |  |
| STOCK_QUANTITY | INTEGER |  |  |
| STOCK_STATUS | TEXT |  | NOT NULL |
| IMAGE_URL | TEXT |  | NOT NULL |
| WEIGHT | TEXT |  | NOT NULL |
| LENGTH | TEXT |  | NOT NULL |
| WIDTH | TEXT |  | NOT NULL |
| HEIGHT | TEXT |  | NOT NULL |
| ATTRIBUTES | TEXT |  | NOT NULL |

#### `WCRefunds`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| ORDER_ID | INTEGER |  |  |
| REFUND_ID | INTEGER |  |  |
| DATA | TEXT |  | NOT NULL |

#### `WCRevenueStatsModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER |  |  |
| INTERVAL | TEXT |  | NOT NULL |
| START_DATE | TEXT |  | NOT NULL |
| END_DATE | TEXT |  | NOT NULL |
| DATA | TEXT |  | NOT NULL |
| TOTAL | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCSettingsModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| CURRENCY_CODE | TEXT |  | NOT NULL |
| CURRENCY_POSITION | TEXT |  | NOT NULL |
| CURRENCY_THOUSAND_SEPARATOR | TEXT |  | NOT NULL |
| CURRENCY_DECIMAL_SEPARATOR | TEXT |  | NOT NULL |
| CURRENCY_DECIMAL_NUMBER | INTEGER |  |  |

#### `WCShippingLabelCreationEligibility`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_ORDER_ID | INTEGER |  |  |
| CAN_CREATE_PACKAGE | BOOLEAN |  |  |
| CAN_CREATE_PAYMENT_METHOD | BOOLEAN |  |  |
| CAN_CREATE_CUSTOMS_FORM | BOOLEAN |  |  |
| IS_ELIGIBLE | BOOLEAN |  |  |
| REASON | TEXT |  |  |

#### `WCShippingLabelModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| LOCAL_ORDER_ID | INTEGER |  |  |
| REMOTE_SHIPPING_LABEL_ID | INTEGER |  |  |
| CARRIER_ID | TEXT |  | NOT NULL |
| PRODUCT_NAMES | TEXT |  |  |
| TRACKING_NUMBER | TEXT |  | NOT NULL |
| SERVICE_NAME | TEXT |  | NOT NULL |
| STATUS | TEXT |  | NOT NULL |
| PACKAGE_NAME | TEXT |  | NOT NULL |
| RATE | REAL |  | NOT NULL |
| REFUNDABLE_AMOUNT | REAL |  | NOT NULL |
| CURRENCY | TEXT |  | NOT NULL |
| PAPER_SIZE | TEXT |  | NOT NULL |
| FORM_DATA | TEXT |  | NOT NULL |
| STORE_OPTIONS | TEXT |  | NOT NULL |
| REFUND | TEXT |  |  |

#### `WCTaxClassModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| NAME | TEXT |  | NOT NULL |
| SLUG | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WCTopPerformerProductModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| PRODUCT_INFO | TEXT |  |  |
| CURRENCY | TEXT |  |  |
| QUANTITY | INTEGER |  |  |
| UNIT | TEXT |  |  |
| TOTAL | REAL |  |  |

#### `WCUserModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| LOCAL_SITE_ID | INTEGER |  |  |
| REMOTE_USER_ID | INTEGER |  |  |
| FIRST_NAME | TEXT |  |  |
| LAST_NAME | TEXT |  |  |
| USERNAME | TEXT |  |  |
| EMAIL | TEXT |  |  |
| ROLES | TEXT |  |  |

#### `WCVisitorStatsModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| LOCAL_SITE_ID | INTEGER |  |  |
| UNIT | TEXT |  | NOT NULL |
| DATE | TEXT |  | NOT NULL |
| START_DATE | TEXT |  | NOT NULL |
| END_DATE | TEXT |  | NOT NULL |
| QUANTITY | TEXT |  | NOT NULL |
| IS_CUSTOM_FIELD | INTEGER |  |  |
| FIELDS | TEXT |  | NOT NULL |
| DATA | TEXT |  | NOT NULL |
| _id | INTEGER | PK | AUTO_INCREMENT |

#### `WPOrgPluginModel`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| AUTHOR_AS_HTML | TEXT |  |  |
| AUTHOR_NAME | TEXT |  |  |
| BANNER | TEXT |  |  |
| DESCRIPTION_AS_HTML | TEXT |  |  |
| DISPLAY_NAME | TEXT |  |  |
| FAQ_AS_HTML | TEXT |  |  |
| HOMEPAGE_URL | TEXT |  |  |
| ICON | TEXT |  |  |
| INSTALLATION_INSTRUCTIONS_AS_HTML | TEXT |  |  |
| LAST_UPDATED | TEXT |  |  |
| RATING | TEXT |  |  |
| REQUIRED_WORD_PRESS_VERSION | TEXT |  |  |
| SLUG | TEXT |  |  |
| VERSION | TEXT |  |  |
| WHATS_NEW_AS_HTML | TEXT |  |  |
| DOWNLOAD_COUNT | INTEGER |  |  |
| NUMBER_OF_RATINGS | INTEGER |  |  |
| NUMBER_OF_RATINGS_OF_ONE | INTEGER |  |  |
| NUMBER_OF_RATINGS_OF_TWO | INTEGER |  |  |
| NUMBER_OF_RATINGS_OF_THREE | INTEGER |  |  |
| NUMBER_OF_RATINGS_OF_FOUR | INTEGER |  |  |
| NUMBER_OF_RATINGS_OF_FIVE | INTEGER |  |  |

#### `WhatsNewAnnouncement`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _announcement_id | INTEGER | PK |  |
| APP_VERSION_NAME | TEXT |  | NOT NULL |
| MINIMUM_APP_VERSION | TEXT |  | NOT NULL |
| MAXIMUM_APP_VERSION | TEXT |  | NOT NULL |
| LOCALIZED | INTEGER |  |  |
| RESPONSE_LOCALE | TEXT |  | NOT NULL |
| DETAILS_URL | TEXT |  |  |

#### `WhatsNewAnnouncementFeature`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| ANNOUNCEMENT_ID | INTEGER |  |  |
| TITLE | TEXT |  |  |
| SUBTITLE | TEXT |  |  |
| ICON_URL | TEXT |  |  |
| ICON_BASE64 | TEXT |  |  |

#### `XPostSites`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| BLOG_ID | INTEGER |  |  |
| TITLE | TEXT |  |  |
| SITE_URL | TEXT |  |  |
| SUBDOMAIN | TEXT |  |  |
| BLAVATAR | TEXT |  |  |

#### `XPosts`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| SOURCE_SITE_ID | INTEGER | FK -> SiteModel._id | ON DELETE CASCADE |
| TARGET_SITE_ID | INTEGER | FK -> XPostSites.BLOG_ID |  |

### `WordPressDB`

#### `quickpress_shortcuts`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | integer | PK | AUTO_INCREMENT |
| accountId | text |  |  |
| name | text |  |  |

### `wpreader.db`

#### `tbl_blog_info`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| blog_id | INTEGER | PK | DEFAULT 0 |
| feed_id | INTEGER |  | DEFAULT 0 |
| blog_url | TEXT |  | NOT NULL, COLLATE NOCASE |
| image_url | TEXT |  |  |
| feed_url | TEXT |  |  |
| name | TEXT |  |  |
| description | TEXT |  |  |
| is_private | INTEGER |  | DEFAULT 0 |
| is_jetpack | INTEGER |  | DEFAULT 0 |
| is_following | INTEGER |  | DEFAULT 0 |
| num_followers | INTEGER |  | DEFAULT 0 |
| is_notifications_enabled | INTEGER |  | DEFAULT 0 |
| date_updated | TEXT |  |  |
| organization_id | INTEGER |  | DEFAULT 0 |
| unseen_count | INTEGER |  | DEFAULT 0 |

#### `tbl_comment_likes`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| comment_id | INTEGER | PK | DEFAULT 0 |
| blog_id | INTEGER | PK | DEFAULT 0 |
| user_id | INTEGER | PK | DEFAULT 0 |

#### `tbl_comments`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| blog_id | INTEGER | PK | DEFAULT 0 |
| post_id | INTEGER | PK | DEFAULT 0 |
| comment_id | INTEGER | PK | DEFAULT 0 |
| parent_id | INTEGER |  | DEFAULT 0 |
| author_name | TEXT |  |  |
| author_avatar | TEXT |  |  |
| author_url | TEXT |  |  |
| author_id | INTEGER |  | DEFAULT 0 |
| author_blog_id | INTEGER |  | DEFAULT 0 |
| published | TEXT |  |  |
| timestamp | INTEGER |  | DEFAULT 0 |
| status | TEXT |  |  |
| text | TEXT |  |  |
| num_likes | INTEGER |  | DEFAULT 0 |
| is_liked | INTEGER |  | DEFAULT 0 |
| page_number | INTEGER |  | DEFAULT 0 |
| short_url | TEXT |  |  |
| author_email | TEXT |  |  |

#### `tbl_post_likes`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| post_id | INTEGER | PK | DEFAULT 0 |
| blog_id | INTEGER | PK | DEFAULT 0 |
| user_id | INTEGER | PK | DEFAULT 0 |

#### `tbl_posts`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| post_id | INTEGER |  | DEFAULT 0 |
| blog_id | INTEGER |  | DEFAULT 0 |
| feed_id | INTEGER |  | DEFAULT 0 |
| feed_item_id | INTEGER |  | DEFAULT 0 |
| pseudo_id | TEXT | PK | NOT NULL |
| author_name | TEXT |  |  |
| author_first_name | TEXT |  |  |
| author_id | INTEGER |  | DEFAULT 0 |
| title | TEXT |  |  |
| text | TEXT |  |  |
| excerpt | TEXT |  |  |
| format | TEXT |  |  |
| url | TEXT |  |  |
| short_url | TEXT |  |  |
| blog_name | TEXT |  |  |
| blog_url | TEXT |  |  |
| blog_image_url | TEXT |  |  |
| featured_image | TEXT |  |  |
| featured_video | TEXT |  |  |
| post_avatar | TEXT |  |  |
| score | REAL |  | DEFAULT 0 |
| date_published | TEXT |  |  |
| date_liked | TEXT |  |  |
| date_tagged | TEXT |  |  |
| num_replies | INTEGER |  | DEFAULT 0 |
| num_likes | INTEGER |  | DEFAULT 0 |
| is_liked | INTEGER |  | DEFAULT 0 |
| is_followed | INTEGER |  | DEFAULT 0 |
| is_comments_open | INTEGER |  | DEFAULT 0 |
| is_external | INTEGER |  | DEFAULT 0 |
| is_private | INTEGER |  | DEFAULT 0 |
| is_videopress | INTEGER |  | DEFAULT 0 |
| is_jetpack | INTEGER |  | DEFAULT 0 |
| primary_tag | TEXT |  |  |
| secondary_tag | TEXT |  |  |
| attachments_json | TEXT |  |  |
| discover_json | TEXT |  |  |
| xpost_post_id | INTEGER |  | DEFAULT 0 |
| xpost_blog_id | INTEGER |  | DEFAULT 0 |
| railcar_json | TEXT |  |  |
| tag_name | TEXT | PK | NOT NULL, COLLATE NOCASE |
| tag_type | INTEGER | PK | DEFAULT 0 |
| has_gap_marker | INTEGER |  | DEFAULT 0 |
| card_type | TEXT |  |  |
| use_excerpt | INTEGER |  | DEFAULT 0 |
| is_bookmarked | INTEGER |  | DEFAULT 0 |
| is_private_atomic | INTEGER |  | DEFAULT 0 |
| tags | TEXT |  |  |
| organization_id | INTEGER |  | DEFAULT 0 |
| is_seen | INTEGER |  | DEFAULT 0 |
| is_seen_supported | INTEGER |  | DEFAULT 0 |
| author_blog_id | INTEGER |  | DEFAULT 0 |
| author_blog_url | TEXT |  |  |

#### `tbl_search_suggestions`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| query_string | TEXT |  | NOT NULL, COLLATE NOCASE |
| date_used | TEXT |  |  |

#### `tbl_tags`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| tag_slug | TEXT | PK | COLLATE NOCASE |
| tag_display_name | TEXT |  | COLLATE NOCASE |
| tag_title | TEXT |  | COLLATE NOCASE |
| tag_type | INTEGER | PK | DEFAULT 0 |
| endpoint | TEXT |  |  |
| date_updated | TEXT |  |  |

#### `tbl_thumbnails`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| full_url | TEXT | PK | COLLATE NOCASE |
| thumbnail_url | TEXT |  | NOT NULL |
| post_id | INTEGER |  | DEFAULT 0 |

#### `tbl_users`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| user_id | INTEGER | PK |  |
| blog_id | INTEGER |  | DEFAULT 0 |
| user_name | TEXT |  |  |
| display_name | TEXT |  | COLLATE NOCASE |
| url | TEXT |  |  |
| profile_url | TEXT |  |  |
| avatar_url | TEXT |  |  |
