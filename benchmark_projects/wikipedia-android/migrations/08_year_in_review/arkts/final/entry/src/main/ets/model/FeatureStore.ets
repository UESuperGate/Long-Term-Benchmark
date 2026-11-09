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
  async mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> { this.state = clone(input.state); this.state['sessionId'] = input.sessionId; this.persistence = clone(input.persistence); this.external = clone(input.external); this.leaf = input.leaf; this.store = await preferences.getPreferences(context, '08_year_in_review'); await this.store.clear(); await this.persist(); }
  private emit(effect: FeatureEffect): void { this.leaf?.emit(effect); }
  private async persist(): Promise<void> { await this.store?.put('snapshot', JSON.stringify(this.persistence)); await this.store?.flush(); }
  async dispatch(event: Record<string, Object>): Promise<void> { const name = String(event['name']); if (!this.available) return;

    if (name === 'checkAvailability') { this.emit({ name: 'evaluateYearInReviewAvailability' }); let available = true; let reason = ''; if (this.external['openGlEs3'] === false) { available = false; reason = 'opengl'; } else if (this.external['developerOverride'] === true) available = true; else if (this.external['configPresent'] !== true) { available = false; reason = 'config'; } else if ((this.external['hiddenCountries'] as string[]).includes(String(this.external['country']))) { available = false; reason = 'country'; } else if (Number(this.external['appVersion']) < Number(this.external['minAppVersion'])) { available = false; reason = 'version'; } else { const now = Date.parse(String(this.external['now'])); available = now >= Date.parse(String(this.external['activeStart'])) && now < Date.parse(String(this.external['activeEnd'])); if (!available) reason = 'date'; } this.state['available'] = available; this.state['entryVisible'] = available; if (!available) this.state['suppressionReason'] = reason;
    } else if (name === 'loadYearInReview' || name === 'retryYearInReview') { const attempt = name === 'retryYearInReview' ? 2 : 1; this.emit({ name: 'loadYearInReviewSnapshot', attempt, result: String(this.external['repositoryResult']) }); if (this.external['repositoryResult'] === 'failure') { this.state['loading'] = false; this.state['error'] = 'snapshot_unavailable'; this.state['retryVisible'] = true; } else { const personalized = this.external['loggedIn'] === true && Number(this.external['personalizedInsights']) >= 2; const flow = personalized ? 'personalized' : 'collective'; const count = personalized ? Number(this.external['personalizedInsights']) + 2 : 7 + (this.external['donationEligible'] === true ? 1 : 0) + 1; this.state['loading'] = false; this.state['error'] = ''; this.state['retryVisible'] = false; this.state['year'] = Number(this.external['year'] ?? 2026); this.state['flow'] = flow; this.state['pageCount'] = count; this.state['pageIndex'] = 0; this.state['includesYouMatter'] = !personalized && this.external['donationEligible'] === true; this.state['includesEnd'] = true; if (!personalized) this.state['collectiveInsightCount'] = 7; this.emit({ name: 'decideYearInReviewFlow', flow }); }
    } else if (name === 'advancePage') { const next = Math.min(Number(this.state['pageIndex']) + 1, Number(this.state['pageCount']) - 1); this.state['pageIndex'] = next; this.state['progress'] = (next + 1) / Number(this.state['pageCount']); this.emit({ name: 'renderYearInReviewPage', index: next });
    } else if (name === 'shareCurrentSlide') { this.state['shareSheetVisible'] = true; this.state['sharedSlideId'] = String(event['slideId']); this.emit({ name: 'captureYearInReviewSlide', slideId: String(event['slideId']) }); this.emit({ name: 'openPlatformShareSheet' });
    } else if (name === 'clearReadingHistory') { const cache = this.persistence['cache'] as Record<string, Object>; cache['readingStats'] = JSON.parse('null') as Object; this.persistence['cache'] = cache; this.state['cacheInvalidated'] = true; this.emit({ name: 'invalidateYearInReviewReadingStats' }); await this.persist(); }

  }
  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }
  featureAvailable(): boolean { return this.available; }
}
