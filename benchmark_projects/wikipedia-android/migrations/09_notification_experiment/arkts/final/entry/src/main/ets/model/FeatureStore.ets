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
  async mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> { this.state = clone(input.state); this.state['sessionId'] = input.sessionId; this.persistence = clone(input.persistence); this.external = clone(input.external); this.leaf = input.leaf; this.store = await preferences.getPreferences(context, '09_notification_experiment'); await this.store.clear(); await this.persist(); }
  private emit(effect: FeatureEffect): void { this.leaf?.emit(effect); }
  private async persist(): Promise<void> { await this.store?.put('snapshot', JSON.stringify(this.persistence)); await this.store?.flush(); }
  async dispatch(event: Record<string, Object>): Promise<void> { const name = String(event['name']); if (!this.available) return;

    if (name === 'evaluateEligibility' || name === 'evaluateExperimentEnabled') { this.emit({ name: name === 'evaluateEligibility' ? 'evaluateNotificationExperimentEligibility' : 'resolveNotificationExperimentGroup' }); const supported = this.persistence['rescheduled'] === true || (this.external['supportedLanguages'] as string[]).some((item: string) => item.toLowerCase() === String(this.external['language']).toLowerCase()); const eligible = this.persistence['testActive'] === true && supported && this.persistence['notificationEnabled'] === true; this.state['eligible'] = eligible; if (!eligible && !supported) this.state['ineligibleReason'] = 'language'; if (this.persistence['rescheduled'] === true && supported) this.state['retainedEnrollment'] = true; if (name === 'evaluateExperimentEnabled') { const group = String(this.external['group'] ?? 'control'); this.state['groupName'] = group; this.state['experimentEnabled'] = eligible && group === 'treatment'; }
    } else if (name === 'scheduleExperimentNotification') { this.emit({ name: 'cancelExistingRecommendedAlarm' }); const value = String(event['now']); const date = new Date(value.substring(0, 19)); const day = date.getDay(); let days = (1 - day + 7) % 7; let send = new Date(date.getTime()); send.setDate(send.getDate() + days); send.setHours(18, 0, 0, 0); const handled = event['fromFiredAlarm'] === true && days === 0; if (send.getTime() <= date.getTime() || handled) send.setDate(send.getDate() + 7); const local = send.getFullYear() + '-' + String(send.getMonth() + 1).padStart(2, '0') + '-' + String(send.getDate()).padStart(2, '0') + 'T18:00'; this.state['scheduledLocal'] = local; this.emit({ name: 'setAndAllowWhileIdle', localTime: local });
    } else if (name === 'showExperimentNotification' || name === 'retryExperimentNotification') { this.persistence['resetRecommendedReadingList'] = true; const success = this.external['notificationPostResult'] === 'success'; this.state['notificationPosted'] = success; this.state['retryVisible'] = !success; this.state['postError'] = success ? '' : 'notification_service_rejected'; if (this.external['discoverSource'] === 'interests') { this.state['title'] = 'Explore ' + String(this.external['articleTitle']); this.state['longText'] = 'Discover more from your interests'; } this.emit({ name: 'postRecommendedReadingNotification', result: success ? 'success' : 'failure' }); if (success && this.external['group'] === 'treatment') this.emit({ name: 'sendExperimentExposure' }); await this.persist(); }

  }
  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }
  featureAvailable(): boolean { return this.available; }
}
