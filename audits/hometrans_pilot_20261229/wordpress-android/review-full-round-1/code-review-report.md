# Code Review Report — 06–12, round 1

## Scope and method

- Project: `wordpress-harmony-hometrans`; code context: holistic, no commit ID and no Git commands.
- Scenario source: `.hometrans/tcg-full/index.json` (123 IDs) and `combined-SPEC.md` (seven sections, 06–12). Android 27.6 sibling was read only as behavioral reference. Baseline comparison used `.hometrans/pre-full-ets` against `entry/src/main/ets` by file hash.
- This is a findings-only static review. No source edit, build, device, network service, cold-restart test, or live permission test was performed in this round. The existing `.hometrans/logic-full/build2.log` records an earlier successful HAP build; it does not prove these flows on a device.
- Android cross-checks: `WordPress/src/main/java/org/wordpress/android/ui/posts/PostListMainViewModel.kt:72,209,227` uses `PostStore` and handles author-permission cases; `ui/mediapicker/MediaPickerViewModel.kt:431,518-635` resolves site media and device permissions; `ui/commentsrs/CommentsRsListViewModel.kt:163` obtains the selected site; `ui/bloggingreminders/BloggingRemindersViewModel.kt:219-238` schedules or cancels by site and handles permission. These references confirm that the missing site/action relationships and reminder effects are substantive, not merely naming differences.
- Verdict rule: PASS means the specified behavior has a complete static path for the explicitly controlled local workflow; PARTIAL means a meaningful path exists but one or more required steps are absent; FAIL means the requested result has no operative path; UNABLE TO VERIFY is reserved for behavior dependent on a live device/service despite a complete static path. A local simulation is never evidence of a remote WordPress, Jetpack, payment, or device effect.

## Evidence anchors and cross-cutting defects

All paths below are relative to `entry/src/main/ets/` unless stated otherwise. Each scenario row cites a specific implementation line or span.

| ID | Finding | Evidence and impact |
| --- | --- | --- |
| C1 | Full feature data is separate from the authenticated baseline WordPress data. | `pages/Index.ets:184-202,1184-1211` opens Full ports, while the old live dashboard/editor uses `Runtime` at `pages/Index.ets:844-856,985-1069`; `core/FullSnapshot.ts:83-95` reads a distinct full repository. A post, medium, or comment in one path is not guaranteed to appear in the other. |
| C2 | The collection adapter models all changes as full-document replacement. | `core/FullContentPort.ts:101-147`; `core/FullSnapshot.ts:97-148`. It lacks entity-specific server IDs, actual WordPress REST mappings, partial-batch results, and read-side item scope validation. A gateway envelope validates the requested scope (`platform/FullRuntime.ets:124-137`) but not each returned row. |
| C3 | Local post publish/schedule is queued after a draft save, and retry only changes local status. | `core/FullPosts.ts:33-59`; `pages/FullEditorial.ets:87-94,157-159,220-239`. UI does label queued/local state, but no automatic remote publication, confirmed scheduled server receipt, or scheduled execution is shown. |
| C4 | Local media import does not upload original bytes. | `pages/FullEditorial.ets:101-120`; `core/FullMedia.ts:11-22`. Oversized image and non-image selections retain metadata only; retry cannot upload these files and an inline data URI is marked locally available. `core/FullMedia.ts:40-45` saves crop/rotation metadata without modifying bitmap bytes. |
| C5 | Comment/notification data relationships are too thin. | `core/FullContentPort.ts:4-21`, `core/FullComments.ts:18-39`, `pages/FullEngagement.ets:44-68,110-141`. Replies store parent ID but no article ID; unreplied is inferred from `detail.length`, not actual child replies; liker count/users and granular moderation outcomes are absent. |
| C6 | Reminder settings are persisted preferences, not device reminders. | `core/FullNotifications.ts:5-45`; `pages/FullEngagement.ets:70-85,97-109`. No notification scheduler, cancelation, permission request, denied-permission settings link, or delivery state exists in the 06–12 flow. |
| C7 | Capability checks are feature-wide, not action-specific. | `core/FullController.ts:39-71,101-143` has one writable bit per feature; `pages/FullEditorial.ets:157-161`, `pages/FullEngagement.ets:116-126`, `pages/FullAdmin.ets:112-141` render actions without edit/publish/delete/moderate role checks. Gateway may update a feature bit, but it cannot express distinct permissions in these views. |
| C8 | No-site creation is only a controlled local registration. | `pages/Index.ets:203-215`; `pages/FullSite.ets:63-74,124-142`; `core/StatefulMigrationProvider.ts:408-430`. No domain availability check or remote provisioning exists. In configured remote mode the callback explicitly returns unavailable. |
| C9 | Reader tools expose a separate locally authored collection. | `pages/FullReaderJetpack.ets:50-120`; `core/FullReaderJetpack.ts:59-112`; authenticated Reader remains another route via `pages/FullShell.ets:112-119`. Local saved/like/comment actions do not act on baseline Reader articles. |
| C10 | Jetpack/Admin local catalogs are deliberate simulations. | `core/FullControlled.ts:45-90,98-173`; `pages/FullAdmin.ets:45-52`; `pages/FullReaderJetpack.ets:166-243`. Labels disclose controlled/local mode, but simulated restore/scan/connect/campaign/QR are not the remote outcomes in the specs. |
| C11 | Scoped request invalidation is present, but some view buffers remain across site changes. | `core/FullController.ts:16-27,73-99,120-123` and `core/FullContentPort.ts:101-119` reject stale reads; `core/FullWorkQueue.ts:24-44` checks generation on restore/write. `pages/FullAdmin.ets:5-20` and `pages/FullReaderJetpack.ets:5-27` keep detail/input state without a scope-reset hook; live switching remains untested. |
| C12 | Static analyzer candidates are not proven defects. | `.hometrans/logic-full/static.log` reports zero unambiguous defects and 11 layout candidates. The login/help candidates precede 06–12; `pages/MigrationWorkspace.ets:621` and `pages/WordPressModernViews.ets:74,127,186` need actual Android geometry/tap evidence before repair. No verdict below is downgraded merely for these lexical candidates. |

## Scenario verdicts

### 06 — Posts and editor (1–22)

| # | Scenario | Verdict | Evidence and specific gap |
| --- | --- | --- | --- |
| 1 | Status lists | PARTIAL | `pages/FullEditorial.ets:193-205` exposes tabs, but `core/FullContentPort.ts:29-38` only matches literal status: private/pending mappings are absent. |
| 2 | Keyword search | PARTIAL | `core/FullContentPort.ts:73-75,78-99` searches current local envelope; gateway result rows are trusted without per-row site proof (`core/FullSnapshot.ts:83-95`). |
| 3 | Latest search result | PASS | Request serial and generation reject older results (`core/FullContentPort.ts:101-119`; `core/FullController.ts:73-99`). |
| 4 | Author filter | PARTIAL | Free text filter exists (`pages/FullEditorial.ets:201`; `core/FullContentPort.ts:83,95`), but no author catalog, permission check, or unsupported-site hiding. |
| 5 | Refresh/page retry | PARTIAL | Retry retains a prior envelope (`core/FullContentPort.ts:101-119`), but `nextPage()` only slices locally (`:76-89`), so remote page fetch/error/retry is absent. |
| 6 | Structured editor/preview | PARTIAL | `pages/FullEditorial.ets:140-150` embeds `BlockEditor` and saves text, but has no post preview workflow or editor-site binding proof. |
| 7 | Rich text editing | PARTIAL | Block editor receives body (`pages/FullEditorial.ets:140-142`); no separate rich-text mode or mode switch with format preservation. |
| 8 | Featured image | PARTIAL | Picker sets image (`pages/FullEditorial.ets:147-154`), but there is no remove action, upload from that entry, or server attachment ID contract. |
| 9 | Categories | FAIL | Only a combined free-text tags field (`pages/FullEditorial.ets:145`); no site taxonomy selector or category identity. |
| 10 | Tags | PARTIAL | Tags string persists (`core/FullContentPort.ts:14,121-145`; `pages/FullEditorial.ets:145`); no site tag selector/confirm/cancel workflow. |
| 11 | Excerpt/slug | PARTIAL | Inputs and save exist (`pages/FullEditorial.ets:143-144,87-94`), but no field validation or confirm/cancel boundary. |
| 12 | Autosave | PARTIAL | Local editor autosave is debounced (`pages/FullEditorial.ets:75-86`; `core/FullPosts.ts:14-31`), without visible saving/saved progress and with only one local draft slot per site. |
| 13 | Revisions | PARTIAL | Prior JSON revisions can be restored (`core/FullPosts.ts:37-40,61-70`); UI offers numbered buttons only (`pages/FullEditorial.ets:163-168`), not time/content preview or confirmation. |
| 14 | Save draft | PARTIAL | Local `put` succeeds and persists (`core/FullPosts.ts:33-46`), but this distinct store does not create the authenticated WordPress draft (C1). |
| 15 | Publish now | FAIL | Save leaves status `draft` and enqueues a job (`core/FullPosts.ts:41-46`); no immediate confirmation or publication. Retry performs local status change (`:48-59`). |
| 16 | Schedule post | FAIL | Future date is checked (`core/FullPosts.ts:35`), but the save is a queued draft and no timed publication or confirmed remote schedule exists (`:41-59`). |
| 17 | Trash and undo | PARTIAL | Local trash/undo exists (`core/FullPosts.ts:71-76`), but no confirmation or reliable original-status recovery after restart. |
| 18 | Permanent delete | FAIL | `pages/FullEditorial.ets:157-168,193-239` has no permanent delete action for trashed posts. |
| 19 | Offline edit/queue restart | PARTIAL | Snapshot and queues persist (`core/FullSnapshot.ts:38-55,79-82`; `core/FullWorkQueue.ts:24-44`), but local draft is one slot and media upload bytes are missing (C4). Cold restart is untested. |
| 20 | Upload retry/dedup in post | FAIL | No post-body media upload job or media insertion/retry mapping; `core/FullPosts.ts:48-59` only retries publish/schedule jobs. |
| 21 | Site isolation | PARTIAL | Scope keys and generations exist (`core/FullContract.ts:40-49`; `core/FullController.ts:16-27,73-99`), but baseline `Runtime` drafts/uploads are separate and cross-site switch needs device validation. |
| 22 | Permission change | PARTIAL | Feature-wide guard runs at mutation (`core/FullController.ts:59-71,101-123`), but edit and publish permission cannot be distinguished and UI does not update each action (C7). |

### 07 — Media (23–39)

| # | Scenario | Verdict | Evidence and specific gap |
| --- | --- | --- | --- |
| 23 | Media type lists | PARTIAL | Tabs and MIME prefix filters exist (`pages/FullEditorial.ets:193-205`; `core/FullContentPort.ts:33-36`), but list rows show title/status text without required thumbnail or type icon (`pages/FullEditorial.ets:206-214`). |
| 24 | Search and type | PARTIAL | Search composes correctly with MIME type locally (`core/FullContentPort.ts:78-99`), but remote paging/search and per-row site validation are absent (C2). |
| 25 | Ignore old query | PASS | Per-port request ID, controller serial, and scope epoch reject stale results (`core/FullContentPort.ts:101-119`). |
| 26 | Load failure/retry | PARTIAL | Prior data is retained on error (`core/FullContentPort.ts:101-119`); UI retry exists (`pages/FullEditorial.ets:203-205`), but pagination is only local slices (`core/FullContentPort.ts:76-89`). |
| 27 | Edit metadata | PARTIAL | Title/caption/alt/description save into local item (`core/FullMedia.ts:34-39`; `pages/FullEditorial.ets:170-173`), without server media update in default mode. |
| 28 | Cancel metadata edit | PASS | UI buffers are separate from item and Back discards them (`pages/FullEditorial.ets:54-73,130,170-173`). |
| 29 | Multi-delete | PARTIAL | Selection and confirmation exist (`core/FullMedia.ts:24-33`; `pages/FullEditorial.ets:227`), but one envelope replacement cannot report per-item failures. |
| 30 | Cancel multi-delete | PASS | Dialog Cancel is inert, leaving selection/items intact (`pages/FullEditorial.ets:227`). |
| 31 | Device add/upload | FAIL | Local picker stores metadata or an inline data URI and queues a local task (`pages/FullEditorial.ets:101-120`); retry marks local availability without uploading (`core/FullMedia.ts:11-22`). |
| 32 | Failed upload retry | FAIL | Same local retry path never sends bytes; metadata-only items explicitly cannot retry (`core/FullMedia.ts:16-22`). Baseline `Runtime` retry is a different collection. |
| 33 | Offline upload restart | PARTIAL | Queue records persist by scope (`core/FullWorkQueue.ts:24-44`), but source files/bytes for documents and large images do not (`pages/FullEditorial.ets:108-119`). |
| 34 | Insert existing media | FAIL | Post editor only has featured image picker (`pages/FullEditorial.ets:149-154`); no body media insertion entry. |
| 35 | Single/multi picker constraints | FAIL | `components/FullPicker.ets:1-31` is a single media choice component with no entry-specific multi-select contract. |
| 36 | Crop/rotate and save | FAIL | `core/FullMedia.ts:40-45` writes a `tags` string; `components/FullEditor.ets:1-24` is a visual preview, not a transformed image file. |
| 37 | Cancel image edit | PASS | Rotation/crop are view buffers until Apply (`pages/FullEditorial.ets:176-185`); Back discards them (`:130`). |
| 38 | Site isolation | PARTIAL | Full collections/queues have scope keys and epochs (`core/FullContract.ts:40-49`; `core/FullWorkQueue.ts:24-44`); baseline `Runtime.uploadSelectedMedia` remains separately scoped (`pages/FullEditorial.ets:117-120`). |
| 39 | Media permission changes | PARTIAL | Mutation checks one media bit (`core/FullController.ts:62,101-123`); upload/edit/delete are not separate abilities and buttons remain visible (C7). |

### 08 — Comments (40–61)

| # | Scenario | Verdict | Evidence and specific gap |
| --- | --- | --- | --- |
| 40 | Status and unreplied lists | PARTIAL | Tabs exist (`pages/FullEngagement.ets:156-166`); `core/FullContentPort.ts:32` treats empty `detail` as unreplied and ignores actual child replies. |
| 41 | Comment search | PARTIAL | Text filter works on local rows (`core/FullContentPort.ts:78-99`); no verified server-side scoped comment query. |
| 42 | Ignore old search | PASS | Latest request and epoch checks (`core/FullContentPort.ts:101-119`) prevent stale projection. |
| 43 | Refresh/page retry | PARTIAL | Retry retains old rows (`core/FullContentPort.ts:101-119`); `nextPage()` is only an in-memory slice (`:76-89`). |
| 44 | Detail/context | PARTIAL | Detail shows body/parent ID (`pages/FullEngagement.ets:110-114`) but not article, time, parent body, or context retry. |
| 45 | Approve | PARTIAL | `core/FullComments.ts:18-33` changes local status and stores undo; no per-comment service operation or permission-specific guard. |
| 46 | Unapprove | PARTIAL | Same local moderation path (`core/FullComments.ts:18-33`); action permission and remote result are unproven. |
| 47 | Spam | PARTIAL | Same path to `spam` (`core/FullComments.ts:18-33`), with local undo only. |
| 48 | Trash | PARTIAL | Same path to `trash` (`core/FullComments.ts:18-33`), with local undo only. |
| 49 | Restore spam/trash | FAIL | Detail only offers Approve/Pending/Spam/Trash/Delete (`pages/FullEngagement.ets:115-126`); no restore to prior status. |
| 50 | Permanent delete | PARTIAL | Confirmed local deletion exists (`pages/FullEngagement.ets:123`; `core/FullComments.ts:18-29`), but a full-envelope replacement is not a WordPress permanent-delete receipt. |
| 51 | Comment like | PARTIAL | `core/FullComments.ts:34` toggles boolean; model has no like count or site capability (`core/FullContentPort.ts:4-21`). |
| 52 | Batch approve/unapprove | PARTIAL | Selection and one replace exist (`pages/FullEngagement.ets:169-185`; `core/FullComments.ts:18-33`); no partial-result accounting. |
| 53 | Batch spam/trash | PARTIAL | Same batch path (`core/FullComments.ts:18-33`) with no per-item failure or stable undo receipt. |
| 54 | Batch permanent delete | PARTIAL | Counted dialog and one replacement (`pages/FullEngagement.ets:184`; `core/FullComments.ts:18-29`), but no per-item failure restoration. |
| 55 | Undo moderation | PARTIAL | Prior whole list is saved in memory (`core/FullComments.ts:20,29-33`); undo is lost on restart and may overwrite later edits. |
| 56 | Contextual reply | PARTIAL | Non-empty parent ID is saved (`core/FullComments.ts:36-39`), but reply lacks article ID and `unreplied` filter does not observe it (C5). |
| 57 | Edit comment | PARTIAL | Body edit exists (`core/FullComments.ts:35`); no author/email/URL fields or validators. |
| 58 | Abandon edit | FAIL | `pages/FullEngagement.ets:89,125-126` Back clears detail without a discard confirmation. |
| 59 | Restart with draft | FAIL | `pages/FullEngagement.ets:27-34,44-56` holds reply text only in `@State`; no persisted reply draft. |
| 60 | Switch site isolation | PARTIAL | Controller and content-port scope invalidation exist (`core/FullController.ts:16-27`; `core/FullContentPort.ts:63-71,101-119`), but in-flight mutation effects and UI selection require runtime validation. |
| 61 | Moderation permission | PARTIAL | One comments bit is checked (`core/FullController.ts:63,101-123`); it cannot distinguish read/reply/moderate/delete and detail buttons stay visible. |

### 09 — Notifications, interaction, prompts, reminders (62–76)

| # | Scenario | Verdict | Evidence and specific gap |
| --- | --- | --- | --- |
| 62 | Notification tabs | PARTIAL | Tabs and local item filter exist (`pages/FullEngagement.ets:156-166`); distinct WordPress notification feed/source is absent in local mode (C1). |
| 63 | Load failure/retry | PARTIAL | Port retains prior data and UI retries (`core/FullContentPort.ts:101-119`; `pages/FullEngagement.ets:166`), but no remote paging implementation. |
| 64 | Open unread/detail | PARTIAL | Tap marks read and opens local detail (`pages/FullEngagement.ets:169-174`), but no article/comment context fetch or detail retry. |
| 65 | Mark read/unread | PARTIAL | `core/FullNotifications.ts:37` persists local boolean; no remote notification receipt in default mode. |
| 66 | Reply from notice | PARTIAL | UI locates a local comment by `parentId` (`pages/FullEngagement.ets:62-68,136-141`); a notice from a remote feed lacking that local comment cannot be replied to. |
| 67 | Like from notice | PARTIAL | `core/FullNotifications.ts:38` toggles notice boolean, not the underlying article/comment like or count. |
| 68 | Moderate from notice | PARTIAL | UI calls local comment moderation (`pages/FullEngagement.ets:140`; `core/FullComments.ts:18-33`); it lacks action permission and notice-state synchronization. |
| 69 | Notification settings | PARTIAL | Scoped private settings persist (`core/FullNotifications.ts:25-45`), but no service-backed current settings or unavailable-option explanation. |
| 70 | Liker users | FAIL | UI displays a `detail` string (`pages/FullEngagement.ets:143`); no liker list, pagination, profile navigation. |
| 71 | Prompt answer to post | FAIL | `core/FullNotifications.ts:47` writes answer into notice detail; `pages/FullEngagement.ets:132-135` never opens a post editor or draft. |
| 72 | Prompt unavailable/retry | PARTIAL | Generic error/retry exists (`pages/FullEngagement.ets:166`); no prompt-specific unsupported capability state or answer hiding. |
| 73 | Set writing reminder | FAIL | Settings persist day/hour (`pages/FullEngagement.ets:70-85`; `core/FullNotifications.ts:39-45`) but no scheduler/delivery path. |
| 74 | Disable reminder | FAIL | UI only appends reminders (`pages/FullEngagement.ets:70-77,104-109`); no remove/disable action or scheduler cancellation. |
| 75 | Notification permission denied | FAIL | No permission request or device-settings route in reminder flow (`pages/FullEngagement.ets:70-109`). |
| 76 | Cross-site notification/reminder isolation | PARTIAL | Repository scopes entries (`core/FullSnapshot.ts:57-59,83-95,150-165`), but `restoreSettings` has no per-open token (`core/FullNotifications.ts:25-35`) and delivery is absent. |

### 10 — My Site, site creation, themes, menus (77–92)

| # | Scenario | Verdict | Evidence and specific gap |
| --- | --- | --- | --- |
| 77 | Four main tabs | PASS | `pages/FullShell.ets:52-160` renders four visible tabs and routes features/legacy pages. |
| 78 | No-site entry | PASS | `pages/FullShell.ets:66-75` shows Create/Add paths when no site selected. |
| 79 | Site switch/dashboard | PARTIAL | Shell uses Migration selected site (`pages/FullShell.ets:26-31,38-47`); full scope resync (`pages/Index.ets:186-202`) exists, but no live mid-request check. |
| 80 | Dynamic cards/quick actions | PARTIAL | Dashboard has static action grid (`pages/FullSite.ets:102-118`); no dynamic card state/counts or contextual quick actions. |
| 81 | Site name step | PASS | Three-step local wizard checks name (`pages/FullSite.ets:63-74,124-128`). |
| 82 | Invalid required data | PARTIAL | Name and crude dot-in-domain checks (`pages/FullSite.ets:65-66`); no availability, host syntax, reserved/duplicate checks. |
| 83 | Choose design | PASS | Wizard records design and purpose (`pages/FullSite.ets:124-142`; `core/FullMySite.ts:45-50`). |
| 84 | Domain and create | PARTIAL | Controlled local registration selects a site (`pages/Index.ets:203-215`; `core/StatefulMigrationProvider.ts:408-430`); no domain availability or remote site provisioning. |
| 85 | Domain unavailable/failure | PARTIAL | Failure retains choices (`pages/FullSite.ets:67-74`), but availability is never queried. |
| 86 | Exit wizard | PARTIAL | Back steps through wizard (`pages/FullSite.ets:38-43`); top Back-to-tabs (`pages/Index.ets:1184`) exits, but no resume/discard dialog. |
| 87 | Browse themes/details | PARTIAL | Local theme catalog/preview buttons (`core/FullControlled.ts:73-78`; `pages/FullSite.ets:146-157`) have description but no actual preview image or rich details. |
| 88 | Activate theme | PARTIAL | Confirmation and controlled active ID (`pages/FullSite.ets:57-61`; `core/FullMySite.ts:129-135`); no live theme activation without gateway. |
| 89 | Create menu | PASS | Local menu creation and validation (`core/FullMySite.ts:53-67`; `pages/FullSite.ets:164-176`). |
| 90 | Edit menu order | PASS | Add/edit/reorder/parent checks (`core/FullMySite.ts:73-127`; `pages/FullSite.ets:187-214`). |
| 91 | Delete menu/item | PASS | Confirm dialogs and scoped persistence (`pages/FullSite.ets:45-55`; `core/FullMySite.ts:67-97`). |
| 92 | Site capability change | PARTIAL | `core/FullController.ts:39-71` has one mysite bit; `pages/FullSite.ets:102-118,146-214` does not react per action. |

### 11 — Site management (93–107)

| # | Scenario | Verdict | Evidence and specific gap |
| --- | --- | --- | --- |
| 93 | General settings | PARTIAL | Controlled settings and edit/save exist (`core/FullControlled.ts:53-57`; `pages/FullAdmin.ets:58-84`), but no field-specific server validation or actual live site settings. |
| 94 | Theme/language/account | PARTIAL | Values are editable generic strings (`core/FullControlled.ts:56-57`; `pages/FullAdmin.ets:65-84`), without platform locale/theme application or account synchronization. |
| 95 | Clear cache | PARTIAL | Confirm and cached read clear (`core/FullAdmin.ts:71-75`; `core/FullController.ts:32-38`), but persisted snapshot/media cache remain and no true local cache clearing is shown. |
| 96 | Members/subscribers | PARTIAL | Tabs and controlled fixture people (`pages/FullAdmin.ets:90-127`; `core/FullControlled.ts:45-52`); no actual membership/subscription fetch in default mode. |
| 97 | Invite member | PARTIAL | Email check and local invitation reducer (`core/FullAdmin.ts:47-50`; `core/FullControlled.ts:104-110`); no delivered invitation receipt in local mode. |
| 98 | Change role | PARTIAL | Local role mutation (`core/FullAdmin.ts:52-55`; `core/FullControlled.ts:111-116`); no action-level permission or live membership update. |
| 99 | Remove/cancel invite | PARTIAL | Confirmed local removal (`pages/FullAdmin.ets:23-27`; `core/FullControlled.ts:111-116`); remote result unavailable without gateway. |
| 100 | Browse/search plugins | PARTIAL | Local fixture catalog and name search (`core/FullControlled.ts:59-62`; `pages/FullAdmin.ets:130-142`); no real plugin catalog or paging. |
| 101 | Install/activate plugin | PARTIAL | Controlled reducer transitions (`core/FullControlled.ts:123-134`); does not install a WordPress plugin without service. |
| 102 | Disable/auto-update | PARTIAL | Controlled transitions (`core/FullControlled.ts:129-134`); remote state unproven. |
| 103 | Activity log filters | PARTIAL | Type/date filters exist (`pages/FullAdmin.ets:145-162`), but local activity only records simulated admin actions (`core/FullControlled.ts:136`). |
| 104 | Backups/restore status | PARTIAL | Catalog and restore confirmation (`pages/FullAdmin.ets:165-169`), but local reducer sets `Simulated restore complete` (`core/FullControlled.ts:117-123`). |
| 105 | Monitor diagnostics | PARTIAL | UI lists fixture diagnostics (`pages/FullAdmin.ets:171-180`; `core/FullControlled.ts:64-67`); no server probe. |
| 106 | Admin capability change | PARTIAL | One admin-wide bit (`core/FullController.ts:55,65`); per-setting/member/plugin authority and UI hiding absent. |
| 107 | Cross-site/failed operations | PARTIAL | Snapshot is scoped and rejection leaves prior entry (`core/FullSnapshot.ts:57-59,97-148`), but draft UI buffers in `pages/FullAdmin.ets:5-20` do not reset on scope change. |

### 12 — Reader and Jetpack (108–123)

| # | Scenario | Verdict | Evidence and specific gap |
| --- | --- | --- | --- |
| 108 | Reader categories | PARTIAL | Controlled list has four category filters (`pages/FullReaderJetpack.ets:28-37,70-74`) and a separate authenticated Reader button (`:54`); category state is not shared. |
| 109 | Reader search | PARTIAL | Local title/body search (`pages/FullReaderJetpack.ets:35-37,75`); no query into authenticated Reader feed. |
| 110 | Follow/unfollow tag | PARTIAL | Controlled tag reducer (`core/FullReaderJetpack.ts:97-100`; `core/FullControlled.ts:175-179`), separate from baseline Reader follow state. |
| 111 | Reader article detail | PARTIAL | Local authored item opens inline body (`pages/FullReaderJetpack.ets:80-95`); remote Reader detail and web content use another route. |
| 112 | Save/unsave article | PARTIAL | Controlled boolean persists (`core/FullReaderJetpack.ts:79-84`); no authenticated article save in this port. |
| 113 | Like/unlike article | PARTIAL | Controlled boolean persists (`core/FullReaderJetpack.ts:85-90`); no remote like count/state. |
| 114 | Comment on article | PARTIAL | Controlled string appends (`core/FullReaderJetpack.ts:91-96`); no article/comment server identity or remote submission. |
| 115 | Reblog to site | PARTIAL | Controlled action creates a local post (`core/FullSnapshot.ts:125-144`); UI explicitly labels simulation (`pages/FullReaderJetpack.ets:110-112`), no remote publish. |
| 116 | Mute/report | PARTIAL | Local records are persisted (`core/FullControlled.ts:180-187`); they do not moderate authenticated Reader feed. |
| 117 | Backup/restore | PARTIAL | Local backup preview/confirmation exists (`pages/FullReaderJetpack.ets:177-190`), reducer marks simulated completion (`core/FullControlled.ts:139-144`). |
| 118 | Security scan | PARTIAL | Local scan result is explicitly controlled, zero issues (`core/FullControlled.ts:144-146`); no scan service job/progress. |
| 119 | Social connection | PARTIAL | Local connect/disconnect records (`core/FullControlled.ts:147-155`); no OAuth/account link. |
| 120 | Blaze campaign | PARTIAL | Budget/day validation and preview (`pages/FullReaderJetpack.ets:204-220`); reducer records `Simulated` with no charge/promotion (`core/FullControlled.ts:156-162`). |
| 121 | QR authorization | PARTIAL | Typed `LOCAL-LOGIN` test path (`core/FullControlled.ts:163-171`); no camera scan or real device authorization. |
| 122 | Invalid QR/failure recovery | PARTIAL | Invalid test code throws without committing (`core/FullControlled.ts:163-170`; `core/FullSnapshot.ts:119-148`); failed live authorization and camera recovery cannot be verified. |
| 123 | Capability/site isolation | PARTIAL | Scope keys and feature guard (`core/FullContract.ts:40-49`; `core/FullController.ts:39-71`), but authenticated Reader has separate owner and action-specific Jetpack rights are absent. |

## Integration with 01–05 and baseline

| Area | Verdict | Evidence and effect |
| --- | --- | --- |
| 01 pages | PARTIAL | New shell links Pages to legacy workspace (`pages/FullShell.ets:85-90`; `pages/Index.ets:244-246,1213-1219`). `MigrationController.ts` and `StatefulMigrationProvider.ts` changed from pre-full; existing page behavior was not executed after these changes. |
| 02 support | PARTIAL | Shell routes Support (`pages/FullShell.ets:108-110,127-133`) to `MigrationWorkspace`; no post-change UI/device run. |
| 03 site picker | PARTIAL | Shell Switch routes legacy picker and `syncFullScope` follows selected site (`pages/FullShell.ets:26-47`; `pages/Index.ets:186-202`); stale UI/queue behavior after switch needs live execution. |
| 04 stats | PARTIAL | Shell retains Stats action (`pages/FullShell.ets:95-101`); no regression test after shared controller/index changes. |
| 05 domains | PARTIAL | Shell retains Domains action (`pages/FullShell.ets:95-101`); local creation path accepts a typed host without availability lookup (`pages/FullSite.ets:63-74`). |
| Baseline welcome/login/help/back | PARTIAL | `pages/Index.ets:825-838,731-739` preserves old routes and back handler; Index changed heavily from pre-full, and no device navigation run is available. |
| Baseline authenticated posts/media/comments | FAIL | Old dashboard remains backed by `Runtime` (`pages/Index.ets:844-856,985-1148`) while new tab actions use Full ports (`pages/FullShell.ets:80-90`; `pages/Index.ets:1184-1194`). There is no reconciliation, so the same site's data can diverge. |
| Baseline Reader | PARTIAL | Existing Reader route remains (`pages/FullShell.ets:112-119`), but Reader tools are a separate controlled collection (`pages/FullReaderJetpack.ets:50-120`); baseline `ReaderFeedCard/Panel` also changed from pre-full without live regression evidence. |
| Cloud account/block editor | PARTIAL | Cloud entry and block editor references remain (`pages/Index.ets:825-829,1054`; `pages/FullEditorial.ets:140-142`); no authenticated end-to-end run confirms integration. |
| Full gateway | PARTIAL | HTTPS request validates envelope, size, scope, status, and destroys client (`platform/FullRuntime.ets:95-139`); no configured service or device proof. Its contract is generic full-document read/replace, not a proven WordPress-Android REST translation. |
| Private snapshot durability | UNABLE TO VERIFY | Staged fsync/rename implementation (`platform/FullRuntime.ets:30-53`) and scoped schema (`core/FullSnapshot.ts:38-55`) are present. Exact API 23 cold-restart/crash behavior requires device testing. |
| Static analyzer candidates | UNABLE TO VERIFY | `.hometrans/logic-full/static.log` has zero gates, 11 layout candidates; coordinates, hit testing, and alignment require screenshots/tap evidence. These are not accepted defects from lexical output alone. |

## Result and repair priorities

Scenario counts: **13 PASS | 92 PARTIAL | 18 FAIL | 0 UNABLE TO VERIFY** (123 total; computed after report generation). Integration rows are separate from these counts. Overall: **NEEDS REWORK** for live WordPress equivalence. The controlled local pathways are useful and often correctly labeled, but several required workflows do not operate even locally.

1. Reconcile new tabs with the authenticated `Runtime`/Reader and 01–05 owners; give entity operations real site/server identity and per-row scope validation (C1, C2, C9).
2. Complete post publishing/scheduling, media byte upload/retry, type filtering, body insertion, and image transforms (C3, C4).
3. Add real comment context/undo/partial results and notification likers, prompts-to-editor, scheduler/permission flows (C5, C6).
4. Make capabilities action-specific, reset all detail/buffer state on scope change, and validate cold restart/site-switch on API 23 (C7, C11).

No source files were modified in this round. The 11 static candidates remain candidates, not automatic repair instructions.


## Post-repair closure — independent static re-audit

The first-round table above is preserved as historical findings. This closure uses the requested **controlled offline workflow** as the primary acceptance target, and inspects configured gateway branches as static evidence. A PASS does not claim remote WordPress parity or a completed API 23 device run. Repairs were checked against `.hometrans/logic-full/admin-repairs.md`, `content-repairs.md`, `engagement-repairs.md`, and current code. No build or source edit was performed in this review.

### Updated scenario verdicts

| # | Scenario | Initial | Closure | Closure evidence / remaining gap |
| --- | --- | --- | --- | --- |
| 1 | Status lists | PARTIAL | PASS | `core/FullContentPort.ts:61-70,110-131` maps private/pending into published/draft and filters scoped rows. |
| 2 | Keyword search | PARTIAL | PASS | `core/FullContentPort.ts:105-131` combines scoped query and text filter. |
| 3 | Latest search result | PASS | PASS | `core/FullContentPort.ts:135-154` rejects superseded result. |
| 4 | Author filter | PARTIAL | PARTIAL | `core/FullPosts.ts:43-47`; `pages/FullEditorial.ets:407-414`: author chips derive from loaded rows, so unreturned authors are not offered. |
| 5 | Refresh/page retry | PARTIAL | PARTIAL | `core/FullContentPort.ts:108-109,135-154`: page request is sent, but a complete gateway collection is still required. |
| 6 | Structured editor/preview | PARTIAL | PASS | `pages/FullEditorial.ets:286-307`: block editor and preview use same body. |
| 7 | Rich text editing | PARTIAL | PASS | `pages/FullEditorial.ets:286-318`: HTML mode keeps the same body. |
| 8 | Featured image | PARTIAL | PASS | `pages/FullEditorial.ets:329-343`: image select/upload/remove. |
| 9 | Categories | FAIL | PASS | `pages/FullEditorial.ets:309-326`; `core/FullPosts.ts:24-41`: scoped term picker. |
| 10 | Tags | PARTIAL | PASS | `pages/FullEditorial.ets:309-326`: tag picker confirms/cancels. |
| 11 | Excerpt/slug | PARTIAL | PASS | `pages/FullEditorial.ets:309-326`; `pages/FullEditorial.ets:145-169`: settings confirm and slug validation. |
| 12 | Autosave | PARTIAL | PARTIAL | `core/FullPosts.ts:65-80`: single persisted editor slot remains; save progress is not shown. |
| 13 | Revisions | PARTIAL | PASS | `pages/FullEditorial.ets:362-376`: revision time/content preview and restore confirmation. |
| 14 | Save draft | PARTIAL | PASS | `core/FullPosts.ts:81-94`: direct scoped draft save. |
| 15 | Publish now | FAIL | PASS | `core/FullPosts.ts:81-94`; `pages/FullEditorial.ets:349-354`: direct publish with confirmation. |
| 16 | Schedule post | FAIL | PARTIAL | `core/FullPosts.ts:81-94`: future date/status saved, but no local timed publication executor. |
| 17 | Trash and undo | PARTIAL | PASS | `core/FullPosts.ts:131-146`; `pages/FullEditorial.ets:356-363`: confirmed trash and restore. |
| 18 | Permanent delete | FAIL | PASS | `core/FullPosts.ts:147-151`; `pages/FullEditorial.ets:360-363`: permanent delete confirmation. |
| 19 | Offline edit/queue restart | PARTIAL | PARTIAL | `core/FullPosts.ts:65-80`; `platform/FullMediaBytes.ets:14-72`: bytes/queue persist, but only one post editor slot and no device restart proof. |
| 20 | Upload retry/dedup in post | FAIL | PARTIAL | `core/FullPosts.ts:48-64`; `pages/FullEditorial.ets:256-269`: media markers dedupe; device/upload outcome still untested. |
| 21 | Site isolation | PARTIAL | PARTIAL | `core/FullContentPort.ts:96-104,135-154`; `pages/Index.ets:186-221`: scope invalidation exists, baseline Runtime is separate. |
| 22 | Permission change | PARTIAL | PASS | `core/FullController.ts:58-76,117-141`; `pages/FullEditorial.ets:349-363`: action-level guard and disabled controls. |
| 23 | Media type lists | PARTIAL | PASS | `pages/FullEditorial.ets:400-423`; `core/FullContentPort.ts:61-70`: MIME tabs, thumbnail/icon, upload status. |
| 24 | Search and type | PARTIAL | PASS | `core/FullContentPort.ts:110-131`: combined type/search and scoped row check. |
| 25 | Ignore old query | PASS | PASS | `core/FullContentPort.ts:135-154`: latest request only. |
| 26 | Load failure/retry | PARTIAL | PARTIAL | `core/FullContentPort.ts:108-109,135-154`: retains data, but remote partial-page merge is absent. |
| 27 | Edit metadata | PARTIAL | PASS | `core/FullMedia.ts:39-44`; `pages/FullEditorial.ets:381-384`: metadata save. |
| 28 | Cancel metadata edit | PASS | PASS | `pages/FullEditorial.ets:275-283,381-384`: buffer discarded on Back. |
| 29 | Multi-delete | PARTIAL | PARTIAL | `core/FullMedia.ts:32-38`: batch IDs sent, but partial gateway outcomes are not represented. |
| 30 | Cancel multi-delete | PASS | PASS | `pages/FullEditorial.ets:438-443`: Cancel keeps selection. |
| 31 | Device add/upload | FAIL | PASS | `platform/FullMediaBytes.ets:14-72`; `pages/FullEditorial.ets:189-215`: file bytes and queue persist; controlled local import completes. |
| 32 | Failed upload retry | FAIL | PASS | `core/FullMedia.ts:13-31`; `pages/FullEditorial.ets:214-239`: retry uses saved bytes and stable job ID. |
| 33 | Offline upload restart | PARTIAL | PARTIAL | `core/FullWorkQueue.ts:24-64`; `platform/FullMediaBytes.ets:14-72`: restart path statically present; device proof pending. |
| 34 | Insert existing media | FAIL | PASS | `pages/FullEditorial.ets:307-309,256-269`: picker adds unique body marker. |
| 35 | Single/multi picker constraints | FAIL | PASS | `components/FullPicker.ets:1-92`: single/multi and confirm/cancel modes. |
| 36 | Crop/rotate and save | FAIL | PARTIAL | `platform/FullImageTransform.ets:1-51`; `pages/FullEditorial.ets:243-255`: real byte transform; API 23 device/display proof pending. |
| 37 | Cancel image edit | PASS | PASS | `pages/FullEditorial.ets:384-399`: edits apply only on confirmation. |
| 38 | Site isolation | PARTIAL | PARTIAL | `core/FullContentPort.ts:96-104,135-154`; `platform/FullMediaBytes.ets:14-72`: scoped paths; device switch proof pending. |
| 39 | Media permission changes | PARTIAL | PASS | `core/FullMedia.ts:11,32-45`; `core/FullController.ts:69-76`: action checks. |
| 40 | Status and unreplied lists | PARTIAL | PASS | `core/FullContentPort.ts:61-70`; `pages/FullEngagement.ets:287-300`: status/unreplied filters use child rows. |
| 41 | Comment search | PARTIAL | PASS | `core/FullContentPort.ts:110-131`: scoped search. |
| 42 | Ignore old search | PASS | PASS | `core/FullContentPort.ts:135-154`: stale search rejected. |
| 43 | Refresh/page retry | PARTIAL | PARTIAL | `core/FullContentPort.ts:108-109,135-154`: retry retains rows; no partial-page merge contract. |
| 44 | Detail/context | PARTIAL | PASS | `pages/FullEngagement.ets:218-225`: time, article, parent context. |
| 45 | Approve | PARTIAL | PASS | `core/FullComments.ts:60-108`: approved mutation with targeted undo. |
| 46 | Unapprove | PARTIAL | PASS | `core/FullComments.ts:60-108`: pending mutation with targeted undo. |
| 47 | Spam | PARTIAL | PASS | `core/FullComments.ts:60-108`: spam mutation with targeted undo. |
| 48 | Trash | PARTIAL | PASS | `core/FullComments.ts:60-108`: trash mutation with targeted undo. |
| 49 | Restore spam/trash | FAIL | PASS | `core/FullComments.ts:68-85`; `pages/FullEngagement.ets:226-233`: restore prior status. |
| 50 | Permanent delete | PARTIAL | PASS | `core/FullComments.ts:60-108`; `pages/FullEngagement.ets:234-240`: confirmed deletion. |
| 51 | Comment like | PARTIAL | PASS | `core/FullComments.ts:109-115`: like count and boolean update. |
| 52 | Batch approve/unapprove | PARTIAL | PARTIAL | `core/FullComments.ts:60-97`: local per-ID result; remote full-envelope result cannot distinguish partial server failures. |
| 53 | Batch spam/trash | PARTIAL | PARTIAL | `core/FullComments.ts:60-97`: local per-ID result; remote partial outcome unavailable. |
| 54 | Batch permanent delete | PARTIAL | PARTIAL | `core/FullComments.ts:60-97`: local selected delete; remote partial outcome unavailable. |
| 55 | Undo moderation | PARTIAL | PASS | `core/FullComments.ts:98-108`: persisted targeted undo with revision guard. |
| 56 | Contextual reply | PARTIAL | PASS | `core/FullComments.ts:125-131`; `core/FullContentPort.ts:61-70`: parent/article and unreplied update. |
| 57 | Edit comment | PARTIAL | PASS | `core/FullComments.ts:116-124`: body/email/URL validation. |
| 58 | Abandon edit | FAIL | PASS | `pages/FullEngagement.ets:163-190`: keep/discard edit dialog. |
| 59 | Restart with draft | FAIL | PASS | `core/FullComments.ts:132-158`: scoped reply/edit draft persistence. |
| 60 | Switch site isolation | PARTIAL | PARTIAL | `core/FullContentPort.ts:96-104,135-154`: scope guard; device race remains untested. |
| 61 | Moderation permission | PARTIAL | PASS | `core/FullController.ts:58-76`; `pages/FullEngagement.ets:226-254`: action guard. |
| 62 | Notification tabs | PARTIAL | PASS | `pages/FullEngagement.ets:286-300`: notification tabs. |
| 63 | Load failure/retry | PARTIAL | PARTIAL | `core/FullContentPort.ts:135-154`: retained error/retry; remote paging contract absent. |
| 64 | Open unread/detail | PARTIAL | PASS | `pages/FullEngagement.ets:259-279`: read detail. |
| 65 | Mark read/unread | PARTIAL | PASS | `core/FullNotifications.ts:39-42`: scoped read toggle. |
| 66 | Reply from notice | PARTIAL | PASS | `pages/FullEngagement.ets:81-89`: notice resolves original comment and replies. |
| 67 | Like from notice | PARTIAL | PARTIAL | `core/FullNotifications.ts:43-48`: notice like/count only; underlying post/comment like sync is absent. |
| 68 | Moderate from notice | PARTIAL | PASS | `pages/FullEngagement.ets:96-106,264-276`: comment moderation from notice. |
| 69 | Notification settings | PARTIAL | PASS | `core/FullNotifications.ts:49-63`: scoped setting persistence and validation. |
| 70 | Liker users | FAIL | PARTIAL | `pages/FullEngagement.ets:275-286`: supplied liker list shown; no pagination/profile fetch. |
| 71 | Prompt answer to post | FAIL | PASS | `pages/Index.ets:253-263`; `pages/FullEngagement.ets:73-80`: prompt creates post draft. |
| 72 | Prompt unavailable/retry | PARTIAL | PARTIAL | `pages/FullEngagement.ets:288-300`: generic retry; no prompt-specific unavailable gating. |
| 73 | Set writing reminder | FAIL | PARTIAL | `platform/FullReminders.ets:1-27`; `pages/FullEngagement.ets:107-139`: schedule/settings path; device delivery untested. |
| 74 | Disable reminder | FAIL | PARTIAL | `pages/FullEngagement.ets:140-151`: cancel path; persistence failure can leave stale schedule ID. |
| 75 | Notification permission denied | FAIL | PARTIAL | `platform/FullReminders.ets:1-27`; `pages/FullEngagement.ets:110-113,151-155`: permission/settings path; denial needs device test. |
| 76 | Cross-site notification/reminder isolation | PARTIAL | PARTIAL | `core/FullNotifications.ts:25-38`; `pages/FullEngagement.ets:35-51`: scoped reset; scheduler switch needs device test. |
| 77 | Four main tabs | PASS | PASS | `pages/FullShell.ets:52-160`: four visible tabs. |
| 78 | No-site entry | PASS | PASS | `pages/FullShell.ets:66-75`: Create/Add site. |
| 79 | Site switch/dashboard | PARTIAL | PARTIAL | `pages/Index.ets:186-221`: selected scope reopens ports; device switch test pending. |
| 80 | Dynamic cards/quick actions | PARTIAL | PASS | `pages/Index.ets:245-252`; `pages/FullSite.ets:149-180`: live local counts and quick actions. |
| 81 | Site name step | PASS | PASS | `pages/FullSite.ets:182-205`: name gate and wizard step. |
| 82 | Invalid required data | PARTIAL | PASS | `pages/FullSite.ets:96-125`: host syntax/duplicate checks. |
| 83 | Choose design | PASS | PASS | `pages/FullSite.ets:190-203`: design selection. |
| 84 | Domain and create | PARTIAL | PARTIAL | `pages/Index.ets:223-245`; `pages/FullSite.ets:96-125`: controlled registration; remote provisioning contract unavailable. |
| 85 | Domain unavailable/failure | PARTIAL | PARTIAL | `pages/FullSite.ets:96-125`: error retains choices; service availability needs configured endpoint. |
| 86 | Exit wizard | PARTIAL | PASS | `pages/FullSite.ets:44-60`: discard confirmation. |
| 87 | Browse themes/details | PARTIAL | PASS | `pages/FullSite.ets:223-240`: details and local preview. |
| 88 | Activate theme | PARTIAL | PASS | `core/FullMySite.ts:129-135`; `pages/FullSite.ets:62-66`: controlled activation receipt. |
| 89 | Create menu | PASS | PASS | `core/FullMySite.ts:53-67`: menu creation. |
| 90 | Edit menu order | PASS | PASS | `core/FullMySite.ts:73-127`: edit/reorder/parent checks. |
| 91 | Delete menu/item | PASS | PASS | `core/FullMySite.ts:67-97`; `pages/FullSite.ets:49-59`: confirmed deletion. |
| 92 | Site capability change | PARTIAL | PASS | `core/FullMySitePort.ts:49-125`; `pages/FullSite.ets:149-180`: action guards. |
| 93 | General settings | PARTIAL | PASS | `core/FullAdmin.ts:36-45`; `core/FullControlled.ts:98-137`: validated local settings and activity. |
| 94 | Theme/language/account | PARTIAL | PARTIAL | `pages/FullAdmin.ets:65-100`: selectors exist; app-wide theme/language effect remains absent. |
| 95 | Clear cache | PARTIAL | PARTIAL | `core/FullAdmin.ts:71-75`: cached reads cleared; media/snapshot cache not actually cleared. |
| 96 | Members/subscribers | PARTIAL | PASS | `pages/FullAdmin.ets:111-153`: local people/subscriber tabs. |
| 97 | Invite member | PARTIAL | PASS | `core/FullControlled.ts:104-110`: controlled invite record. |
| 98 | Change role | PARTIAL | PASS | `core/FullControlled.ts:111-116`: controlled role change. |
| 99 | Remove/cancel invite | PARTIAL | PASS | `core/FullControlled.ts:111-116`: controlled remove/cancel. |
| 100 | Browse/search plugins | PARTIAL | PASS | `pages/FullAdmin.ets:159-184`: plugin search/filter. |
| 101 | Install/activate plugin | PARTIAL | PASS | `core/FullControlled.ts:123-134`: controlled install/activate. |
| 102 | Disable/auto-update | PARTIAL | PASS | `core/FullControlled.ts:129-134`: controlled deactivate/auto-update. |
| 103 | Activity log filters | PARTIAL | PASS | `pages/FullAdmin.ets:186-205`: matching event type/date filters. |
| 104 | Backups/restore status | PARTIAL | PARTIAL | `core/FullControlled.ts:117-123`: restore is explicitly simulated, not a real site restore. |
| 105 | Monitor diagnostics | PARTIAL | PARTIAL | `core/FullControlled.ts:64-67`: diagnostic catalog is simulated, not a probe. |
| 106 | Admin capability change | PARTIAL | PASS | `core/FullMySitePort.ts:49-125`; `pages/FullAdmin.ets:111-184`: action checks. |
| 107 | Cross-site/failed operations | PARTIAL | PASS | `pages/FullAdmin.ets:15-30`; `core/FullMySitePort.ts:23-49`: scope reset/guard. |
| 108 | Reader categories | PARTIAL | PASS | `pages/FullReaderJetpack.ets:28-38,75-89`: controlled category projection. |
| 109 | Reader search | PARTIAL | PASS | `pages/FullReaderJetpack.ets:28-38,89-95`: controlled search. |
| 110 | Follow/unfollow tag | PARTIAL | PASS | `core/FullReaderJetpack.ts:97-100`: scoped controlled tag follow. |
| 111 | Reader article detail | PARTIAL | PASS | `pages/FullReaderJetpack.ets:96-112`: controlled article detail. |
| 112 | Save/unsave article | PARTIAL | PASS | `core/FullReaderJetpack.ts:79-84`: controlled saved state. |
| 113 | Like/unlike article | PARTIAL | PASS | `core/FullReaderJetpack.ts:85-90`: controlled like state/count. |
| 114 | Comment on article | PARTIAL | PASS | `core/FullReaderJetpack.ts:91-96`: controlled comments. |
| 115 | Reblog to site | PARTIAL | PARTIAL | `core/FullSnapshot.ts:125-144`: local reblog draft/post only, no remote publish. |
| 116 | Mute/report | PARTIAL | PASS | `core/FullControlled.ts:180-187`: controlled mute/report. |
| 117 | Backup/restore | PARTIAL | PARTIAL | `core/FullControlled.ts:139-144`: restore simulation only. |
| 118 | Security scan | PARTIAL | PARTIAL | `core/FullControlled.ts:144-146`: scan simulation only. |
| 119 | Social connection | PARTIAL | PARTIAL | `core/FullControlled.ts:147-155`: connection simulation only. |
| 120 | Blaze campaign | PARTIAL | PARTIAL | `core/FullControlled.ts:156-162`: campaign simulation only. |
| 121 | QR authorization | PARTIAL | PARTIAL | `core/FullControlled.ts:163-171`: local QR test, no camera/device authorization. |
| 122 | Invalid QR/failure recovery | PARTIAL | PASS | `pages/FullReaderJetpack.ets:172-185`; `core/FullControlled.ts:163-171`: stale QR proof cleared; invalid input fails. |
| 123 | Capability/site isolation | PARTIAL | PASS | `core/FullMySitePort.ts:23-49`; `core/FullController.ts:58-76`: scope/action guard. |

**Closure counts: 85 PASS | 38 PARTIAL | 0 FAIL | 0 UNABLE TO VERIFY = 123.** Initial counts remain 13 PASS | 92 PARTIAL | 18 FAIL | 0 UNABLE TO VERIFY.

### Updated integration verdicts (same 11 areas)

| Area | Initial | Closure | Evidence and boundary |
| --- | --- | --- | --- |
| 01 Pages | PARTIAL | PASS | `pages/FullShell.ets:101-105` routes to the retained `MigrationWorkspace`; `pages/Index.ets:1278-1284` renders it. Static navigation path is intact. |
| 02 Support | PARTIAL | PASS | `pages/FullShell.ets:124-127,148-151` routes Support to the legacy workspace. |
| 03 Site Picker | PARTIAL | PARTIAL | `pages/FullShell.ets:38-47`; `pages/Index.ets:186-221` rescope all ports from the legacy selected site. Mid-request/device behavior is untested. |
| 04 Stats | PARTIAL | PASS | `pages/FullShell.ets:112-119` retains Stats legacy route. |
| 05 Domains | PARTIAL | PASS | `pages/FullShell.ets:112-119` retains Domains legacy route; new site availability uses `core/StatefulMigrationProvider.ts:408-459`. |
| Welcome, login, help, back | PARTIAL | PARTIAL | Existing `pages/Index.ets:790-901` route surface remains; new tab/feature back stack needs a device navigation check. |
| Authenticated posts/media/comments | FAIL | PARTIAL | `pages/Index.ets:264-273` adds explicit connected shortcuts, but `FullSnapshot` and `Runtime` still own separate collections. The shortcuts avoid hiding the authenticated path; they do not reconcile rows. |
| Authenticated Reader | PARTIAL | PARTIAL | `pages/FullShell.ets:129-137` retains WordPress Reader and labels separate tools; controlled local collection remains distinct (`pages/FullReaderJetpack.ets:50-120`). |
| Cloud account and block editor | PARTIAL | PARTIAL | Existing cloud route persists (`pages/Index.ets:825-829`) and new editor embeds `BlockEditor` (`pages/FullEditorial.ets:299-301`); device navigation/editor flush remains untested. |
| Full gateway | PARTIAL | PARTIAL | `platform/FullRuntime.ets:95-139` validates scoped HTTPS envelopes; `core/FullContentPort.ts:154-184` supplies changed IDs/upload payload. No configured service implements or verifies the generic contract here. |
| Private snapshot durability | UNABLE TO VERIFY | UNABLE TO VERIFY | `platform/FullRuntime.ets:30-53` uses stage/fsync/rename; API 23 cold restart and crash windows require a device run. |

Integration closure counts: **4 PASS | 6 PARTIAL | 0 FAIL | 1 UNABLE TO VERIFY** (11 areas). These counts are separate from 123 scenario verdicts.

### Remaining fixable issues and live boundaries

1. `pages/FullEngagement.ets:107-151` cancels the old device reminder before saving replacement settings, and cancels a reminder before persisting its removal. If `saveSettings` fails, the old stored ID can refer to a canceled schedule. Preserve or restore the effective prior schedule on persistence failure.
2. `pages/FullEditorial.ets:429` still states “Publishing needs a connected service” in controlled local mode, while `core/FullPosts.ts:81-94` now confirms local publication. Make the text mode-aware.
3. The full collection and authenticated `Runtime`/Reader still have separate truth paths; configured gateway paging requires complete collection responses, and remote batch moderation does not expose partial per-item receipts. These are integration contracts, not proven offline defects.
4. API 23 compilation, image transform/file URI display, reminder permission/delivery/restart reconciliation, cold-restart durability, and mid-request site switch need device evidence. No service or device outcome is inferred from a controlled simulation.

### Static analyzer candidates (separate from integration)

`.hometrans/logic-full/static.log` still records zero unambiguous gates and 11 candidates: full-size hit testing at `CapturedHelp.ets:92`, `CapturedLogin.ets:94,131,134`, and `MigrationWorkspace.ets:621`; one constant coordinate at `CapturedLogin.ets:101`; unset container alignment at `CapturedLogin.ets:49,131` and `WordPressModernViews.ets:74,127,186`. These require Android layout/screenshot and tap evidence. No scenario or integration verdict was downgraded solely on lexical candidates.

Closure method: current source and repair handoffs were read without Git, source changes, builds, or device execution. The historical first-round report above remains unchanged in meaning.


## Final targeted-repair verification delta

Only the 38 scenarios marked PARTIAL in the preceding closure are revisited below. The other 85 PASS verdicts remain unchanged. Acceptance remains the explicitly controlled offline workflow, with gateway branches inspected statically. Test evidence: `.hometrans/tests-full/results.tap` reports **73/73 pass**; `preserved.tap` reports **31/31 pass**. Five 01–05 contract artifacts report **66/66 finalPassed** (13+13+13+13+14). `baseline.tap` reports **152/153 pass**: its one ENOENT is an absent external benchmark `native-reference.json` for `reader_media.test.cjs`, so it is an infrastructure gap rather than proof of a product regression. No tests/build/device runs were initiated in this audit.

| # | Prior closure | Final | Final evidence / limit |
| --- | --- | --- | --- |
| 4 | PARTIAL | PASS | `core/FullPosts.ts:40-53` accepts scoped gateway author catalog and local author chips. |
| 5 | PARTIAL | PASS | `core/FullContentPort.ts:119-186` merges/deduplicates page receipts and keeps prior rows on error. |
| 12 | PARTIAL | PASS | `core/FullPosts.ts:10-20,125-168` persists up to 50 keyed drafts and exposes autosave phase. |
| 16 | PARTIAL | PASS | `core/FullPosts.ts:35-79` promotes due controlled-local scheduled posts on active timer/reopen. |
| 19 | PARTIAL | PARTIAL | `core/FullPosts.ts:125-168`; `platform/FullMediaBytes.ets:14-72`: persisted drafts/bytes, but no device restart proof. |
| 20 | PARTIAL | PARTIAL | `core/FullPosts.ts:55-79`; `pages/FullEditorial.ets:256-269`: deduped media markers, but service upload/BlockEditor device behavior unproven. |
| 21 | PARTIAL | PARTIAL | `pages/Index.ets:186-221,264-273`: scoped ports and connected shortcuts; baseline data owners remain separate. |
| 26 | PARTIAL | PASS | `core/FullContentPort.ts:119-186`: page-aware retry/merge with stable prior rows. |
| 29 | PARTIAL | PASS | `core/FullContentPort.ts:216-231`; `core/FullMedia.ts:32-38`: failed-ID receipt restores failed media. |
| 33 | PARTIAL | PARTIAL | `platform/FullMediaBytes.ets:14-72`: persisted byte source, cold restart still needs device proof. |
| 36 | PARTIAL | PARTIAL | `platform/FullImageTransform.ets:1-51`: real byte transform; ImageKit and file URI need device proof. |
| 38 | PARTIAL | PARTIAL | `core/FullContentPort.ts:94-109`; `platform/FullMediaBytes.ets:14-72`: scope keys, device switch untested. |
| 43 | PARTIAL | PASS | `core/FullContentPort.ts:119-186`: comment page-aware error/retry/merge. |
| 52 | PARTIAL | PASS | `core/FullComments.ts:65-101`: batch receipt maps failed IDs, preserving failed rows. |
| 53 | PARTIAL | PASS | `core/FullComments.ts:65-101`: partial spam/trash receipt and targeted undo. |
| 54 | PARTIAL | PASS | `core/FullComments.ts:65-101`: partial delete receipt restores failed IDs. |
| 60 | PARTIAL | PARTIAL | `core/FullContentPort.ts:94-109,151-186`: scope guard; device race untested. |
| 63 | PARTIAL | PASS | `core/FullContentPort.ts:151-186`: notification page retry retains old data. |
| 67 | PARTIAL | PASS | `pages/FullEngagement.ets:95-115`: linked comment/post like precedes notice sync. |
| 70 | PARTIAL | PASS | `pages/FullEngagement.ets:115-136`: liker pagination and profile projection. |
| 72 | PARTIAL | PARTIAL | `pages/FullEngagement.ets:293-313`: generic prompt retry; unavailable feature-specific answer gating not established. |
| 73 | PARTIAL | PARTIAL | `pages/FullEngagement.ets:145-193`; `platform/FullReminders.ets:17-27`: ordering repaired, delivery needs device proof. |
| 74 | PARTIAL | PARTIAL | `pages/FullEngagement.ets:194-207`: save-before-cancel rollback; device reconciliation untested. |
| 75 | PARTIAL | PARTIAL | `platform/FullReminders.ets:4-16`: permission/settings path; denial return needs device proof. |
| 76 | PARTIAL | PARTIAL | `core/FullNotifications.ts:25-38`; `pages/FullEngagement.ets:145-207`: scoped settings, device schedule switch untested. |
| 79 | PARTIAL | PARTIAL | `pages/Index.ets:186-221`: scope reset; on-device mid-request switch untested. |
| 84 | PARTIAL | PASS | `core/StatefulMigrationProvider.ts:408-459`: validated local registration or gateway provision receipt. |
| 85 | PARTIAL | PASS | `core/StatefulMigrationProvider.ts:408-459`; `pages/FullSite.ets:95-125`: availability/retry/error path. |
| 94 | PARTIAL | PASS | `pages/FullAdmin.ets:87-115`: validated choices call app language/color APIs; device display untested. |
| 95 | PARTIAL | PARTIAL | `core/FullAdmin.ts:71-75`: clears cached reads; media/snapshot cache not comprehensively cleared. |
| 104 | PARTIAL | PARTIAL | `core/FullControlled.ts:148-162`: controlled settings/plugin backup restore; full remote site restore unavailable. |
| 105 | PARTIAL | PASS | `core/FullControlled.ts:68-75`: diagnostics now scoped and derived from local state. |
| 115 | PARTIAL | PARTIAL | `core/FullSnapshot.ts:125-144`: controlled reblog record only; remote publication requires service. |
| 117 | PARTIAL | PARTIAL | `core/FullControlled.ts:148-162`: controlled backup scope is settings/plugins, not full site restore. |
| 118 | PARTIAL | PARTIAL | `pages/FullReaderJetpack.ets:236-245`: local plugin check, external security scan absent. |
| 119 | PARTIAL | PARTIAL | `core/FullControlled.ts:147-155`: local connection simulation, no OAuth. |
| 120 | PARTIAL | PARTIAL | `core/FullControlled.ts:156-162`: no charge/promotion; gateway effect untested. |
| 121 | PARTIAL | PARTIAL | `pages/FullReaderJetpack.ets:177-208`: ScanKit QR read/inspect path, camera and authorization need device/service. |

**Final scenario totals: 102 PASS | 21 PARTIAL | 0 FAIL | 0 UNABLE TO VERIFY = 123.** The final delta changes 17 of 38 prior PARTIAL verdicts. PASS remains a static/host-test assessment, not a device or external-service claim.

### Final integration verification

| Area | Final | Evidence / limit |
| --- | --- | --- |
| 01 Pages | PASS | 13/13 contract cases; `pages/FullShell.ets:101-105` retains legacy route. |
| 02 Support | PASS | 13/13 contract cases; `pages/FullShell.ets:124-127` retains route. |
| 03 Site Picker | PARTIAL | 13/13 contract cases and `pages/Index.ets:186-221` scope resync; mid-request device switching untested. |
| 04 Stats | PASS | 13/13 contract cases; `pages/FullShell.ets:112-119` retains route. |
| 05 Domains | PASS | 14/14 contract cases; `core/StatefulMigrationProvider.ts:408-459` adds availability/provision receipt. |
| Welcome/login/help/back | PARTIAL | Preserved routes and 31/31 preservation tests; device back-stack still untested. |
| Authenticated posts/media/comments | PARTIAL | Connected shortcuts exist (`pages/Index.ets:264-273`); Full and Runtime collections remain distinct. |
| Authenticated Reader | PARTIAL | Reader route remains (`pages/FullShell.ets:129-137`); controlled local Reader remains separate. |
| Cloud account/block editor | PARTIAL | Static routes remain; on-device auth/editor round trip untested. |
| Full gateway | PARTIAL | Scope and response guards plus page/failed-ID receipts exist (`platform/FullRuntime.ets:95-139`; `core/FullContentPort.ts:151-231`); no configured service tested. |
| Private snapshot durability | UNABLE TO VERIFY | Stage/fsync/rename code remains; API 23 cold restart/crash proof unavailable. |

**Final integration totals: 4 PASS | 6 PARTIAL | 0 FAIL | 1 UNABLE TO VERIFY = 11.** The 11 static layout candidates remain separate and unproven; `.hometrans/logic-full/static.log` has zero unambiguous gates.

### Remaining issues

The primary open product boundary is separate Full versus authenticated Runtime/Reader state. Remote WordPress, Jetpack restore/scan, social OAuth, Blaze payment/publication, and QR login need configured services; local previews do not claim those effects. API 23 device checks are still needed for scheduled reminder delivery/rollback, image transformation display, camera QR scanning, cold restart, and site-switch races. The external missing benchmark fixture prevents a clean 153/153 baseline harness result.

### Final correction for scenarios 72 and 95

The final targeted-repair table above retains its recorded 102/21 result. A check against the exact spec steps warrants two corrections:

| # | Prior final | Corrected final | Evidence |
| --- | --- | --- | --- |
| 72 | PARTIAL | PASS | `pages/FullEngagement.ets:317-325` hides Answer when the prompt action is unavailable or the load fails, explains that the prompt is unavailable, and offers **Retry prompt**. The prompt list also has retry and empty states at `:373-375`; `core/FullContentPort.ts:151-186` reprojects a successful retry. These cover all three steps in the controlled workflow. |
| 95 | PARTIAL | PASS | `pages/FullAdmin.ets:44-47,125-126` shows an explicit **Clear cached reads** confirmation and inert Cancel; `core/FullAdmin.ts:68-71` clears read caches only after success, retries, and returns failure; `core/FullController.ts:33-38` invalidates cached loads while retaining account and selected scope. Private originals, drafts, snapshots, and media bytes are authoritative user data, not disposable cache. The limited, accurately labeled cache action meets the spec without deleting them. |

**Corrected final scenario totals: 104 PASS | 19 PARTIAL | 0 FAIL | 0 UNABLE TO VERIFY = 123.** Integration totals remain 4 PASS | 6 PARTIAL | 0 FAIL | 1 UNABLE TO VERIFY (11 areas). Device and external-service limits stated above are unchanged.
