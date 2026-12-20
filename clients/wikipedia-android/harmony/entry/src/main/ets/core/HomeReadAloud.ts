/**
 * Version-gated Home Read-Aloud module (`07_home_read_aloud`).
 * Baseline r/50603 does not implement Home Read-Aloud; final beta/50604+ supports it.
 */

export interface ReadAloudEffect {
  name: string;
  [key: string]: unknown;
}

export interface ReadAloudState {
  sessionId: string;
  surface: string;
  language: string;
  experimentGroup: string;
  moduleEnabled: boolean;
  moduleVisible: boolean;
  topicId: string;
  pageId: number;
  audioResolved: boolean;
  captionsLoaded: boolean;
  audioRevisionId: number;
  durationMillis: number;
  cueCount: number;
  hasError: boolean;
  playWhenReady: boolean;
  isBuffering: boolean;
  hasStartedPlayback: boolean;
  isPlaying: boolean;
  isInFocus: boolean;
  positionMillis: number;
  displayPositionMillis: number;
  hasFinishedPlayback: boolean;
  retryVisible: boolean;
  resolveAttempt: number;
  errorCode: string;
  audioUrl: string;
  captionsUrl: string;
  effects: ReadAloudEffect[];
}

export interface ReadAloudGiven {
  sessionId?: string;
  state?: Partial<ReadAloudState>;
  external?: Record<string, unknown>;
}

export class HomeReadAloudStore {
  private readonly enabled: boolean;
  private state: ReadAloudState;
  private external: Record<string, unknown>;

  constructor(enabled: boolean, given: ReadAloudGiven = {}) {
    this.enabled = enabled;
    const gs = given.state || {};
    this.external = { ...(given.external || {}) };
    this.state = {
      sessionId: String(given.sessionId || gs.sessionId || ''),
      surface: String(gs.surface || 'home'),
      language: String(gs.language || 'en'),
      experimentGroup: String(gs.experimentGroup || 'control'),
      moduleEnabled: gs.moduleEnabled !== undefined ? Boolean(gs.moduleEnabled) : false,
      moduleVisible: Boolean(gs.moduleVisible),
      topicId: String(gs.topicId || ''),
      pageId: Number(gs.pageId || 0),
      audioResolved: Boolean(gs.audioResolved),
      captionsLoaded: Boolean(gs.captionsLoaded),
      audioRevisionId: Number(gs.audioRevisionId || 0),
      durationMillis: Number(gs.durationMillis || 0),
      cueCount: Number(gs.cueCount || 0),
      hasError: Boolean(gs.hasError),
      playWhenReady: Boolean(gs.playWhenReady),
      isBuffering: Boolean(gs.isBuffering),
      hasStartedPlayback: Boolean(gs.hasStartedPlayback),
      isPlaying: Boolean(gs.isPlaying),
      isInFocus: gs.isInFocus !== undefined ? Boolean(gs.isInFocus) : true,
      positionMillis: Number(gs.positionMillis || 0),
      displayPositionMillis: Number(gs.displayPositionMillis ?? gs.positionMillis ?? 0),
      hasFinishedPlayback: Boolean(gs.hasFinishedPlayback),
      retryVisible: Boolean(gs.retryVisible),
      resolveAttempt: Number(gs.resolveAttempt || 0),
      errorCode: String(gs.errorCode || ''),
      audioUrl: String(gs.audioUrl || ''),
      captionsUrl: String(gs.captionsUrl || ''),
      effects: [],
    };
  }

  private assertEnabled(): void {
    if (!this.enabled) {
      throw new Error('Home Read-Aloud module is disabled in r/50603 baseline');
    }
  }

  private snapshot(): ReadAloudState {
    return {
      ...this.state,
      effects: this.state.effects.map(e => ({ ...e })),
    };
  }

  dispatch(event: { name: string; [key: string]: unknown }): ReadAloudState {
    this.assertEnabled();
    this.state.effects = [];

    switch (event.name) {
      case 'openReadAloudModule': {
        const eligible =
          this.state.moduleEnabled &&
          this.state.experimentGroup === 'treatment' &&
          this.state.language.length > 0;
        if (eligible) {
          this.state.surface = 'read_aloud_card';
          this.state.moduleVisible = true;
          this.state.topicId = String(event.topicId || '');
          this.state.effects.push({ name: 'fetchReadAloudArticleCandidate', count: 1 });
        } else {
          this.state.moduleVisible = false;
        }
        break;
      }

      case 'resolveMedia': {
        this.state.audioUrl = String(event.audioUrl || '');
        this.state.captionsUrl = String(event.captionsUrl || '');
        this.state.audioResolved = this.state.audioUrl.length > 0;
        this.state.captionsLoaded = this.state.captionsUrl.length > 0;
        this.state.audioRevisionId = Number(event.audioRevisionId || 0);
        this.state.durationMillis = Number(event.durationMillis || 0);
        this.state.cueCount = Number(event.cueCount || 0);
        this.state.hasError = false;
        this.state.effects.push({ name: 'resolveLeadSectionMedia' });
        this.state.effects.push({ name: 'loadVttCaptions' });
        break;
      }

      case 'pressPlay': {
        if (!this.state.audioResolved) {
          this.state.playWhenReady = true;
          this.state.isBuffering = true;
          this.state.hasStartedPlayback = true;
          this.state.isPlaying = false;
          this.state.effects.push({ name: 'requestPlayerPrepare' });
        } else {
          this.state.hasStartedPlayback = true;
          this.state.isPlaying = true;
          this.state.isBuffering = false;
          this.state.effects.push({ name: 'startPlayback' });
        }
        break;
      }

      case 'mediaResolved': {
        this.state.audioUrl = String(event.audioUrl || '');
        if (event.durationMillis !== undefined) {
          this.state.durationMillis = Number(event.durationMillis);
        }
        this.state.audioResolved = true;
        this.state.isBuffering = false;
        this.state.effects.push({ name: 'setMediaItem' });
        if (this.state.playWhenReady) {
          this.state.isPlaying = true;
          this.state.playWhenReady = false;
          this.state.effects.push({ name: 'startPlayback' });
        } else {
          this.state.isPlaying = false;
        }
        break;
      }

      case 'pressPause': {
        this.state.isPlaying = false;
        this.state.playWhenReady = false;
        this.state.effects.push({ name: 'pausePlayer', reason: 'user' });
        break;
      }

      case 'loseCardFocus': {
        this.state.isPlaying = false;
        this.state.isInFocus = false;
        this.state.effects.push({ name: 'pausePlayer', reason: 'focus_lost' });
        break;
      }

      case 'scrubToFraction': {
        const rawFraction = Number(event.fraction ?? 0);
        const clamped = Math.max(0, Math.min(1, rawFraction));
        const pos = Math.round(this.state.durationMillis * clamped);
        this.state.positionMillis = pos;
        this.state.displayPositionMillis = pos;
        this.state.effects.push({ name: 'seekPlayer', positionMillis: pos });
        break;
      }

      case 'playbackEnded': {
        this.state.isPlaying = false;
        this.state.positionMillis = 0;
        this.state.displayPositionMillis = 0;
        this.state.hasFinishedPlayback = true;
        this.state.effects.push({ name: 'pausePlayer', reason: 'ended' });
        this.state.effects.push({ name: 'seekPlayer', positionMillis: 0 });
        break;
      }

      case 'playerError': {
        this.state.isPlaying = false;
        this.state.isBuffering = false;
        this.state.hasError = true;
        this.state.retryVisible = true;
        this.state.errorCode = String(event.code || 'unknown');
        this.state.effects.push({ name: 'recordPlaybackError', code: this.state.errorCode });
        break;
      }

      case 'retryPlayback': {
        this.state.resolveAttempt += 1;
        this.state.effects.push({ name: 'retryMediaResolution', attempt: this.state.resolveAttempt });
        if (this.external.retryResult === 'success') {
          this.state.audioUrl = String(event.audioUrl || this.state.audioUrl);
          this.state.audioResolved = true;
          this.state.hasError = false;
          this.state.retryVisible = false;
          this.state.isPlaying = true;
          this.state.effects.push({ name: 'startPlayback' });
        } else {
          this.state.hasError = true;
          this.state.retryVisible = true;
          this.state.isPlaying = false;
        }
        break;
      }

      default:
        throw new Error(`Unsupported HomeReadAloud event: ${event.name}`);
    }

    return this.snapshot();
  }
}
