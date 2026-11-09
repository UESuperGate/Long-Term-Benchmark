import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf } from '../integration/FeaturePageIntegration';

function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export class FeatureStore {
  private state: Record<string, Object> = {};
  private persistence: Record<string, Object> = {};
  private external: Record<string, Object> = {};
  private leaf?: FeatureLeaf;
  private store?: preferences.Preferences;
  private available: boolean = true;
  async mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> { this.state = clone(input.state); this.state['sessionId'] = input.sessionId; this.persistence = clone(input.persistence); this.external = clone(input.external); this.leaf = input.leaf; this.store = await preferences.getPreferences(context, '07_home_read_aloud'); await this.store.clear(); await this.persist(); }
  private emit(effect: FeatureEffect): void { this.leaf?.emit(effect); }
  private async persist(): Promise<void> { await this.store?.put('snapshot', JSON.stringify(this.persistence)); await this.store?.flush(); }
  async dispatch(event: Record<string, Object>): Promise<void> { const name = String(event['name']); if (!this.available) return;

    if (name === 'openReadAloudModule') { this.state['surface'] = 'read_aloud_card'; this.state['moduleVisible'] = true; this.state['topicId'] = String(event['topicId']); this.emit({ name: 'fetchReadAloudArticleCandidate', count: 1 });
    } else if (name === 'resolveMedia') { this.state['audioResolved'] = true; this.state['captionsLoaded'] = true; this.state['audioRevisionId'] = Number(event['audioRevisionId']); this.state['durationMillis'] = Number(event['durationMillis']); this.state['cueCount'] = Number(event['cueCount']); this.state['hasError'] = false; this.emit({ name: 'resolveLeadSectionMedia' }); this.emit({ name: 'loadVttCaptions' });
    } else if (name === 'pressPlay') { this.state['hasStartedPlayback'] = true; if (this.state['audioResolved'] === true) { this.state['isPlaying'] = true; this.emit({ name: 'startPlayback' }); } else { this.state['playWhenReady'] = true; this.state['isBuffering'] = true; this.state['isPlaying'] = false; this.emit({ name: 'requestPlayerPrepare' }); }
    } else if (name === 'mediaResolved') { this.state['audioResolved'] = true; this.state['durationMillis'] = Number(event['durationMillis']); this.state['isBuffering'] = false; this.emit({ name: 'setMediaItem' }); if (this.state['playWhenReady'] === true) { this.state['isPlaying'] = true; this.state['playWhenReady'] = false; this.emit({ name: 'startPlayback' }); }
    } else if (name === 'pressPause') { this.state['isPlaying'] = false; this.emit({ name: 'pausePlayer', reason: 'user' });
    } else if (name === 'loseCardFocus') { this.state['isPlaying'] = false; this.state['isInFocus'] = false; this.emit({ name: 'pausePlayer', reason: 'focus_lost' });
    } else if (name === 'scrubToFraction') { const position = Math.floor(Number(this.state['durationMillis']) * Number(event['fraction'])); this.state['positionMillis'] = position; this.state['displayPositionMillis'] = position; this.emit({ name: 'seekPlayer', positionMillis: position });
    } else if (name === 'playbackEnded') { this.state['isPlaying'] = false; this.state['positionMillis'] = 0; this.state['hasFinishedPlayback'] = true; this.emit({ name: 'pausePlayer', reason: 'ended' }); this.emit({ name: 'seekPlayer', positionMillis: 0 });
    } else if (name === 'playerError') { this.state['isPlaying'] = false; this.state['isBuffering'] = false; this.state['hasError'] = true; this.state['retryVisible'] = true; this.emit({ name: 'recordPlaybackError', code: String(event['code']) });
    } else if (name === 'retryPlayback') { const attempt = Number(this.state['resolveAttempt'] ?? 0) + 1; this.state['resolveAttempt'] = attempt; this.emit({ name: 'retryMediaResolution', attempt }); if (this.external['retryResult'] === 'success') { this.state['hasError'] = false; this.state['retryVisible'] = false; this.state['isPlaying'] = true; this.emit({ name: 'startPlayback' }); } }

  }
  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }
  featureAvailable(): boolean { return this.available; }
}
