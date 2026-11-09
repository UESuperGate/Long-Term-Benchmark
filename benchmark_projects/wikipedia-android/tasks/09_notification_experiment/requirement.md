# Recommended-reading notification experiment V1

Implement Notifications Experiment V1: preserve eligibility across language changes after enrollment, distinguish control and treatment, schedule one-shot Monday 18:00 local alarms across normal and fired-alarm paths, render source-specific notification content, and emit exposure only after a successful post with retry recovery.

## Acceptance boundary

The implementation must satisfy the ten canonical runtime transitions in `transitions.json` through the real rendered page owner and platform persistence.
