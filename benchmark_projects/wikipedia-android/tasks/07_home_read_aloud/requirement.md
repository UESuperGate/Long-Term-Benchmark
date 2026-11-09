# Home feed lead-section read aloud

Implement the Home feed read-aloud module: gate eligible cards, resolve audio and VTT captions, honor play intent while media is loading, support pause/focus/lifecycle and scrubbing, expose playback completion and errors, and retry a failed media resolution without losing card identity.

## Acceptance boundary

The implementation must satisfy the ten canonical runtime transitions in `transitions.json` through the real rendered page owner and platform persistence.
