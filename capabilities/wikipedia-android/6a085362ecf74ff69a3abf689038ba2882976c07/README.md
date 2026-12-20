# Wikipedia SPEC-01 / SRC-01 — r/50566

Android commit `6a085362ecf74ff69a3abf689038ba2882976c07` (`r/50566-r-2026-02-04`), variant **prodDebug**.

`agentResult=false`, `taskBindingsChanged=false`. No VER-01 / BENCH-01. Does not modify `clients/wikipedia-android/provenance/`.

## Regenerators

| Batch | Seed | Command |
|---|---|---|
| Foundational (12) | `_seed/foundational-batch-20261214.json` | `python generate_foundational_spec01.py` → domain files + `batch-summary-foundational.json` |
| Traffic reader/content (10) | `_seed/traffic-batch-20261214.json` | `python generate_traffic_spec01.py` → traffic domain files + `batch-summary-traffic.json` |
| Secondary (14) | `_seed/secondary-batch-20261214.json` | `python generate_secondary_spec01.py` → secondary domain files + `batch-summary-secondary.json` |
| Remaining first-version (30) | `_seed/remaining-batch-20261214.json` | `python generate_remaining_spec01.py` → remaining domain files + cumulative `batch-summary.json` |

Do not invent `dual_pass` without real `audits/wikipedia_full_migration_20261210/**/report.json` paths. Mark unverified / single-end / `not_mapped` honestly. After foundational, traffic, or secondary regen, re-run `generate_remaining_spec01.py` to refresh the cumulative summary.

## Domains covered (66 / 66 first-version)

| Group | Domains |
|---|---|
| Account / auth / login | `app/auth`, `app/login`, `app/csrf`, `app/createaccount`, `app/captcha`, `app/onboarding` |
| Persistence | `app/database`, `app/offline`, `app/savedpages` |
| Network / transport | `app/dataclient`, `app/connectivity` |
| Navigation / shell | `app/main`, `app/navtab`, `app/application_root`, `app`, `app/activity`, `app/model` |
| Reader / content | `app/page`, `app/bridge`, `app/search`, `app/readinglist`, `app/history`, `app/wiktionary`, `app/activitytab`, `app/games`, `app/yearinreview` |
| Media | `app/gallery`, `app/media`, `app/pageimages` |
| Publishing | `app/edit`, `app/talk`, `app/diff`, `app/descriptions`, `app/commons`, `app/suggestededits` |
| Settings / appearance | `app/settings`, `app/theme`, `app/language` |
| Discovery / activity | `app/feed`, `app/places`, `app/categories`, `app/random`, `app/watchlist`, `app/usercontrib` |
| Platform | `app/notifications`, `app/widgets`, `app/appshortcuts`, `app/donate`, `app/push`, `app/recurring` |
| Analytics | `analytics/testkitchen`, `app/analytics`, `app/events` |
| Foundation toolkit | `app/adapter`, `app/alphaupdater`, `app/compose`, `app/concurrency`, `app/extensions`, `app/installreferrer`, `app/json`, `app/mlkit`, `app/parcel`, `app/richtext`, `app/staticdata`, `app/util`, `app/views` |

Each domain has regenerable `scope.json`, `behaviors.json`, `evidence.json`, `verdict.json`, and thin `src-01.json`.

## Evidence snapshot (`batch-summary.json` cumulative)

- **253** behaviors across **66** domains (**66/66** first-version unit IDs)
- **42** strict dual native PASS (`dual_pass`)
- **7** dual-indirect
- **41** Harmony-only PASS
- **1** Android-only
- **162** unverified
- **0** domains `domainComplete=true`

Remaining-only slice (30 domains / 105 behaviors): **1** dual_pass (`app/descriptions` English short-description publish), **0** dual_indirect, **3** harmony_only (`app/yearinreview` chrome/geo), **0** android_only, **101** unverified/`not_mapped`.

Secondary-only slice (14 domains / 56 behaviors): **17** dual_pass, **0** dual_indirect, **18** harmony_only, **0** android_only, **21** unverified.

Traffic-only slice (10 domains / 44 behaviors): **19** dual_pass, **1** dual_indirect, **11** harmony_only, **1** android_only, **12** unverified.

## Open gaps (high level)

### Foundational
- Account challenge matrix, create-account dual, CSRF consumer matrix, Room migration, offline ownership/WorkScheduler/429, dataclient full Service surface, five-tab / a11y / external intents

### Traffic
- Reader a11y/RTL/font matrix; PCS residual Android TODOs (documented, not dual PASS)
- Search language-fallback Android dual; hybrid search is later-version (first_version gate only)
- Reading list REST sync blocked (private MW); Harmony export/import roundtrip incomplete (`android_only` export)
- Gallery TimedText: Harmony PASS / Android honest FAIL on frozen r/50566
- Media full interrupt/format matrix; download controls Harmony-only vs DownloadManager
- Edit section draft Android dual; selection/abuse-filter matrix open
- Talk publish/templates/subscription Android dual incomplete
- HistoryFragment visit/clear/filter: **no** linked PASS reports (all unverified)
- Settings theme/text/download + remaining Prefs matrix unverified; Home Feed settings are later-ref only

### Secondary
- Explore feed: Harmony-only featured/date/customize; Android Explore dual missing; later Home/interests not first-version
- Places: provider visual parity + precision/language/theme/a11y matrix open; location lifecycle Harmony-only
- Watchlist: watch/unwatch Harmony-only; expiry/pagination/full auth matrix unverified
- Usercontrib: pagination/filter/diff Harmony-only; full domain matrix open
- Notifications: filters/cache Harmony-only; push/polling/system actions unverified
- Widgets: Featured offline Harmony-only; Reading Challenge later-ref only
- App shortcuts: Places viewport + request retention Harmony-only; launcher l10n/a11y matrix open
- Onboarding: language/policy Harmony-heavy; l10n/a11y matrix open
- Categories: deeplink/API Harmony-only; full l10n/error matrix open
- Diff: list/pagination Harmony-only; patroller matrix open
- Language / theme: mostly Harmony-only; system suggestions / system-mode / Android dual open
- Wiktionary: link nav Harmony-only; lowercase fallback + error matrix unverified
- Random: shortcut dual only; pager/summary-feed/regression unverified

### Remaining (mostly `not_mapped`)
- `app/descriptions`: English short-description **dual_pass** (description-native-v7 / android-description-native-v6); tutorial/review/non-en/Commons caption matrix open
- `app/yearinreview`: Harmony-only chrome + geo/fundraising deepen; Android dual + remote-config/capture/checkout open
- Analytics / Test Kitchen / in-process events: no shared-client mapping
- Donate / push / recurring / games / suggested edits / commons / activity tab: Android inventory only (or task_slice ≠ dual)
- Foundation toolkit (`adapter`, `compose`, `concurrency`, `extensions`, `json`, `parcel`, `richtext`, `staticdata`, `util`, `views`, flavor splits `mlkit`/`installreferrer`/`alphaupdater`): not claimed as Harmony dual
- Shell leftovers (`app`, `app/activity` BaseActivity family, `app/model`): do not confuse with unrelated Harmony `Activity.ts` watchlist helpers

SRC-01 remains thin: source sets / flavors discoverable; **no** dependency-closure claim.

See per-domain `verdict.json` for ID lists.
