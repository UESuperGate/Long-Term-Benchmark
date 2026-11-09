# Donation Reminder V3 lifecycle

Implement Donation Reminder V3 end to end: load experiment-adjusted amount and reading-frequency options, validate custom values, persist configuration, advance qualified-read counters, expose a reminder at the configured milestone, cap repeat prompts, and recover from configuration loading failures.

## Acceptance boundary

The implementation must satisfy the ten canonical runtime transitions in `transitions.json` through the real rendered page owner and platform persistence.
