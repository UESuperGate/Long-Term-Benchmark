# Multi-Project Benchmark Registry

This directory contains benchmark batches whose Android source is not Element X.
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

The legacy Element X suite remains under `benchmark_tasks/` and `migrations/`.
New project catalogs are admitted only after their accepted tasks have immutable
Android refs and complete Android/ArkTS runtime calibration. Source conformance,
adapter readiness, and transport status are diagnostics rather than benchmark
metrics.

## Accepted Tasks

| Project | Task | Android boundary | Canonical cases |
|---|---|---|---:|
| Signal | Unified media keyboard | `v8.28.4` -> `v8.30.0` | 10 |
| Signal | Sticker management | `v7.40.2` -> `v7.43.1` | 10 |
| Signal | Responsive media editor | `v8.22.2` -> `v8.23.0` | 10 |
| Signal | Phone-numberless registration | `v8.26.4` -> `v8.28.0` | 10 |
| Signal | Portable voice-note waveforms | `v8.28.4` -> `v8.30.0` | 10 |
| Signal | Passkey two-factor lifecycle | `v8.30.3` -> `v8.34.0` | 10 |
| Signal | Paged media viewer | `v8.31.2` -> `v8.34.0` | 10 |
| WordPress | Modern pages list | `26.8` -> `26.9` | 10 |
| WordPress | Unified support | `26.8` -> `26.9` | 10 |
| WordPress | Redesigned site picker | `24.6` -> `24.7` | 10 |
| WordPress | Interactive New Stats | `27.1` -> `27.6` | 10 |
| WordPress | All Domains management | `23.6` -> `23.7` | 10 |
| WordPress | Site Monitoring | `24.1` -> `24.2` | 10 |
| WordPress | Reader navigation and filtering | `24.1` -> `24.2` | 10 |
| WordPress | Rich notifications | `24.3` -> `24.4` | 10 |
| WordPress | Application Password login | `25.9` -> `26.0` | 10 |
| Wikipedia | Reading challenge | `r/50579-r-2026-04-14` -> `r/50585-r-2026-05-06` | 10 |
| Wikipedia | Hybrid search | `r/50566-r-2026-02-04` -> `r/50574-r-2026-03-20` | 10 |
| Wikipedia | Personalized Home feed | `r/50586-r-2026-05-12` -> `r/50590-r-2026-05-28` | 10 |
| Wikipedia | Saved articles and collections | `r/50600-r-2026-07-28` -> `r/50603-r-2026-08-25` | 10 |
| Wikipedia | Evergreen account encouragement | `r/50603-r-2026-08-25` -> `beta/50604-beta-2026-09-02` | 10 |
| Wikipedia | Donation Reminder V3 lifecycle | `r/50603-r-2026-08-25` -> `r/50605-r-2026-09-08` | 10 |
| Wikipedia | Home feed read aloud | `beta/50608-beta-2026-09-15` -> `r/50610-r-2026-10-06` | 10 |
| Wikipedia | Year in Review 2026 | `r/50611-r-2026-10-07` -> `r/50614-r-2026-10-20` | 10 |
| Wikipedia | Recommended-reading notification experiment | `r/50614-r-2026-10-20` -> `beta/50615-beta-2026-10-29` | 10 |

Every task has a platform-neutral canonical transition contract and matched
Android/ArkTS runtime adapters. Calibration is base `0/10`, final `10/10` on
both platforms, with no unscored cases. Android scoring runs through installed
application owners on an API 37 emulator; ArkTS scoring launches EntryAbility
and the production ArkUI page owner on OpenHarmony API 23.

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

