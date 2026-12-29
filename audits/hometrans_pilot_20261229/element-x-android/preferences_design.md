# Preferences

## Preferences 相关键

### `elementx_preferences`

| 键 | 类型 | 默认值 |
|---|---|---|
| developerMode | Boolean | DEBUG构建为true，其他为false |
| elementCallBaseUrl | String | null |
| theme | String | null |
| hideInviteAvatars | Boolean | null |
| otherAccountsExpanded | Boolean | true |
| timelineMediaPreviewValue | String | null |
| liveLocationMinimumDistanceUpdate | Int | 10 |
| logLevel | String | DEBUG为TRACE，NIGHTLY为DEBUG，RELEASE为INFO |
| traceLogPacks | String | 空集合 |
| homeserverHistory | String | 空列表 |
| notificationMessageSoundUri | String | null |
| notificationMessageSoundChannelVersion | Int | 0 |
| notificationMessageSoundDisplayName | String | null |
| notificationCallRingtoneUri | String | null |
| notificationCallRingtoneChannelVersion | Int | 0 |
| notificationCallRingtoneDisplayName | String | null |

### `session_${hashedUserId}_preferences`

| 键 | 类型 | 默认值 |
|---|---|---|
| sharePresence | Boolean | true |
| sendPublicReadReceipts | Boolean | true |
| renderReadReceipts | Boolean | true |
| sendTypingNotifications | Boolean | true |
| renderTypingNotifications | Boolean | true |
| skipSessionVerification | Boolean | false |
| compressMedia | Boolean | true |
| compressMediaPreset | String | STANDARD |

### `elementx_announcement`

| 键 | 类型 | 默认值 |
|---|---|---|
| spaceAnnouncement | Int | 2 |
| newNotificationSound | Int | 2 |

### `session_${hashedUserId}_seen-invites`

| 键 | 类型 | 默认值 |
|---|---|---|
| seenInvites | StringSet | 空集合 |

### `location_${sessionId.value.hash().take(16)}`

| 键 | 类型 | 默认值 |
|---|---|---|
| live_location_disclaimer_accepted | Boolean | false |
| live_location_expiries | StringSet | 空集合 |

### `pin_code_store`

| 键 | 类型 | 默认值 |
|---|---|---|
| encoded_pin_code | String | null |
| remaining_pin_code_attempts | Int | lockScreenConfig.maxPinCodeAttemptsBeforeLogout |
| biometric_unlock_enabled | Boolean | false |

### `elementx_migration`

| 键 | 类型 | 默认值 |
|---|---|---|
| applicationMigrationVersion | Int | -1 |

### `elementx_crash`

| 键 | 类型 | 默认值 |
|---|---|---|
| appHasCrashed | Boolean | false |
| crashData | String | "" |

### `elementx_rageshake`

| 键 | 类型 | 默认值 |
|---|---|---|
| enabled | Boolean | false |
| sensitivity | Float | 0.5 |

### `elementx_featureflag`

| 键 | 类型 | 默认值 |
|---|---|---|
| ${feature.key} | Boolean | feature.defaultValue(buildMeta) |

### `full_screen_intent_permissions`

| 键 | 类型 | 默认值 |
|---|---|---|
| PREF_KEY_FULL_SCREEN_INTENT_BANNER_DISMISSED | Boolean | false |

### `permissions_store`

| 键 | 类型 | 默认值 |
|---|---|---|
| ${permission}_asked | Boolean | false |
| ${permission}_denied | Boolean | false |

### `push_store`

| 键 | 类型 | 默认值 |
|---|---|---|
| push_counter | Int | 0 |
| battery_optimization_banner_state | Int | 0 |

### `push_store_${userId.value.hash().take(16)}`

| 键 | 类型 | 默认值 |
|---|---|---|
| pushProviderName | String | null |
| currentPushKey | String | null |
| notificationEnabled | Boolean | true |
| ignoreRegistrationError | Boolean | false |

### `push_client_secret_store`

| 键 | 类型 | 默认值 |
|---|---|---|
| ${userId.value} | String | null |

### `elementx_voice_player`

| 键 | 类型 | 默认值 |
|---|---|---|
| playback_speed_index | Int | 0 |

### `vector_analytics`

| 键 | 类型 | 默认值 |
|---|---|---|
| user_consent | Boolean | false |
| did_ask_user_consent | Boolean | false |
| analytics_id | String | "" |
