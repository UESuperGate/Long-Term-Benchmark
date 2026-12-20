# Multi-Project Benchmark Registry

This directory contains project-scoped benchmark batches, including Element X kit-v2 candidates.
Each project owns its task identifiers, source evidence, migrations, and result
manifests so that case counts and agent metrics cannot leak across projects.

```text
benchmark_projects/
  catalog.json
  <project>/
    catalog.json
    tasks/<task-id>/
    migrations/<task-id>/
    results/
```

The 17 accepted Element X tasks use `state_tests/`, `benchmark_tasks/`, and
`migrations/`; they have the same accepted status as the other projects.
The unified [inventory](../accepted_tasks.json) and
[task status document](../docs/accepted-task-status.md) cover all **38 accepted
tasks, 122 checkpoints and 544 testcases**. All 38 are recorded as complete for
real-ui and Android/ArkTS base/final calibration: 10 are locally verified and
28 were confirmed by the user on 2026-12-10 as completed on other machines.
Missing local archives for the latter are not unfinished work. No agent_result
is started by this update, and historical agent scores remain unchanged.

Project catalogs describe their own runner namespaces; the Element X kit-v2
catalog's empty accepted list does not exclude the 17 accepted tasks above.
New project catalogs are admitted only after their accepted tasks have immutable
Android refs and complete Android/ArkTS runtime calibration. Source conformance,
adapter readiness, and transport status are diagnostics rather than benchmark
metrics.

## Accepted Tasks in This Directory

The table below lists 21 accepted tasks. Together with the 17 Element X tasks
linked above, they form the unified set of 38.

| Project | Task | Android boundary | Canonical cases |
|---|---|---|---:|
| Signal | Unified media keyboard | `v8.28.4` -> `v8.30.0` | 13 |
| Signal | Sticker management | `v7.40.2` -> `v7.43.1` | 13 |
| Signal | Responsive media editor | `v8.22.2` -> `v8.23.0` | 13 |
| Signal | Phone-numberless registration | `v8.26.4` -> `v8.28.0` | 13 |
| Signal | Portable voice-note waveforms | `v8.28.4` -> `v8.30.0` | 13 |
| Signal | Passkey two-factor lifecycle | `v8.30.3` -> `v8.34.0` | 13 |
| Signal | Paged media viewer | `v8.31.2` -> `v8.34.0` | 13 |
| WordPress | Modern pages list | `26.8` -> `26.9` | 13 |
| WordPress | Unified support | `26.8` -> `26.9` | 13 |
| WordPress | Redesigned site picker | `24.6` -> `24.7` | 13 |
| WordPress | Interactive New Stats | `27.1` -> `27.6` | 13 |
| WordPress | All Domains management | `23.6` -> `23.7` | 14 |
| Wikipedia | Reading challenge | `r/50579-r-2026-04-14` -> `r/50585-r-2026-05-06` | 14 |
| Wikipedia | Hybrid search | `r/50566-r-2026-02-04` -> `r/50574-r-2026-03-20` | 14 |
| Wikipedia | Personalized Home feed | `r/50586-r-2026-05-12` -> `r/50590-r-2026-05-28` | 14 |
| Wikipedia | Saved articles and collections | `r/50600-r-2026-07-28` -> `r/50603-r-2026-08-25` | 14 |
| Wikipedia | Evergreen account encouragement | `r/50603-r-2026-08-25` -> `beta/50604-beta-2026-09-02` | 14 |
| Wikipedia | Donation Reminder V3 lifecycle | `r/50603-r-2026-08-25` -> `r/50605-r-2026-09-08` | 14 |
| Wikipedia | Home feed read aloud | `beta/50608-beta-2026-09-15` -> `r/50610-r-2026-10-06` | 14 |
| Wikipedia | Year in Review 2026 | `r/50611-r-2026-10-07` -> `r/50614-r-2026-10-20` | 14 |
| Wikipedia | Recommended-reading notification experiment | `r/50614-r-2026-10-20` -> `beta/50615-beta-2026-10-29` | 14 |

These 21 tasks contain **64 checkpoints and 283 testcases**. The full 38-task
inventory contains 3–5 checkpoints per task. Four-way calibration covers
Android and ArkTS, each with base and final. The calibration requirement is
base `0/N`, final `N/N`, with `notScored=0`; actual local evidence and externally
confirmed completion are distinguished in the unified task status document.

## 2026-11-09 Integrity Audit

`scripts/audit_hardcoded_final_states.py` checks every ground-truth final for
canonical expected states embedded verbatim, i.e. fixture-keyed lookup tables
instead of migrated upstream behavior. Findings
([report](results/integrity_audit_20261109/hardcoded-final-states.json)):

| Task | Affected platform | Disposition |
|---|---|---|
| WordPress 06 Site Monitoring | Android, ArkTS (10/10 each) | moved to `excludedTaskIds` |
| WordPress 07 Reader navigation | Android, ArkTS (10/10 each) | moved to `excludedTaskIds` |
| WordPress 08 Rich notifications | Android, ArkTS (10/10 each) | moved to `excludedTaskIds` |
| WordPress 09 Application Password login | Android, ArkTS (10/10 each) | moved to `excludedTaskIds` |
| WordPress 03 Site picker | ArkTS (10/10) | `platformInvalidations` |
| WordPress 04 New Stats | ArkTS (10/10) | `platformInvalidations` |
| Signal 06 Numberless registration | ArkTS (hardcoded state literals) | `platformInvalidations` |

WordPress 06–09 remain in the historical audit table above and are excluded from
the current accepted-task table and totals. WordPress 03/04 and Signal 06 were
revalidated in the [2026-12-09 real-ui calibration](../audits/real_ui_remaining10_20261209/README.md).
MiniMax-M3 results for the historically affected
cells are kept as recorded and are not benchmark-valid; MiniMax-M3 is no longer
available and those cells are not re-run. New tasks must pass this audit, and
must start from real upstream code slices rather than stub bases, before their
agent_result is accepted. New agent runs use OpenCode with
`aisecurity-deepseek/deepseek-v4.1-flash`.

## Kit-v2 Extension (in calibration)

New tasks are built with `benchmark_projects/kit/`: base and final are focused ports of the
upstream Kotlin sources at the task boundary (same packages and class names) with the SDK behind
fixture-backed leaves, ported again to ArkTS. Each task publishes an `integration_contract.md` that
names the page owner API and snapshot schema, never expected values, and defines **3–5 independent subtask `checkpoints`**
(strict 100%-case pass per checkpoint; scored via `semanticCheckpoint` alongside `semanticTestcase` and `scripts/summarize_agent_checkpoints.py`). Scoring executes episodes through a live foreground-mounted UI owner on the API 37 Android emulator (`activityMounted` and `uiRendered` across real steps) and `EntryAbility` / ArkUI `pages/Index` on the API 23 OpenHarmony emulator (`appScreenOwner` / live UI step rendering), four-way calibrated at `base` `0/774` (`0/130` checkpoints) and `final` `774/774` (`130/130` checkpoints) across all 28 cells (14 tasks) with `notScored=0`.

| Task | Android boundary | Cases (public examples) | Checkpoints | Four-way calibration | DeepSeek agent_result (hidden scenarios) | Status |
|---|---|---:|---:|---|---|---|
| `element-x-android/01_timeline_multi_forward` | `v26.09.4` -> `v26.10.1` | 28 (3) | 4 | base 0/28, final 28/28 on both | earlier 17-case run: Android 11/17, ArkTS 17/17 (re-run pending after expansion) | candidate (expanded) |
| `element-x-android/02_global_search_history` | `v26.09.2` -> `v26.10.0` | 22 (3) | 4 | base 0/22, final 22/22 on both | Android 22/22, ArkTS 22/22 | saturated |
| `element-x-android/03_read_notification_cleanup` | `v26.09.4` -> `v26.10.0` | 12 (3) | 3 | base 0/12, final 12/12 on both | Android 12/12, ArkTS 12/12 | saturated |
| `element-x-android/04_multi_account_share` | `v26.09.4` -> `v26.10.1` | 26 (3) | 4 | base 0/26, final 26/26 on both | earlier 15-case run: A 11/15, H 13/15; requirement clarified, re-run pending after expansion | candidate (expanded) |
| `element-x-android/05_multi_account_announcements` | `v26.09.4` -> `v26.10.1` | 29 (3) | 5 | base 0/29, final 29/29 on both | pending | candidate (expanded) |
| `element-x-android/06_multi_account_permalink_routing` | `v26.10.1` -> `v26.11.0` | 28 (3) | 5 | base 0/28, final 28/28 on both | pending | candidate |
| `signal-android/10_sticker_favorites` | `v8.30.3` -> `v8.33.2` | 28 (3) | 5 | base 0/28, final 28/28 on both | pending | candidate (expanded) |
| `signal-android/11_video_trim_and_multicapture` | `v8.30.3` -> `v8.32.0` | 28 (3) | 5 | base 0/28, final 28/28 on both | pending | candidate |
| `wordpress-android/10_rs_comments_list` | `26.9` -> `27.0` | 31 (3) | 5 | base 0/31, final 31/31 on both | earlier 20-case run: ArkTS 19/20; re-run pending after expansion | candidate (expanded) |
| `wordpress-android/11_rs_posts_redesign` | `27.0` -> `27.7` | 30 (3) | 5 | base 0/30, final 30/30 on both | pending | candidate (expanded) |
| `wordpress-android/12_prepublish_tags_and_rs_taxonomies` | `27.1` -> `27.6` | 28 (3) | 5 | base 0/28, final 28/28 on both | pending | candidate |
| `wikipedia-android/10_editor_choice_funnel` | `r/50600` -> `r/50610` | 39 (3) | 5 | base 0/39, final 39/39 on both | earlier 31-case run: A 24/31, H 29/31; requirement clarified, re-run pending after expansion | candidate (expanded) |
| `wikipedia-android/11_semantic_search_dive` | `r/50612-r-2026-10-19` -> `r/50616-r-2026-11-03` | 30 (3) | 5 | base 0/30, final 30/30 on both | pending | candidate (expanded) |
| `wikipedia-android/12_foryou_places_and_games_modules` | `r/50590-r-2026-05-28` -> `r/50598-r-2026-07-13` | 28 (3) | 5 | base 0/28, final 28/28 on both | pending | candidate |

Difficulty policy (2026-11-09): with every scenario public, DeepSeek-V4.1-Flash solved Element X
01–03 completely on both platforms (no leakage; tool calls stayed inside the candidate). Adding
interaction cases did not change that, so agent inputs now expose only example scenarios
(`publicScenarioCaseIds` in `task.json`); the remaining cases are hidden but scored. With hidden
scenarios (run `kitv2_deepseek_v41_flash_hidden_20261109`), 02 and 03 still scored N/N on every
cell: they are marked `saturatedTaskIds` and left out of the accepted set rather than padded with
cases the requirement does not support. Later tasks are built with a larger scope from the start
(WordPress 10: a new list implementation with paging, search and batch moderation; Wikipedia 10:
editor choice, browser round trip, intent routing and the analytics funnel across five screens).
A task is accepted once a fresh agent run gives a non-degenerate pass rate on each platform cell.
Every failing case is also diffed against the requirement before acceptance; when a failure comes
from an ordering or value the requirement does not pin down, the wording is clarified, the earlier
result is kept under `superseded-ambiguous-requirement/`, and the cell is re-run.

## 2026-11-03 Deep-Mining MiniMax-M3 Result

The latest OpenCode + MiniMax-M3 run is
[`deep_mining_06_09_minimax_m3_20261103`](results/deep_mining_06_09_minimax_m3_20261103/run-manifest.json).
It covers the ten tasks added in this batch. All 40 base/final calibration
cells have the required `0/10` and `10/10` polarity with no unscored cases.

MiniMax initially returned HTTP 402 after 10 of the 20 agent platform cells,
then all interrupted cells were resumed after provider capacity recovered.
Every platform cell now has a formal result; the earlier interrupted
observations remain retained only as superseded audit history.

| Platform | Available cells | Code generation | Compile | Semantic testcases |
|---|---:|---:|---:|---:|
| Android | 10/10 | 10/10 (100.00%) | 8/10 (80.00%) | 1/100 (1.00%; 20 NS) |
| ArkTS | 10/10 | 10/10 (100.00%) | 9/10 (90.00%) | 0/100 (0.00%; 10 NS) |
| Combined | 20/20 | 20/20 (100.00%) | 17/20 (85.00%) | 1/200 (0.50%; 30 NS) |

The provider-availability audit records that no cells remain unavailable. Code
generation, compile, and semantic testcase pass rate remain the only benchmark
metrics.

## Deeper-Mining MiniMax-M3 Result

The latest OpenCode + MiniMax-M3 run is
[`deeper_mining_minimax_m3_runtime_20261023`](results/deeper_mining_minimax_m3_runtime_20261023/run-manifest.json).
It covers that run's three additional tasks. All 12 base/final calibration cells
have the required `0/10` and `10/10` polarity, and every agent testcase is
scored.

| Platform | Code generation | Compile | Semantic testcases |
|---|---:|---:|---:|
| Android | 3/3 (100.00%) | 3/3 (100.00%) | 2/30 (6.67%) |
| ArkTS | 3/3 (100.00%) | 3/3 (100.00%) | 1/30 (3.33%) |
| Combined | 6/6 (100.00%) | 6/6 (100.00%) | 3/60 (5.00%) |

| Project | Code generation | Compile | Semantic testcases |
|---|---:|---:|---:|
| Signal | 2/2 | 2/2 | 3/20 |
| WordPress | 2/2 | 2/2 | 0/20 |
| Wikipedia | 2/2 | 2/2 | 0/20 |

The retained transport, adapter, and isolation incidents are debugging
diagnostics only. Same-patch rescoring resolved every unavailable semantic row;
none of those incidents changes the three benchmark metrics above.

## Deep-Mining MiniMax-M3 Result

The latest OpenCode + MiniMax-M3 run is
[`deep_mining_minimax_m3_runtime_20261023`](results/deep_mining_minimax_m3_runtime_20261023/run-manifest.json).
It covers that run's six newly mined tasks; all 24 base/final calibration cells
have the required `0/10` and `10/10` polarity, and all agent cases are scored.

| Platform | Code generation | Compile | Semantic testcases |
|---|---:|---:|---:|
| Android | 5/6 (83.33%) | 6/6 (100.00%) | 8/60 (13.33%) |
| ArkTS | 5/6 (83.33%) | 6/6 (100.00%) | 6/60 (10.00%) |
| Combined | 10/12 (83.33%) | 12/12 (100.00%) | 14/120 (11.67%) |

| Project | Code generation | Compile | Semantic testcases |
|---|---:|---:|---:|
| Signal | 4/4 | 4/4 | 12/40 |
| WordPress | 4/4 | 4/4 | 2/40 |
| Wikipedia | 2/4 | 4/4 | 0/40 |

The two Wikipedia ArkTS cells retain an `isolation_unverified` diagnostic due
to missing terminal subagent-session metadata. Their code-generation, compile,
and runtime semantic results are still recorded independently; the diagnostic
is not counted as a benchmark metric.

## Earlier MiniMax-M3 Result

The formal OpenCode + MiniMax-M3 run is
[`multi_project_minimax_m3_runtime_v2_20261022`](results/multi_project_minimax_m3_runtime_v2_20261022/run-manifest.json).

| Platform | Code generation | Compile | Semantic testcases |
|---|---:|---:|---:|
| Android | 3/6 (50.00%) | 6/6 (100.00%) | 28/60 (46.67%) |
| ArkTS | 6/6 (100.00%) | 6/6 (100.00%) | 24/60 (40.00%) |
| Combined | 9/12 (75.00%) | 12/12 (100.00%) | 52/120 (43.33%) |

Only these three columns are benchmark metrics. Hidden evaluator compilation,
adapter selection, device transport, and provider status remain diagnostics.
The retained result bundle includes the canonical-report validation, per-cell
reports, reconstructable platform patches, generated-file inventories, and
artifact hashes; it does not contain an API key.

