# Evidence status: `mock_pass`

User policy (2026-12-14): migration acceptance may use **mock services**, recorded as `mock_pass`.

## Approved boundary update (2026-12-15)

The user approved **complete client migration with controlled external-service mocks**. The authoritative project scopes and work packages are in [the migration plan](full-client-migration-plan.md). This changes the external integration strategy, not the required client features or the 38 accepted task contracts. No existing status is promoted by this policy change; `agent_result` remains out of scope.

- Mock external service boundaries, not client logic, storage, cryptography, editors, media execution, permissions or lifecycle recovery. Existing real integrations can be retained.
- Use stateful services with applicable authentication, account isolation, persistence, pagination, idempotency, conflicts, tombstones and failure/retry semantics. Fixed success responses do not demonstrate complete migration.
- Android and Harmony, base and final use the same versioned contract and equivalent starting states. Never branch on platform, task identity, package identity or expected score. Genuine upstream protocol differences require explicit version contracts and source evidence.
- Audit each task's target changes and checkpoints/testcases before selecting its mock boundary. The dependency audit is planned, not already completed. Base failures must represent the intended capability gap; final must implement the change and preserve existing behavior.
- Record service revision/digest, contract version, fixture/fault configuration digests, reset procedure, client artifact hashes/configuration differences, both native reports, independent effect readback and known deviations. These are required review records; do not assume the current checker automatically enforces every new requirement.
- Host-only service tests prove the harness, not native client parity. A new mock-backed dual-platform completion claim needs both clients' native evidence; a historical `mock_pass` or a checker pass alone does not establish that claim.
- External rate limiting may be recorded as skipped when confirmed. Skips are not passes and do not excuse retry/cache defects in the client.

Completion under this policy is **complete client migration in a controlled service environment**. Count `mock_pass` and `dual_pass` separately. `fullClientParity` remains reserved for full native dual parity; mock-backed completion does not set it to true. Public-service compatibility and system delivery/media environments must retain their explicit evidence boundaries.

## Example scenario fragment

This is a minimal historical schema fragment, not a complete dual-platform evidence pack under the updated policy. Add actual Android evidence and the service/configuration provenance above before claiming both-platform completion. Do not create placeholder report files to satisfy a check.

```json
{
  "behaviorId": "readinglist.sync.add",
  "scenarioId": "readinglist.sync.add.mock-v1",
  "status": "mock_pass",
  "dualNativePass": false,
  "inventedPass": false,
  "mockService": {
    "name": "readinglists-mock",
    "kind": "http-mock",
    "endpoint": "http://127.0.0.1:18772",
    "implements": ["readinglists/v1"]
  },
  "mockReportPaths": [
    "audits/wikipedia_full_migration_20261210/readinglists-mock-v1/report.json"
  ],
  "harmonyReportPaths": [
    "audits/wikipedia_full_migration_20261210/harmony-readinglists-mock-v1/report.json"
  ],
  "notes": "Accepted under mock_pass policy; not dual_pass / not fullClientParity."
}
```

## Tiered acceptance alignment (2026-12-16)

Under the confirmed **lossless pruning + layered parity + tiered acceptance** scope in [the migration plan](full-client-migration-plan.md) and [the reviewed domain table](full-migration-scope-reviewed-20261216.csv):

- **P0 core & task-contract domains (199 domains / 340 pending behaviors)**: Strictly require native `dual_pass` or `mock_pass` (plus 38-task four-way calibration) as the release gate.
- **P1 full-parity domains (192 domains / 387 pending behaviors)**: Keep complete ArkTS product code and routing to preserve Android/Harmony codebase scale and feature parity, while accepting **build pass + unit/page smoke reachability** instead of per-behavior dual-platform device E2E runs.
- **Deferred heavyweight subsystems (22 domains / 47 pending behaviors)**: Retain entry points and lightweight/contract-required states in P0/P1; defer full native implementation to P2.
- **Lossless non-product exclusions (70 domains / 141 pending behaviors)**: Android/JVM framework glue, standalone sample/debug apps, prohibited store/telemetry/billing SDKs, and unavailable closed-source submodules (`features/enterprise`) are excluded from migration and from the release gate.
- `fullClientParity` remains strictly reserved for full native dual parity across the product; neither `mock_pass` nor P1 smoke acceptance sets it to `true`.

## Checker

`scripts/check_release_parity.py`: `VALID_ACCEPTANCE_PASS = {dual_pass, mock_pass}`.
