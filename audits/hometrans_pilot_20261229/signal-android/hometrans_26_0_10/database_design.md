# database_design

## 存储总览

| 数据库 | 用途 |
|---|---|
| ContactIndexDatabase | 确定性检查恢复的源数据库 |
| LocalMetricsDatabase | 确定性检查恢复的源数据库 |
| LogDatabase | 确定性检查恢复的源数据库 |
| SignalDatabase | 确定性检查恢复的源数据库 |
| SpinnerServer | 确定性检查恢复的源数据库 |
| V149_LegacyMigrations | 确定性检查恢复的源数据库 |
| V154_PniSignaturesMigration | 确定性检查恢复的源数据库 |
| V166_ThreadAndMessageForeignKeys | 确定性检查恢复的源数据库 |
| V169_EmojiSearchIndexRank | 确定性检查恢复的源数据库 |
| V170_CallTableMigration | 确定性检查恢复的源数据库 |
| V171_ThreadForeignKeyFix | 确定性检查恢复的源数据库 |
| V172_GroupMembershipMigration | 确定性检查恢复的源数据库 |
| V174_ReactionForeignKeyMigration | 确定性检查恢复的源数据库 |
| V177_MessageSendLogTableCleanupMigration | 确定性检查恢复的源数据库 |
| V182_CallTableMigration | 确定性检查恢复的源数据库 |
| V183_CallLinkTableMigration | 确定性检查恢复的源数据库 |
| V184_CallLinkReplaceIndexMigration | 确定性检查恢复的源数据库 |
| V185_MessageRecipientsAndEditMessageMigration | 确定性检查恢复的源数据库 |
| V188_FixMessageRecipientsAndEditMessageMigration | 确定性检查恢复的源数据库 |
| V189_CreateCallLinkTableColumnsAndRebuildFKReference | 确定性检查恢复的源数据库 |
| V192_CallLinkTableNullableRootKeys | 确定性检查恢复的源数据库 |
| V194_KyberPreKeyMigration | 确定性检查恢复的源数据库 |
| V195_GroupMemberForeignKeyMigration | 确定性检查恢复的源数据库 |
| V196_BackCallLinksWithRecipientV2 | 确定性检查恢复的源数据库 |
| V201_RecipientTableValidations | 确定性检查恢复的源数据库 |
| V204_GroupForeignKeyMigration | 确定性检查恢复的源数据库 |
| V212_RemoveDistributionListUniqueConstraint | 确定性检查恢复的源数据库 |
| V215_RemoveAttachmentUniqueId | 确定性检查恢复的源数据库 |
| V220_PreKeyConstraints | 确定性检查恢复的源数据库 |
| V228_AddNameCollisionTables | 确定性检查恢复的源数据库 |
| V232_CreateInAppPaymentTable | 确定性检查恢复的源数据库 |
| V233_FixInAppPaymentTableDefaultNotifiedValue | 确定性检查恢复的源数据库 |
| V253_CreateChatFolderTables | 确定性检查恢复的源数据库 |
| V254_AddChatFolderConstraint | 确定性检查恢复的源数据库 |
| V257_CreateBackupMediaSyncTable | 确定性检查恢复的源数据库 |
| V263_InAppPaymentsSubscriberTableRebuild | 确定性检查恢复的源数据库 |
| V266_UniqueThreadPinOrder | 确定性检查恢复的源数据库 |
| V276_AttachmentCdnDefaultValueMigration | 确定性检查恢复的源数据库 |
| V277_AddNotificationProfileStorageSync | 确定性检查恢复的源数据库 |
| V278_BackupSnapshotTableVersions | 确定性检查恢复的源数据库 |
| V279_AddNotificationProfileForeignKey | 确定性检查恢复的源数据库 |
| V280_RemoveAttachmentIv | 确定性检查恢复的源数据库 |
| V292_AddPollTables | 确定性检查恢复的源数据库 |
| V294_RemoveLastResortKeyTupleColumnConstraintMigration | 确定性检查恢复的源数据库 |
| V295_AddLastRestoreKeyTypeTableIfMissingMigration | 确定性检查恢复的源数据库 |
| V296_RemovePollVoteConstraint | 确定性检查恢复的源数据库 |
| V299_AddAttachmentMetadataTable | 确定性检查恢复的源数据库 |
| V312_RefactorNameCollisionTables | 确定性检查恢复的源数据库 |
| V322_NormalizeStickerTable | 确定性检查恢复的源数据库 |
| signal-jobmanager.db | 确定性检查恢复的源数据库 |
| signal-megaphone.db | 确定性检查恢复的源数据库 |

## 数据库表

### `ContactIndexDatabase`

#### `$STAGING_TABLE_NAME`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| $SORT_RANK | INTEGER |  | NOT NULL |
| $SORT_KEY | BLOB |  | NOT NULL |
| $TYPE | INTEGER |  | NOT NULL |
| $SECTION | TEXT |  | NOT NULL |
| $DISPLAY_NAME | TEXT |  | NOT NULL |
| $SEARCH_TEXT | TEXT |  | NOT NULL |
| $RECIPIENT_ID | INTEGER |  | DEFAULT NULL |
| $LOOKUP_KEY | TEXT |  | DEFAULT NULL |
| $CONTACT_ID | INTEGER |  | DEFAULT NULL |
| $HAS_PERSONAL_NAME | INTEGER |  | NOT NULL, DEFAULT 1 |
| $IS_ORG_ONLY | INTEGER |  | NOT NULL, DEFAULT 0 |
| $HAS_PHOTO | INTEGER |  | NOT NULL, DEFAULT 0 |

#### `$TABLE_NAME`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| $ID | INTEGER | PK |  |
| $TYPE | INTEGER |  | NOT NULL |
| $SECTION | TEXT |  | NOT NULL |
| $DISPLAY_NAME | TEXT |  | NOT NULL |
| $SEARCH_TEXT | TEXT |  | NOT NULL |
| $RECIPIENT_ID | INTEGER |  | DEFAULT NULL |
| $LOOKUP_KEY | TEXT |  | DEFAULT NULL |
| $CONTACT_ID | INTEGER |  | DEFAULT NULL |
| $HAS_PERSONAL_NAME | INTEGER |  | NOT NULL, DEFAULT 1 |
| $IS_ORG_ONLY | INTEGER |  | NOT NULL, DEFAULT 0 |
| $HAS_PHOTO | INTEGER |  | NOT NULL, DEFAULT 0 |

### `LocalMetricsDatabase`

#### `$TABLE_NAME`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| $ID | INTEGER | PK |  |
| $CREATED_AT | INTEGER |  | NOT NULL |
| $EVENT_ID | TEXT |  | NOT NULL |
| $EVENT_NAME | TEXT |  | NOT NULL |
| $SPLIT_NAME | TEXT |  | NOT NULL |
| $DURATION | INTEGER |  | NOT NULL |

### `LogDatabase`

#### `$TABLE_NAME`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| $ID | INTEGER | PK |  |
| $CREATED_AT | INTEGER |  |  |
| $KEEP_LONGER | INTEGER |  | DEFAULT 0 |
| $BODY | TEXT |  |  |
| $SIZE | INTEGER |  |  |

#### `anr`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| created_at | INTEGER |  | NOT NULL |
| thread_dump | TEXT |  | NOT NULL |

#### `crash`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| created_at | INTEGER |  |  |
| name | TEXT |  |  |
| message | TEXT |  |  |
| stack_trace | TEXT |  |  |
| last_prompted_at | INTEGER |  |  |

#### `issue`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| created_at | INTEGER |  | NOT NULL |
| app_version | TEXT |  | NOT NULL |
| name | TEXT |  | NOT NULL |
| description | TEXT |  | NOT NULL |
| stack_trace | TEXT |  |  |
| priority | INTEGER |  | NOT NULL |
| duration | INTEGER |  |  |

#### `log`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| created_at | INTEGER |  |  |
| keep_longer | INTEGER |  | DEFAULT 0 |
| body | TEXT |  |  |
| size | INTEGER |  |  |

### `SignalDatabase`

#### `$TABLE_NAME`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| $ID | INTEGER | PK |  |
| $PLAINTEXT_HASH | TEXT |  | NOT NULL |
| $LOCAL_BACKUP_KEY | BLOB |  | DEFAULT NULL |

### `SpinnerServer`

#### `$name`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| <br/> | + fieldStrings.joinToString("") + " |  |  |

### `V149_LegacyMigrations`

#### `avatar_picker`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| last_used | INTEGER |  | DEFAULT 0 |
| group_id | TEXT |  | DEFAULT NULL |
| avatar | BLOB |  | NOT NULL |

#### `cds`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| e164 | TEXT |  | NOT NULL, UNIQUE |
| last_seen_at | INTEGER |  | DEFAULT 0 |

#### `chat_colors`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| chat_colors | BLOB |  |  |

#### `constraint_spec`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| job_spec_id | TEXT |  |  |
| factory_key | TEXT |  |  |

#### `dependency_spec`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| job_spec_id | TEXT |  |  |
| depends_on_job_spec_id | TEXT |  |  |

#### `distribution_list`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| name | TEXT |  | NOT NULL, UNIQUE |
| distribution_id | TEXT |  | NOT NULL, UNIQUE |
| recipient_id | INTEGER | FK -> recipient._id | UNIQUE, ON DELETE CASCADE |

#### `distribution_list_member`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| list_id | INTEGER | FK -> distribution_list._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER |  | NOT NULL |

#### `distribution_list_member_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| list_id | INTEGER | FK -> distribution_list._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL |
| privacy_mode | INTEGER |  | DEFAULT 0 |

#### `donation_receipt`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| receipt_type | TEXT |  | NOT NULL |
| receipt_date | INTEGER |  | NOT NULL |
| amount | TEXT |  | NOT NULL |
| currency | TEXT |  | NOT NULL |
| subscription_level | INTEGER |  | NOT NULL |

#### `group_call_ring`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| ring_id | INTEGER |  | UNIQUE |
| date_received | INTEGER |  |  |
| ring_state | INTEGER |  |  |

#### `identities_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| address | TEXT |  | NOT NULL, UNIQUE |
| identity_key | TEXT |  |  |
| first_use | INTEGER |  | DEFAULT 0 |
| timestamp | INTEGER |  | DEFAULT 0 |
| verified | INTEGER |  | DEFAULT 0 |
| nonblocking_approval | INTEGER |  | DEFAULT 0 |

#### `job_spec`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| job_spec_id | TEXT |  | UNIQUE |
| factory_key | TEXT |  |  |
| queue_key | TEXT |  |  |
| create_time | INTEGER |  |  |
| next_run_attempt_time | INTEGER |  |  |
| run_attempt | INTEGER |  |  |
| max_attempts | INTEGER |  |  |
| max_backoff | INTEGER |  |  |
| max_instances | INTEGER |  |  |
| lifespan | INTEGER |  |  |
| serialized_data | TEXT |  |  |
| is_running | INTEGER |  |  |

#### `key_value`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| key | TEXT |  | UNIQUE |
| value | TEXT |  |  |
| type | INTEGER |  |  |

#### `megaphone`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| event | TEXT |  | UNIQUE |
| seen_count | INTEGER |  |  |
| last_seen | INTEGER |  |  |
| finished | INTEGER |  |  |

#### `mention`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| thread_id | INTEGER |  |  |
| message_id | INTEGER |  |  |
| recipient_id | INTEGER |  |  |
| range_start | INTEGER |  |  |
| range_length | INTEGER |  |  |

#### `message_send_log`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| date_sent | INTEGER |  | NOT NULL |
| content | BLOB |  | NOT NULL |
| related_message_id | INTEGER |  | DEFAULT -1 |
| is_related_message_mms | INTEGER |  | DEFAULT 0 |
| content_hint | INTEGER |  | NOT NULL |
| group_id | BLOB |  | DEFAULT NULL |

#### `message_send_log_recipients`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| message_send_log_id | INTEGER | FK -> message_send_log._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER |  | NOT NULL |
| device | INTEGER |  | NOT NULL |

#### `mms_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| thread_id | INTEGER |  |  |
| date | INTEGER |  |  |
| date_received | INTEGER |  |  |
| date_server | INTEGER |  | DEFAULT -1 |
| msg_box | INTEGER |  |  |
| read | INTEGER |  | DEFAULT 0 |
| body | TEXT |  |  |
| part_count | INTEGER |  |  |
| ct_l | TEXT |  |  |
| address | INTEGER |  |  |
| address_device_id | INTEGER |  |  |
| exp | INTEGER |  |  |
| m_type | INTEGER |  |  |
| m_size | INTEGER |  |  |
| st | INTEGER |  |  |
| tr_id | TEXT |  |  |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| mismatched_identities | TEXT |  | DEFAULT NULL |
| network_failures | TEXT |  | DEFAULT NULL |
| subscription_id | INTEGER |  | DEFAULT -1 |
| expires_in | INTEGER |  | DEFAULT 0 |
| expire_started | INTEGER |  | DEFAULT 0 |
| notified | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| quote_id | INTEGER |  | DEFAULT 0 |
| quote_author | TEXT |  |  |
| quote_body | TEXT |  |  |
| quote_attachment | INTEGER |  | DEFAULT -1 |
| quote_missing | INTEGER |  | DEFAULT 0 |
| quote_mentions | BLOB |  | DEFAULT NULL |
| shared_contacts | TEXT |  |  |
| unidentified | INTEGER |  | DEFAULT 0 |
| previews | TEXT |  |  |
| reveal_duration | INTEGER |  | DEFAULT 0 |
| reactions | BLOB |  | DEFAULT NULL |
| reactions_unread | INTEGER |  | DEFAULT 0 |
| reactions_last_seen | INTEGER |  | DEFAULT -1 |
| remote_deleted | INTEGER |  | DEFAULT 0 |
| mentions_self | INTEGER |  | DEFAULT 0 |
| notified_timestamp | INTEGER |  | DEFAULT 0 |
| viewed_receipt_count | INTEGER |  | DEFAULT 0 |
| server_guid | TEXT |  | DEFAULT NULL |

#### `msl_message`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| payload_id | INTEGER | FK -> msl_payload._id | NOT NULL, ON DELETE CASCADE |
| message_id | INTEGER |  | NOT NULL |
| is_mms | INTEGER |  | NOT NULL |

#### `msl_payload`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| date_sent | INTEGER |  | NOT NULL |
| content | BLOB |  | NOT NULL |
| content_hint | INTEGER |  | NOT NULL |

#### `msl_recipient`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| payload_id | INTEGER | FK -> msl_payload._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER |  | NOT NULL |
| device | INTEGER |  | NOT NULL |

#### `notification_profile`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| name | TEXT |  | NOT NULL, UNIQUE |
| emoji | TEXT |  | NOT NULL |
| color | TEXT |  | NOT NULL |
| created_at | INTEGER |  | NOT NULL |
| allow_all_calls | INTEGER |  | NOT NULL, DEFAULT 0 |
| allow_all_mentions | INTEGER |  | NOT NULL, DEFAULT 0 |

#### `notification_profile_allowed_members`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| notification_profile_id | INTEGER | FK -> notification_profile._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER |  | NOT NULL |

#### `notification_profile_schedule`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| notification_profile_id | INTEGER | FK -> notification_profile._id | NOT NULL, ON DELETE CASCADE |
| enabled | INTEGER |  | NOT NULL, DEFAULT 0 |
| start | INTEGER |  | NOT NULL |
| end | INTEGER |  | NOT NULL |
| days_enabled | TEXT |  | NOT NULL |

#### `one_time_prekeys`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| key_id | INTEGER |  | UNIQUE |
| public_key | TEXT |  | NOT NULL |
| private_key | TEXT |  | NOT NULL |

#### `one_time_prekeys_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| account_id | TEXT |  | NOT NULL |
| key_id | INTEGER |  |  |
| public_key | TEXT |  | NOT NULL |
| private_key | TEXT |  | NOT NULL |

#### `payments`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| uuid | TEXT |  | DEFAULT NULL |
| recipient | INTEGER |  | DEFAULT 0 |
| recipient_address | TEXT |  | DEFAULT NULL |
| timestamp | INTEGER |  |  |
| note | TEXT |  | DEFAULT NULL |
| direction | INTEGER |  |  |
| state | INTEGER |  |  |
| failure_reason | INTEGER |  |  |
| amount | BLOB |  | NOT NULL |
| fee | BLOB |  | NOT NULL |
| transaction_record | BLOB |  | DEFAULT NULL |
| receipt | BLOB |  | DEFAULT NULL |
| payment_metadata | BLOB |  | DEFAULT NULL |
| receipt_public_key | TEXT |  | DEFAULT NULL |
| block_index | INTEGER |  | DEFAULT 0 |
| block_timestamp | INTEGER |  | DEFAULT 0 |
| seen | INTEGER |  |  |

#### `pending_retry_receipts`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| author | TEXT |  | NOT NULL |
| device | INTEGER |  | NOT NULL |
| sent_timestamp | INTEGER |  | NOT NULL |
| received_timestamp | TEXT |  | NOT NULL |
| thread_id | INTEGER |  | NOT NULL |

#### `reaction`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| message_id | INTEGER |  | NOT NULL |
| is_mms | INTEGER |  | NOT NULL |
| author_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| emoji | TEXT |  | NOT NULL |
| date_sent | INTEGER |  | NOT NULL |
| date_received | INTEGER |  | NOT NULL |

#### `remapped_recipients`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| old_id | INTEGER |  | UNIQUE |
| new_id | INTEGER |  |  |

#### `remapped_threads`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| old_id | INTEGER |  | UNIQUE |
| new_id | INTEGER |  |  |

#### `remote_megaphone`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| uuid | TEXT |  | NOT NULL, UNIQUE |
| priority | INTEGER |  | NOT NULL |
| countries | TEXT |  |  |
| minimum_version | INTEGER |  | NOT NULL |
| dont_show_before | INTEGER |  | NOT NULL |
| dont_show_after | INTEGER |  | NOT NULL |
| show_for_days | INTEGER |  | NOT NULL |
| conditional_id | TEXT |  |  |
| primary_action_id | TEXT |  |  |
| secondary_action_id | TEXT |  |  |
| image_url | TEXT |  |  |
| image_uri | TEXT |  | DEFAULT NULL |
| title | TEXT |  | NOT NULL |
| body | TEXT |  | NOT NULL |
| primary_action_text | TEXT |  |  |
| secondary_action_text | TEXT |  |  |
| shown_at | INTEGER |  | DEFAULT 0 |
| finished_at | INTEGER |  | DEFAULT 0 |

#### `sender_key_shared`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| distribution_id | TEXT |  | NOT NULL |
| address | TEXT |  | NOT NULL |
| device | INTEGER |  | NOT NULL |

#### `sender_keys`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| recipient_id | INTEGER |  | NOT NULL |
| device | INTEGER |  | NOT NULL |
| distribution_id | TEXT |  | NOT NULL |
| record | BLOB |  | NOT NULL |
| created_at | INTEGER |  | NOT NULL |

#### `sender_keys_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| address | TEXT |  | NOT NULL |
| device | INTEGER |  | NOT NULL |
| distribution_id | TEXT |  | NOT NULL |
| record | BLOB |  | NOT NULL |
| created_at | INTEGER |  | NOT NULL |

#### `sessions`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| address | TEXT |  | NOT NULL |
| device | INTEGER |  | NOT NULL |
| record | BLOB |  | NOT NULL |

#### `sessions_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| address | TEXT |  | NOT NULL |
| device | INTEGER |  | NOT NULL |
| record | BLOB |  | NOT NULL |

#### `signed_prekeys`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| key_id | INTEGER |  | UNIQUE |
| public_key | TEXT |  | NOT NULL |
| private_key | TEXT |  | NOT NULL |
| signature | TEXT |  | NOT NULL |
| timestamp | INTEGER |  | DEFAULT 0 |

#### `signed_prekeys_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| account_id | TEXT |  | NOT NULL |
| key_id | INTEGER |  |  |
| public_key | TEXT |  | NOT NULL |
| private_key | TEXT |  | NOT NULL |
| signature | TEXT |  | NOT NULL |
| timestamp | INTEGER |  | DEFAULT 0 |

#### `sms_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| thread_id | INTEGER |  |  |
| address | INTEGER |  |  |
| address_device_id | INTEGER |  | DEFAULT 1 |
| person | INTEGER |  |  |
| date | INTEGER |  |  |
| date_sent | INTEGER |  |  |
| date_server | INTEGER |  | DEFAULT -1 |
| protocol | INTEGER |  |  |
| read | INTEGER |  | DEFAULT 0 |
| status | INTEGER |  | DEFAULT -1 |
| type | INTEGER |  |  |
| reply_path_present | INTEGER |  |  |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| subject | TEXT |  |  |
| body | TEXT |  |  |
| mismatched_identities | TEXT |  | DEFAULT NULL |
| service_center | TEXT |  |  |
| subscription_id | INTEGER |  | DEFAULT -1 |
| expires_in | INTEGER |  | DEFAULT 0 |
| expire_started | INTEGER |  | DEFAULT 0 |
| notified | UNKNOWN |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| unidentified | INTEGER |  | DEFAULT 0 |
| reactions | BLOB |  | DEFAULT NULL |
| reactions_unread | INTEGER |  | DEFAULT 0 |
| reactions_last_seen | INTEGER |  | DEFAULT -1 |
| remote_deleted | INTEGER |  | DEFAULT 0 |
| notified_timestamp | INTEGER |  | DEFAULT 0 |
| server_guid | TEXT |  | DEFAULT NULL |

#### `sticker`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| pack_id | TEXT |  | NOT NULL |
| pack_key | TEXT |  | NOT NULL |
| pack_title | TEXT |  | NOT NULL |
| pack_author | TEXT |  | NOT NULL |
| sticker_id | INTEGER |  |  |
| cover | INTEGER |  |  |
| emoji | TEXT |  | NOT NULL |
| last_used | INTEGER |  |  |
| installed | INTEGER |  |  |
| file_path | TEXT |  | NOT NULL |
| file_length | INTEGER |  |  |
| file_random | BLOB |  |  |

#### `storage_key`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| type | INTEGER |  |  |
| key | TEXT |  | UNIQUE |

#### `story_sends`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| message_id | INTEGER | FK -> mms._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| sent_timestamp | INTEGER |  | NOT NULL |
| allows_replies | INTEGER |  | NOT NULL |

#### `story_sends_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| message_id | INTEGER | FK -> mms._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| sent_timestamp | INTEGER |  | NOT NULL |
| allows_replies | INTEGER |  | NOT NULL |
| distribution_id | TEXT | FK -> distribution_list.distribution_id | NOT NULL, ON DELETE CASCADE |

#### `thread_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date | INTEGER |  | DEFAULT 0 |
| thread_recipient_id | INTEGER |  |  |
| message_count | INTEGER |  | DEFAULT 0 |
| snippet | TEXT |  |  |
| snippet_charset | INTEGER |  | DEFAULT 0 |
| snippet_type | INTEGER |  | DEFAULT 0 |
| snippet_uri | TEXT |  | DEFAULT NULL |
| snippet_content_type | INTEGER |  | DEFAULT NULL |
| snippet_extras | TEXT |  | DEFAULT NULL |
| read | INTEGER |  | DEFAULT 1 |
| type | INTEGER |  | DEFAULT 0 |
| error | INTEGER |  | DEFAULT 0 |
| archived | INTEGER |  | DEFAULT 0 |
| status | INTEGER |  | DEFAULT 0 |
| expires_in | INTEGER |  | DEFAULT 0 |
| last_seen | INTEGER |  | DEFAULT 0 |
| has_sent | INTEGER |  | DEFAULT 0 |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| unread_count | INTEGER |  | DEFAULT 0 |
| last_scrolled | INTEGER |  | DEFAULT 0 |
| pinned | INTEGER |  | DEFAULT 0 |

### `V154_PniSignaturesMigration`

#### `pending_pni_signature_message`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| sent_timestamp | INTEGER |  | NOT NULL |
| device_id | INTEGER |  | NOT NULL |

### `V166_ThreadAndMessageForeignKeys`

#### `mms_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date_sent | INTEGER |  | NOT NULL |
| date_received | INTEGER |  | NOT NULL |
| date_server | INTEGER |  | DEFAULT -1 |
| thread_id | INTEGER | FK -> thread._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| recipient_device_id | INTEGER |  |  |
| type | INTEGER |  | NOT NULL |
| body | TEXT |  |  |
| read | INTEGER |  | DEFAULT 0 |
| ct_l | TEXT |  |  |
| exp | INTEGER |  |  |
| m_type | INTEGER |  |  |
| m_size | INTEGER |  |  |
| st | INTEGER |  |  |
| tr_id | TEXT |  |  |
| subscription_id | INTEGER |  | DEFAULT -1 |
| receipt_timestamp | INTEGER |  | DEFAULT -1 |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| viewed_receipt_count | INTEGER |  | DEFAULT 0 |
| mismatched_identities | TEXT |  | DEFAULT NULL |
| network_failures | TEXT |  | DEFAULT NULL |
| expires_in | INTEGER |  | DEFAULT 0 |
| expire_started | INTEGER |  | DEFAULT 0 |
| notified | INTEGER |  | DEFAULT 0 |
| quote_id | INTEGER |  | DEFAULT 0 |
| quote_author | INTEGER |  | DEFAULT 0 |
| quote_body | TEXT |  | DEFAULT NULL |
| quote_missing | INTEGER |  | DEFAULT 0 |
| quote_mentions | BLOB |  | DEFAULT NULL |
| quote_type | INTEGER |  | DEFAULT 0 |
| shared_contacts | TEXT |  | DEFAULT NULL |
| unidentified | INTEGER |  | DEFAULT 0 |
| link_previews | TEXT |  | DEFAULT NULL |
| view_once | INTEGER |  | DEFAULT 0 |
| reactions_unread | INTEGER |  | DEFAULT 0 |
| reactions_last_seen | INTEGER |  | DEFAULT -1 |
| remote_deleted | INTEGER |  | DEFAULT 0 |
| mentions_self | INTEGER |  | DEFAULT 0 |
| notified_timestamp | INTEGER |  | DEFAULT 0 |
| server_guid | TEXT |  | DEFAULT NULL |
| message_ranges | BLOB |  | DEFAULT NULL |
| story_type | INTEGER |  | DEFAULT 0 |
| parent_story_id | INTEGER |  | DEFAULT 0 |
| export_state | BLOB |  | DEFAULT NULL |
| exported | INTEGER |  | DEFAULT 0 |

#### `sms_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date_sent | INTEGER |  | NOT NULL |
| date_received | INTEGER |  | NOT NULL |
| date_server | INTEGER |  | DEFAULT -1 |
| thread_id | INTEGER | FK -> thread._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | UNKNOWN | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| recipient_device_id | INTEGER |  | DEFAULT 1 |
| type | INTEGER |  |  |
| body | TEXT |  |  |
| read | INTEGER |  | DEFAULT 0 |
| status | INTEGER |  | DEFAULT -1 |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| mismatched_identities | TEXT |  | DEFAULT NULL |
| subscription_id | INTEGER |  | DEFAULT -1 |
| expires_in | INTEGER |  | DEFAULT 0 |
| expire_started | INTEGER |  | DEFAULT 0 |
| notified | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| unidentified | INTEGER |  | DEFAULT 0 |
| reactions_unread | INTEGER |  | DEFAULT 0 |
| reactions_last_seen | INTEGER |  | DEFAULT -1 |
| remote_deleted | INTEGER |  | DEFAULT 0 |
| notified_timestamp | INTEGER |  | DEFAULT 0 |
| server_guid | TEXT |  | DEFAULT NULL |
| receipt_timestamp | INTEGER |  | DEFAULT -1 |
| export_state | BLOB |  | DEFAULT NULL |
| exported | INTEGER |  | DEFAULT 0 |

#### `thread_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date | INTEGER |  | DEFAULT 0 |
| meaningful_messages | INTEGER |  | DEFAULT 0 |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, UNIQUE, ON DELETE CASCADE |
| read | INTEGER |  | DEFAULT 1 |
| type | INTEGER |  | DEFAULT 0 |
| error | INTEGER |  | DEFAULT 0 |
| snippet | TEXT |  |  |
| snippet_type | INTEGER |  | DEFAULT 0 |
| snippet_uri | TEXT |  | DEFAULT NULL |
| snippet_content_type | TEXT |  | DEFAULT NULL |
| snippet_extras | TEXT |  | DEFAULT NULL |
| unread_count | INTEGER |  | DEFAULT 0 |
| archived | INTEGER |  | DEFAULT 0 |
| status | INTEGER |  | DEFAULT 0 |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| expires_in | INTEGER |  | DEFAULT 0 |
| last_seen | INTEGER |  | DEFAULT 0 |
| has_sent | INTEGER |  | DEFAULT 0 |
| last_scrolled | INTEGER |  | DEFAULT 0 |
| pinned | INTEGER |  | DEFAULT 0 |
| unread_self_mention_count | INTEGER |  | DEFAULT 0 |

### `V169_EmojiSearchIndexRank`

#### `emoji_search_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| label | TEXT |  | NOT NULL |
| emoji | TEXT |  | NOT NULL |
| rank | INTEGER |  | DEFAULT ${Int.MAX_VALUE} |

### `V170_CallTableMigration`

#### `call`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| call_id | INTEGER |  | NOT NULL, UNIQUE |
| message_id | INTEGER | FK -> mms._id | NOT NULL, ON DELETE CASCADE |
| peer | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| direction | INTEGER |  | NOT NULL |
| event | INTEGER |  | NOT NULL |

### `V171_ThreadForeignKeyFix`

#### `thread_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date | INTEGER |  | DEFAULT 0 |
| meaningful_messages | INTEGER |  | DEFAULT 0 |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, UNIQUE, ON DELETE CASCADE |
| read | INTEGER |  | DEFAULT 1 |
| type | INTEGER |  | DEFAULT 0 |
| error | INTEGER |  | DEFAULT 0 |
| snippet | TEXT |  |  |
| snippet_type | INTEGER |  | DEFAULT 0 |
| snippet_uri | TEXT |  | DEFAULT NULL |
| snippet_content_type | TEXT |  | DEFAULT NULL |
| snippet_extras | TEXT |  | DEFAULT NULL |
| unread_count | INTEGER |  | DEFAULT 0 |
| archived | INTEGER |  | DEFAULT 0 |
| status | INTEGER |  | DEFAULT 0 |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| expires_in | INTEGER |  | DEFAULT 0 |
| last_seen | INTEGER |  | DEFAULT 0 |
| has_sent | INTEGER |  | DEFAULT 0 |
| last_scrolled | INTEGER |  | DEFAULT 0 |
| pinned | INTEGER |  | DEFAULT 0 |
| unread_self_mention_count | INTEGER |  | DEFAULT 0 |

### `V172_GroupMembershipMigration`

#### `group_membership`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| group_id | TEXT |  | NOT NULL |
| recipient_id | INTEGER |  | NOT NULL |

### `V174_ReactionForeignKeyMigration`

#### `reaction_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| message_id | INTEGER | FK -> mms._id | NOT NULL, ON DELETE CASCADE |
| author_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| emoji | TEXT |  | NOT NULL |
| date_sent | INTEGER |  | NOT NULL |
| date_received | INTEGER |  | NOT NULL |

### `V177_MessageSendLogTableCleanupMigration`

#### `msl_message_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| payload_id | INTEGER | FK -> msl_payload._id | NOT NULL, ON DELETE CASCADE |
| message_id | INTEGER |  | NOT NULL |

### `V182_CallTableMigration`

#### `call_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| call_id | INTEGER |  | NOT NULL, UNIQUE |
| message_id | INTEGER | FK -> TABLE_NAME}.ID} | DEFAULT NULL, ON DELETE SET NULL |
| peer | INTEGER | FK -> TABLE_NAME}.ID} | DEFAULT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| direction | INTEGER |  | NOT NULL |
| event | INTEGER |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| ringer | INTEGER |  | DEFAULT NULL |
| deletion_timestamp | INTEGER |  | DEFAULT 0 |

### `V183_CallLinkTableMigration`

#### `call_link`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |

#### `call_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| call_id | INTEGER |  | NOT NULL |
| message_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE SET NULL |
| peer | INTEGER | FK -> recipient._id | DEFAULT NULL, ON DELETE CASCADE |
| call_link | INTEGER | FK -> call_link._id | DEFAULT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| direction | INTEGER |  | NOT NULL |
| event | INTEGER |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| ringer | INTEGER |  | DEFAULT NULL |
| deletion_timestamp | INTEGER |  | DEFAULT 0 |

### `V184_CallLinkReplaceIndexMigration`

#### `call_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| call_id | INTEGER |  | NOT NULL |
| message_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE SET NULL |
| peer | INTEGER | FK -> recipient._id | DEFAULT NULL, ON DELETE CASCADE |
| call_link | INTEGER | FK -> call_link._id | DEFAULT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| direction | INTEGER |  | NOT NULL |
| event | INTEGER |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| ringer | INTEGER |  | DEFAULT NULL |
| deletion_timestamp | INTEGER |  | DEFAULT 0 |

### `V185_MessageRecipientsAndEditMessageMigration`

#### `message_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date_sent | INTEGER |  | NOT NULL |
| date_received | INTEGER |  | NOT NULL |
| date_server | INTEGER |  | DEFAULT -1 |
| thread_id | INTEGER | FK -> thread._id | NOT NULL, ON DELETE CASCADE |
| from_recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| from_device_id | INTEGER |  |  |
| to_recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| body | TEXT |  |  |
| read | INTEGER |  | DEFAULT 0 |
| ct_l | TEXT |  |  |
| exp | INTEGER |  |  |
| m_type | INTEGER |  |  |
| m_size | INTEGER |  |  |
| st | INTEGER |  |  |
| tr_id | TEXT |  |  |
| subscription_id | INTEGER |  | DEFAULT -1 |
| receipt_timestamp | INTEGER |  | DEFAULT -1 |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| viewed_receipt_count | INTEGER |  | DEFAULT 0 |
| mismatched_identities | TEXT |  | DEFAULT NULL |
| network_failures | TEXT |  | DEFAULT NULL |
| expires_in | INTEGER |  | DEFAULT 0 |
| expire_started | INTEGER |  | DEFAULT 0 |
| notified | INTEGER |  | DEFAULT 0 |
| quote_id | INTEGER |  | DEFAULT 0 |
| quote_author | INTEGER |  | DEFAULT 0 |
| quote_body | TEXT |  | DEFAULT NULL |
| quote_missing | INTEGER |  | DEFAULT 0 |
| quote_mentions | BLOB |  | DEFAULT NULL |
| quote_type | INTEGER |  | DEFAULT 0 |
| shared_contacts | TEXT |  | DEFAULT NULL |
| unidentified | INTEGER |  | DEFAULT 0 |
| link_previews | TEXT |  | DEFAULT NULL |
| view_once | INTEGER |  | DEFAULT 0 |
| reactions_unread | INTEGER |  | DEFAULT 0 |
| reactions_last_seen | INTEGER |  | DEFAULT -1 |
| remote_deleted | INTEGER |  | DEFAULT 0 |
| mentions_self | INTEGER |  | DEFAULT 0 |
| notified_timestamp | INTEGER |  | DEFAULT 0 |
| server_guid | TEXT |  | DEFAULT NULL |
| message_ranges | BLOB |  | DEFAULT NULL |
| story_type | INTEGER |  | DEFAULT 0 |
| parent_story_id | INTEGER |  | DEFAULT 0 |
| export_state | BLOB |  | DEFAULT NULL |
| exported | INTEGER |  | DEFAULT 0 |
| scheduled_date | INTEGER |  | DEFAULT -1 |
| latest_revision_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE CASCADE |
| original_message_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE CASCADE |
| revision_number | INTEGER |  | DEFAULT 0 |

### `V188_FixMessageRecipientsAndEditMessageMigration`

#### `message_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date_sent | INTEGER |  | NOT NULL |
| date_received | INTEGER |  | NOT NULL |
| date_server | INTEGER |  | DEFAULT -1 |
| thread_id | INTEGER | FK -> thread._id | NOT NULL, ON DELETE CASCADE |
| from_recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| from_device_id | INTEGER |  |  |
| to_recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| body | TEXT |  |  |
| read | INTEGER |  | DEFAULT 0 |
| ct_l | TEXT |  |  |
| exp | INTEGER |  |  |
| m_type | INTEGER |  |  |
| m_size | INTEGER |  |  |
| st | INTEGER |  |  |
| tr_id | TEXT |  |  |
| subscription_id | INTEGER |  | DEFAULT -1 |
| receipt_timestamp | INTEGER |  | DEFAULT -1 |
| delivery_receipt_count | INTEGER |  | DEFAULT 0 |
| read_receipt_count | INTEGER |  | DEFAULT 0 |
| viewed_receipt_count | INTEGER |  | DEFAULT 0 |
| mismatched_identities | TEXT |  | DEFAULT NULL |
| network_failures | TEXT |  | DEFAULT NULL |
| expires_in | INTEGER |  | DEFAULT 0 |
| expire_started | INTEGER |  | DEFAULT 0 |
| notified | INTEGER |  | DEFAULT 0 |
| quote_id | INTEGER |  | DEFAULT 0 |
| quote_author | INTEGER |  | DEFAULT 0 |
| quote_body | TEXT |  | DEFAULT NULL |
| quote_missing | INTEGER |  | DEFAULT 0 |
| quote_mentions | BLOB |  | DEFAULT NULL |
| quote_type | INTEGER |  | DEFAULT 0 |
| shared_contacts | TEXT |  | DEFAULT NULL |
| unidentified | INTEGER |  | DEFAULT 0 |
| link_previews | TEXT |  | DEFAULT NULL |
| view_once | INTEGER |  | DEFAULT 0 |
| reactions_unread | INTEGER |  | DEFAULT 0 |
| reactions_last_seen | INTEGER |  | DEFAULT -1 |
| remote_deleted | INTEGER |  | DEFAULT 0 |
| mentions_self | INTEGER |  | DEFAULT 0 |
| notified_timestamp | INTEGER |  | DEFAULT 0 |
| server_guid | TEXT |  | DEFAULT NULL |
| message_ranges | BLOB |  | DEFAULT NULL |
| story_type | INTEGER |  | DEFAULT 0 |
| parent_story_id | INTEGER |  | DEFAULT 0 |
| export_state | BLOB |  | DEFAULT NULL |
| exported | INTEGER |  | DEFAULT 0 |
| scheduled_date | INTEGER |  | DEFAULT -1 |
| latest_revision_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE CASCADE |
| original_message_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE CASCADE |
| revision_number | INTEGER |  | DEFAULT 0 |

### `V189_CreateCallLinkTableColumnsAndRebuildFKReference`

#### `call_link_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| root_key | BLOB |  | NOT NULL |
| room_id | TEXT |  | NOT NULL, UNIQUE |
| admin_key | BLOB |  |  |
| name | TEXT |  | NOT NULL |
| restrictions | INTEGER |  | NOT NULL |
| revoked | INTEGER |  | NOT NULL |
| expiration | INTEGER |  | NOT NULL |
| avatar_color | TEXT |  | NOT NULL |

#### `call_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| call_id | INTEGER |  | NOT NULL |
| message_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE SET NULL |
| peer | INTEGER | FK -> recipient._id | DEFAULT NULL, ON DELETE CASCADE |
| call_link | TEXT | FK -> call_link.room_id | DEFAULT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| direction | INTEGER |  | NOT NULL |
| event | INTEGER |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| ringer | INTEGER |  | DEFAULT NULL |
| deletion_timestamp | INTEGER |  | DEFAULT 0 |

### `V192_CallLinkTableNullableRootKeys`

#### `call_link`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| root_key | BLOB |  |  |
| room_id | TEXT |  | NOT NULL, UNIQUE |
| admin_key | BLOB |  |  |
| name | TEXT |  | NOT NULL |
| restrictions | INTEGER |  | NOT NULL |
| revoked | INTEGER |  | NOT NULL |
| expiration | INTEGER |  | NOT NULL |
| avatar_color | TEXT |  | NOT NULL |

### `V194_KyberPreKeyMigration`

#### `kyber_prekey`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| account_id | TEXT |  | NOT NULL |
| key_id | INTEGER |  | NOT NULL, UNIQUE |
| timestamp | INTEGER |  | NOT NULL |
| last_resort | INTEGER |  | NOT NULL |
| serialized | BLOB |  | NOT NULL |

### `V195_GroupMemberForeignKeyMigration`

#### `group_membership_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| group_id | TEXT |  | NOT NULL |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |

### `V196_BackCallLinksWithRecipientV2`

#### `call_link`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| root_key | BLOB |  |  |
| room_id | TEXT |  | NOT NULL, UNIQUE |
| admin_key | BLOB |  |  |
| name | TEXT |  | NOT NULL |
| restrictions | INTEGER |  | NOT NULL |
| revoked | INTEGER |  | NOT NULL |
| expiration | INTEGER |  | NOT NULL |
| avatar_color | TEXT |  | NOT NULL |
| recipient_id | INTEGER | FK -> recipient._id | UNIQUE, ON DELETE CASCADE |

#### `call_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| call_id | INTEGER |  | NOT NULL |
| message_id | INTEGER | FK -> message._id | DEFAULT NULL, ON DELETE SET NULL |
| peer | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| type | INTEGER |  | NOT NULL |
| direction | INTEGER |  | NOT NULL |
| event | INTEGER |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| ringer | INTEGER |  | DEFAULT NULL |
| deletion_timestamp | INTEGER |  | DEFAULT 0 |

### `V201_RecipientTableValidations`

#### `recipient_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| type | INTEGER |  | DEFAULT 0 |
| e164 | TEXT |  | UNIQUE, DEFAULT NULL |
| aci | TEXT |  | UNIQUE, DEFAULT NULL |
| pni | TEXT |  | UNIQUE, DEFAULT NULL, CHECK (pni LIKE 'PNI:%') |
| username | TEXT |  | UNIQUE, DEFAULT NULL |
| email | TEXT |  | UNIQUE, DEFAULT NULL |
| group_id | TEXT |  | UNIQUE, DEFAULT NULL |
| distribution_list_id | INTEGER |  | DEFAULT NULL |
| call_link_room_id | TEXT |  | DEFAULT NULL |
| registered | INTEGER |  | DEFAULT 0 |
| unregistered_timestamp | INTEGER |  | DEFAULT 0 |
| blocked | INTEGER |  | DEFAULT 0 |
| hidden | INTEGER |  | DEFAULT 0 |
| profile_key | TEXT |  | DEFAULT NULL |
| profile_key_credential | TEXT |  | DEFAULT NULL |
| profile_sharing | INTEGER |  | DEFAULT 0 |
| profile_given_name | TEXT |  | DEFAULT NULL |
| profile_family_name | TEXT |  | DEFAULT NULL |
| profile_joined_name | TEXT |  | DEFAULT NULL |
| profile_avatar | TEXT |  | DEFAULT NULL |
| last_profile_fetch | INTEGER |  | DEFAULT 0 |
| system_given_name | TEXT |  | DEFAULT NULL |
| system_family_name | TEXT |  | DEFAULT NULL |
| system_joined_name | TEXT |  | DEFAULT NULL |
| system_nickname | TEXT |  | DEFAULT NULL |
| system_photo_uri | TEXT |  | DEFAULT NULL |
| system_phone_label | TEXT |  | DEFAULT NULL |
| system_phone_type | INTEGER |  | DEFAULT -1 |
| system_contact_uri | TEXT |  | DEFAULT NULL |
| system_info_pending | INTEGER |  | DEFAULT 0 |
| notification_channel | TEXT |  | DEFAULT NULL |
| message_ringtone | TEXT |  | DEFAULT NULL |
| message_vibrate | INTEGER |  | DEFAULT 0 |
| call_ringtone | TEXT |  | DEFAULT NULL |
| call_vibrate | INTEGER |  | DEFAULT 0 |
| mute_until | INTEGER |  | DEFAULT 0 |
| message_expiration_time | INTEGER |  | DEFAULT 0 |
| sealed_sender_mode | INTEGER |  | DEFAULT 0 |
| storage_service_id | TEXT |  | UNIQUE, DEFAULT NULL |
| storage_service_proto | TEXT |  | DEFAULT NULL |
| mention_setting | INTEGER |  | DEFAULT 0 |
| capabilities | INTEGER |  | DEFAULT 0 |
| last_session_reset | BLOB |  | DEFAULT NULL |
| wallpaper | BLOB |  | DEFAULT NULL |
| wallpaper_uri | TEXT |  | DEFAULT NULL |
| about | TEXT |  | DEFAULT NULL |
| about_emoji | TEXT |  | DEFAULT NULL |
| extras | BLOB |  | DEFAULT NULL |
| groups_in_common | INTEGER |  | DEFAULT 0 |
| avatar_color | TEXT |  | DEFAULT NULL |
| chat_colors | BLOB |  | DEFAULT NULL |
| custom_chat_colors_id | INTEGER |  | DEFAULT 0 |
| badges | BLOB |  | DEFAULT NULL |
| needs_pni_signature | INTEGER |  | DEFAULT 0 |
| reporting_token | BLOB |  | DEFAULT NULL |

### `V204_GroupForeignKeyMigration`

#### `group_membership_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| group_id | TEXT | FK -> groups.group_id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |

#### `groups_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| group_id | TEXT |  | NOT NULL, UNIQUE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, UNIQUE, ON DELETE CASCADE |
| title | TEXT |  | DEFAULT NULL |
| avatar_id | INTEGER |  | DEFAULT 0 |
| avatar_key | BLOB |  | DEFAULT NULL |
| avatar_content_type | TEXT |  | DEFAULT NULL |
| avatar_digest | BLOB |  | DEFAULT NULL |
| timestamp | INTEGER |  | DEFAULT 0 |
| active | INTEGER |  | DEFAULT 1 |
| mms | INTEGER |  | DEFAULT 0 |
| master_key | BLOB |  | DEFAULT NULL |
| revision | BLOB |  | DEFAULT NULL |
| decrypted_group | BLOB |  | DEFAULT NULL |
| expected_v2_id | TEXT |  | UNIQUE, DEFAULT NULL |
| unmigrated_v1_members | TEXT |  | DEFAULT NULL |
| distribution_id | TEXT |  | UNIQUE, DEFAULT NULL |
| show_as_story_state | INTEGER |  | DEFAULT 0 |
| last_force_update_timestamp | INTEGER |  | DEFAULT 0 |

### `V212_RemoveDistributionListUniqueConstraint`

#### `distribution_list_member_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| list_id | INTEGER | FK -> distribution_list._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| privacy_mode | INTEGER |  | DEFAULT 0 |

#### `distribution_list_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| name | TEXT |  | NOT NULL |
| distribution_id | TEXT |  | NOT NULL, UNIQUE |
| recipient_id | INTEGER | FK -> recipient._id | UNIQUE, ON DELETE CASCADE |
| allows_replies | INTEGER |  | DEFAULT 1 |
| deletion_timestamp | INTEGER |  | DEFAULT 0 |
| is_unknown | INTEGER |  | DEFAULT 0 |
| privacy_mode | INTEGER |  | DEFAULT 0 |

### `V215_RemoveAttachmentUniqueId`

#### `attachment`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| message_id | INTEGER |  |  |
| content_type | TEXT |  |  |
| remote_key | TEXT |  |  |
| remote_location | TEXT |  |  |
| remote_digest | BLOB |  |  |
| remote_incremental_digest | BLOB |  |  |
| remote_incremental_digest_chunk_size | INTEGER |  | DEFAULT 0 |
| cdn_number | INTEGER |  | DEFAULT 0 |
| transfer_state | INTEGER |  |  |
| transfer_file | TEXT |  | DEFAULT NULL |
| data_file | TEXT |  |  |
| data_size | INTEGER |  |  |
| data_random | BLOB |  |  |
| data_hash | TEXT |  | DEFAULT NULL |
| file_name | TEXT |  |  |
| fast_preflight_id | TEXT |  |  |
| voice_note | INTEGER |  | DEFAULT 0 |
| borderless | INTEGER |  | DEFAULT 0 |
| video_gif | INTEGER |  | DEFAULT 0 |
| quote | INTEGER |  | DEFAULT 0 |
| width | INTEGER |  | DEFAULT 0 |
| height | INTEGER |  | DEFAULT 0 |
| caption | TEXT |  | DEFAULT NULL |
| sticker_pack_id | TEXT |  | DEFAULT NULL |
| sticker_pack_key | UNKNOWN |  | DEFAULT NULL |
| sticker_id | INTEGER |  | DEFAULT -1 |
| sticker_emoji | STRING |  | DEFAULT NULL |
| blur_hash | TEXT |  | DEFAULT NULL |
| transform_properties | TEXT |  | DEFAULT NULL |
| display_order | INTEGER |  | DEFAULT 0 |
| upload_timestamp | INTEGER |  | DEFAULT 0 |

### `V220_PreKeyConstraints`

#### `kyber_prekey_temp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| account_id | TEXT |  | NOT NULL |
| key_id | INTEGER |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| last_resort | INTEGER |  | NOT NULL |
| serialized | BLOB |  | NOT NULL |
| stale_timestamp | INTEGER |  | NOT NULL, DEFAULT 0 |

#### `one_time_prekeys_temp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| account_id | TEXT |  | NOT NULL |
| key_id | INTEGER |  | NOT NULL |
| public_key | TEXT |  | NOT NULL |
| private_key | TEXT |  | NOT NULL |
| stale_timestamp | INTEGER |  | NOT NULL, DEFAULT 0 |

#### `signed_prekeys_temp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| account_id | TEXT |  | NOT NULL |
| key_id | INTEGER |  | NOT NULL |
| public_key | TEXT |  | NOT NULL |
| private_key | TEXT |  | NOT NULL |
| signature | TEXT |  | NOT NULL |
| timestamp | INTEGER |  | DEFAULT 0 |

### `V228_AddNameCollisionTables`

#### `name_collision`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| thread_id | INTEGER |  | NOT NULL, UNIQUE |
| dismissed | INTEGER |  | DEFAULT 0 |
| hash | STRING |  | DEFAULT NULL |

#### `name_collision_membership`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| collision_id | INTEGER | FK -> name_collision._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| profile_change_details | BLOB |  | DEFAULT NULL |

### `V232_CreateInAppPaymentTable`

#### `in_app_payment`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| type | INTEGER |  | NOT NULL |
| state | INTEGER |  | NOT NULL |
| inserted_at | INTEGER |  | NOT NULL |
| updated_at | INTEGER |  | NOT NULL |
| notified | INTEGER |  | DEFAULT 0 |
| subscriber_id | TEXT |  |  |
| end_of_period | INTEGER |  | DEFAULT 0 |
| data | BLOB |  | NOT NULL |

#### `in_app_payment_subscriber`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| subscriber_id | TEXT |  | NOT NULL, UNIQUE |
| currency_code | TEXT |  | NOT NULL |
| type | INTEGER |  | NOT NULL |
| requires_cancel | INTEGER |  | DEFAULT 0 |
| payment_method_type | INTEGER |  | DEFAULT 0 |

### `V233_FixInAppPaymentTableDefaultNotifiedValue`

#### `in_app_payment_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| type | INTEGER |  | NOT NULL |
| state | INTEGER |  | NOT NULL |
| inserted_at | INTEGER |  | NOT NULL |
| updated_at | INTEGER |  | NOT NULL |
| notified | INTEGER |  | DEFAULT 1 |
| subscriber_id | TEXT |  |  |
| end_of_period | INTEGER |  | DEFAULT 0 |
| data | BLOB |  | NOT NULL |

### `V253_CreateChatFolderTables`

#### `chat_folder`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| name | TEXT |  | DEFAULT NULL |
| position | INTEGER |  | DEFAULT 0 |
| show_unread | INTEGER |  | DEFAULT 0 |
| show_muted | INTEGER |  | DEFAULT 0 |
| show_individual | INTEGER |  | DEFAULT 0 |
| show_groups | INTEGER |  | DEFAULT 0 |
| is_muted | INTEGER |  | DEFAULT 0 |
| folder_type | INTEGER |  | DEFAULT 4 |

#### `chat_folder_membership`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| chat_folder_id | INTEGER | FK -> chat_folder._id | NOT NULL, ON DELETE CASCADE |
| thread_id | INTEGER | FK -> thread._id | NOT NULL, ON DELETE CASCADE |
| membership_type | INTEGER |  | DEFAULT 1 |

### `V254_AddChatFolderConstraint`

#### `chat_folder_membership_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| chat_folder_id | INTEGER | FK -> chat_folder._id | NOT NULL, ON DELETE CASCADE |
| thread_id | INTEGER | FK -> thread._id | NOT NULL, ON DELETE CASCADE |
| membership_type | INTEGER |  | DEFAULT 1 |

### `V257_CreateBackupMediaSyncTable`

#### `backup_media_snapshot`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| media_id | TEXT |  | UNIQUE |
| cdn | INTEGER |  |  |
| last_sync_time | INTEGER |  | DEFAULT 0 |
| pending_sync_time | INTEGER |  |  |

### `V263_InAppPaymentsSubscriberTableRebuild`

#### `in_app_payment_subscriber_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| subscriber_id | TEXT |  | NOT NULL, UNIQUE |
| currency_code | TEXT |  | NOT NULL |
| type | INTEGER |  | NOT NULL |
| requires_cancel | INTEGER |  | DEFAULT 0 |
| payment_method_type | INTEGER |  | DEFAULT 0 |
| purchase_token | TEXT |  |  |
| original_transaction_id | INTEGER |  |  |

### `V266_UniqueThreadPinOrder`

#### `thread_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| date | INTEGER |  | DEFAULT 0 |
| meaningful_messages | INTEGER |  | DEFAULT 0 |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, UNIQUE, ON DELETE CASCADE |
| read | INTEGER |  | DEFAULT 1 |
| type | INTEGER |  | DEFAULT 0 |
| error | INTEGER |  | DEFAULT 0 |
| snippet | TEXT |  |  |
| snippet_type | INTEGER |  | DEFAULT 0 |
| snippet_uri | TEXT |  | DEFAULT NULL |
| snippet_content_type | TEXT |  | DEFAULT NULL |
| snippet_extras | TEXT |  | DEFAULT NULL |
| unread_count | INTEGER |  | DEFAULT 0 |
| archived | INTEGER |  | DEFAULT 0 |
| status | INTEGER |  | DEFAULT 0 |
| has_delivery_receipt | INTEGER |  | DEFAULT 0 |
| has_read_receipt | INTEGER |  | DEFAULT 0 |
| expires_in | INTEGER |  | DEFAULT 0 |
| last_seen | INTEGER |  | DEFAULT 0 |
| has_sent | INTEGER |  | DEFAULT 0 |
| last_scrolled | INTEGER |  | DEFAULT 0 |
| pinned_order | INTEGER |  | UNIQUE, DEFAULT NULL |
| unread_self_mention_count | INTEGER |  | DEFAULT 0 |
| active | INTEGER |  | DEFAULT 0 |
| snippet_message_extras | BLOB |  | DEFAULT NULL |

### `V276_AttachmentCdnDefaultValueMigration`

#### `attachment_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| message_id | INTEGER |  |  |
| content_type | TEXT |  |  |
| remote_key | TEXT |  |  |
| remote_location | TEXT |  |  |
| remote_digest | BLOB |  |  |
| remote_incremental_digest | BLOB |  |  |
| remote_incremental_digest_chunk_size | INTEGER |  | DEFAULT 0 |
| cdn_number | INTEGER |  | DEFAULT 0 |
| transfer_state | INTEGER |  |  |
| transfer_file | TEXT |  | DEFAULT NULL |
| data_file | TEXT |  |  |
| data_size | INTEGER |  |  |
| data_random | BLOB |  |  |
| file_name | TEXT |  |  |
| fast_preflight_id | TEXT |  |  |
| voice_note | INTEGER |  | DEFAULT 0 |
| borderless | INTEGER |  | DEFAULT 0 |
| video_gif | INTEGER |  | DEFAULT 0 |
| quote | INTEGER |  | DEFAULT 0 |
| width | INTEGER |  | DEFAULT 0 |
| height | INTEGER |  | DEFAULT 0 |
| caption | TEXT |  | DEFAULT NULL |
| sticker_pack_id | TEXT |  | DEFAULT NULL |
| sticker_pack_key | UNKNOWN |  | DEFAULT NULL |
| sticker_id | INTEGER |  | DEFAULT -1 |
| sticker_emoji | STRING |  | DEFAULT NULL |
| blur_hash | TEXT |  | DEFAULT NULL |
| transform_properties | TEXT |  | DEFAULT NULL |
| display_order | INTEGER |  | DEFAULT 0 |
| upload_timestamp | INTEGER |  | DEFAULT 0 |
| data_hash_start | TEXT |  | DEFAULT NULL |
| data_hash_end | TEXT |  | DEFAULT NULL |
| archive_cdn | INTEGER |  | DEFAULT NULL |
| archive_transfer_file | TEXT |  | DEFAULT NULL |
| archive_transfer_state | INTEGER |  | DEFAULT 0 |
| thumbnail_file | TEXT |  | DEFAULT NULL |
| thumbnail_random | BLOB |  | DEFAULT NULL |
| thumbnail_restore_state | INTEGER |  | DEFAULT 0 |
| attachment_uuid | TEXT |  | DEFAULT NULL |
| remote_iv | BLOB |  | DEFAULT NULL |
| offload_restored_at | INTEGER |  | DEFAULT 0 |

### `V277_AddNotificationProfileStorageSync`

#### `notification_profile_temp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| name | TEXT |  | NOT NULL |
| emoji | TEXT |  | NOT NULL |
| color | TEXT |  | NOT NULL |
| created_at | INTEGER |  | NOT NULL |
| allow_all_calls | INTEGER |  | NOT NULL, DEFAULT 0 |
| allow_all_mentions | INTEGER |  | NOT NULL, DEFAULT 0 |
| notification_profile_id | TEXT |  | DEFAULT NULL |
| deleted_timestamp_ms | INTEGER |  | DEFAULT 0 |
| storage_service_id | TEXT |  | DEFAULT NULL |
| storage_service_proto | TEXT |  | DEFAULT NULL |

### `V278_BackupSnapshotTableVersions`

#### `backup_media_snapshot`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| media_id | TEXT |  | NOT NULL, UNIQUE |
| cdn | INTEGER |  |  |
| snapshot_version | INTEGER |  | NOT NULL, DEFAULT -1 |
| is_pending | INTEGER |  | NOT NULL, DEFAULT 0 |
| is_thumbnail | INTEGER |  | NOT NULL, DEFAULT 0 |
| remote_digest | BLOB |  | NOT NULL |
| last_seen_on_remote_snapshot_version | INTEGER |  | NOT NULL, DEFAULT 0 |

### `V279_AddNotificationProfileForeignKey`

#### `notification_profile_allowed_members_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| notification_profile_id | INTEGER | FK -> notification_profile._id | NOT NULL, ON DELETE CASCADE |
| recipient_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |

### `V280_RemoveAttachmentIv`

#### `backup_media_snapshot`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| media_id | TEXT |  | NOT NULL, UNIQUE |
| cdn | INTEGER |  |  |
| snapshot_version | INTEGER |  | NOT NULL, DEFAULT -1 |
| is_pending | INTEGER |  | NOT NULL, DEFAULT 0 |
| is_thumbnail | INTEGER |  | NOT NULL, DEFAULT 0 |
| plaintext_hash | BLOB |  | NOT NULL |
| remote_key | BLOB |  | NOT NULL |
| last_seen_on_remote_snapshot_version | INTEGER |  | NOT NULL, DEFAULT 0 |

### `V292_AddPollTables`

#### `poll`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| author_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| message_id | INTEGER | FK -> message._id | NOT NULL, ON DELETE CASCADE |
| question | TEXT |  |  |
| allow_multiple_votes | INTEGER |  | DEFAULT 0 |
| end_message_id | INTEGER |  | DEFAULT 0 |

#### `poll_option`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| poll_id | INTEGER | FK -> poll._id | NOT NULL, ON DELETE CASCADE |
| option_text | TEXT |  |  |
| option_order | INTEGER |  |  |

#### `poll_vote`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| poll_id | INTEGER | FK -> poll._id | NOT NULL, ON DELETE CASCADE |
| poll_option_id | INTEGER | FK -> poll_option._id | DEFAULT NULL, ON DELETE CASCADE |
| voter_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| vote_count | INTEGER |  |  |
| date_received | INTEGER |  | DEFAULT 0 |
| vote_state | INTEGER |  | DEFAULT 0 |

### `V294_RemoveLastResortKeyTupleColumnConstraintMigration`

#### `last_resort_key_tuple`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| kyber_prekey_id | INTEGER | FK -> kyber_prekey._id | NOT NULL, ON DELETE CASCADE |
| signed_key_id | INTEGER |  | NOT NULL |
| public_key | BLOB |  | NOT NULL |

### `V295_AddLastRestoreKeyTypeTableIfMissingMigration`

#### `last_resort_key_tuple`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| kyber_prekey_id | INTEGER | FK -> kyber_prekey._id | NOT NULL, ON DELETE CASCADE |
| signed_key_id | INTEGER |  | NOT NULL |
| public_key | BLOB |  | NOT NULL |

### `V296_RemovePollVoteConstraint`

#### `poll_vote_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| poll_id | INTEGER | FK -> poll._id | NOT NULL, ON DELETE CASCADE |
| poll_option_id | INTEGER | FK -> poll_option._id | DEFAULT NULL, ON DELETE CASCADE |
| voter_id | INTEGER | FK -> recipient._id | NOT NULL, ON DELETE CASCADE |
| vote_count | INTEGER |  |  |
| date_received | INTEGER |  | DEFAULT 0 |
| vote_state | INTEGER |  | DEFAULT 0 |

### `V299_AddAttachmentMetadataTable`

#### `attachment_metadata`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK |  |
| plaintext_hash | TEXT |  | NOT NULL |
| local_backup_key | BLOB |  | DEFAULT NULL |

### `V312_RefactorNameCollisionTables`

#### `name_collision_thread`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| collision_id | INTEGER | FK -> name_collision._id | NOT NULL, ON DELETE CASCADE |
| thread_id | INTEGER |  | NOT NULL, UNIQUE |
| dismissed | INTEGER |  | DEFAULT 0 |

#### `name_collision_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| hash | STRING |  | DEFAULT NULL |

### `V322_NormalizeStickerTable`

#### `sticker_pack`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| pack_id | TEXT |  | NOT NULL, UNIQUE |
| pack_key | TEXT |  | NOT NULL |
| pack_title | TEXT |  | NOT NULL |
| pack_author | TEXT |  | NOT NULL |
| pack_order | INTEGER |  |  |
| installed | INTEGER |  |  |

#### `sticker_tmp`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| _id | INTEGER | PK | AUTO_INCREMENT |
| pack_id | TEXT | FK -> sticker_pack.pack_id | NOT NULL, ON DELETE CASCADE |
| sticker_id | INTEGER |  |  |
| cover | INTEGER |  |  |
| emoji | TEXT |  | NOT NULL |
| content_type | TEXT |  | DEFAULT NULL |
| last_used | INTEGER |  |  |
| file_path | TEXT |  | NOT NULL |
| file_length | INTEGER |  |  |
| file_random | BLOB |  |  |

### `signal-jobmanager.db`

#### `$TABLE_NAME`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| $ID | INTEGER | PK | AUTO_INCREMENT |
| $JOB_SPEC_ID | TEXT |  | UNIQUE |
| $FACTORY_KEY | TEXT |  |  |
| $QUEUE_KEY | TEXT |  |  |
| $CREATE_TIME | INTEGER |  |  |
| $LAST_RUN_ATTEMPT_TIME | INTEGER |  |  |
| $RUN_ATTEMPT | INTEGER |  |  |
| $MAX_ATTEMPTS | INTEGER |  |  |
| $LIFESPAN | INTEGER |  |  |
| $SERIALIZED_DATA | TEXT |  |  |
| $SERIALIZED_INPUT_DATA | TEXT |  | DEFAULT NULL |
| $IS_RUNNING | INTEGER |  |  |
| $NEXT_BACKOFF_INTERVAL | INTEGER |  |  |
| $GLOBAL_PRIORITY | INTEGER |  | DEFAULT 0 |
| $QUEUE_PRIORITY | INTEGER |  | DEFAULT 0 |
| $INITIAL_DELAY | INTEGER |  | DEFAULT 0 |

### `signal-megaphone.db`

#### `$TABLE_NAME`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| $ID | INTEGER | PK | AUTO_INCREMENT |
| $EVENT | TEXT |  | UNIQUE |
| $INTERACTION_COUNT | INTEGER |  |  |
| $LAST_INTERACTION_TIMESTAMP | INTEGER |  |  |
| $FIRST_VISIBLE | INTEGER |  |  |
| $LAST_VISIBLE | INTEGER |  | DEFAULT 0 |
| $FINISHED | INTEGER |  |  |

