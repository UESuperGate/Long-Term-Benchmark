# Explore-Skill Artifact Contract

Store one directory per candidate task (for full-client long-horizon specs in `Long-Term-Benchmark`, store under `benchmark_projects/full_client_specs/<project>/<task-id>/` alongside `requirement.md` and `state_spec.json`; legacy single-feature manifests use `tasks/<task-id>/`):

```text
benchmark_projects/full_client_specs/<project>/<task-id>/
  requirement.md
  state_spec.json
```

Legacy single-feature handoff layout:

```text
tasks/<task-id>/
  task.json
  requirement.md
  evidence.json
```

`task.json` is the machine-readable handoff:

```json
{
  "schemaVersion": 1,
  "taskId": "04_live_location",
  "title": "Live location lifecycle",
  "status": "accepted",
  "android": {
    "repository": "https://example/repo.git",
    "baseRef": "v1.2.0",
    "baseCommit": "...",
    "finalRef": "v1.3.0",
    "finalCommit": "..."
  },
  "releaseNotes": [{"text": "...", "source": "CHANGELOG.md"}],
  "functionalAreas": ["lifecycle", "persistence", "failure_recovery"],
  "stateSurfaces": ["manager", "store", "screen"],
  "eventEntrypoints": ["start", "stop", "restore", "expire"],
  "evidence": {
    "productionPaths": ["feature/src/main/..."],
    "testPaths": ["feature/src/test/..."],
    "commits": ["..."]
  },
  "nonGoals": ["Unchanged map-provider behavior"],
  "checkpoints": [
    {
      "checkpointId": "cp1_entry_and_permissions",
      "order": 1,
      "title": "Composer gating & location permission",
      "description": "Enforce room/thread eligibility and runtime permission flow before sharing.",
      "caseIds": ["ll_001", "ll_002"]
    },
    {
      "checkpointId": "cp2_active_share_lifecycle",
      "order": 2,
      "title": "Live share lifecycle & persistence",
      "description": "Start, restore, and persist active shares across room timeline and banners.",
      "caseIds": ["ll_003", "ll_004"]
    },
    {
      "checkpointId": "cp3_stop_timeout_recovery",
      "order": 3,
      "title": "Stop, expiry & failure recovery",
      "description": "Handle manual stop, expiry cleanup, and transient start/stop failures.",
      "caseIds": ["ll_005", "ll_006"]
    }
  ],
  "handoff": {"requirement": "requirement.md", "evidence": "evidence.json"}
}
```

Allowed status values are `accepted`, `rejected`, and `needs_review`. Use `needs_review` when release wording and implementation evidence disagree.

- `checkpoints` is an ordered list (`order: 1..M`) of 3–6 cohesive subtask milestones. `explore-skill` defines `checkpointId`, `order`, `title`, and `description`; `$testgen-skill` populates exact `caseIds` sized naturally from real requirements and composite boundaries (never a fixed per-task quota) so all canonical cases form an exact partition of `checkpoints` (with no empty checkpoints and no unassigned cases).

`requirement.md` must be a pure Product PRD containing the version boundary, user outcome, functional requirements, a `## Subtask Checkpoints` overview (without exposing hidden case IDs, 1-to-1 test checklists, internal class/file names, or oracle assertions), failure/recovery behavior, invariants, and non-goals. It must preserve real platform differences and never contain final patches, private selectors, scaffolding hints, or instructions to copy final code.

`evidence.json` may contain detailed commits, diff paths, symbols, tests, and release-note excerpts. This file is evaluator-private and is not copied into an agent workspace.
