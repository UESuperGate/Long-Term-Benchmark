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
  async mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> { this.state = clone(input.state); this.state['sessionId'] = input.sessionId; this.persistence = clone(input.persistence); this.external = clone(input.external); this.leaf = input.leaf; this.store = await preferences.getPreferences(context, '06_donation_reminder_v3'); await this.store.clear(); await this.persist(); }
  private emit(effect: FeatureEffect): void { this.leaf?.emit(effect); }
  private async persist(): Promise<void> { await this.store?.put('snapshot', JSON.stringify(this.persistence)); await this.store?.flush(); }
  async dispatch(event: Record<string, Object>): Promise<void> { const name = String(event['name']); if (!this.available) return;

    if (name === 'loadConfiguration' || name === 'retryConfiguration') {
      this.emit({ name: 'fetchDonationConfig', attempt: name === 'retryConfiguration' ? 2 : 1, result: String(this.external['configResult'] ?? 'success') });
      if (this.external['configResult'] === 'failure') { this.state['loading'] = false; this.state['error'] = 'config_unavailable'; this.state['retryVisible'] = true; }
      else { this.state['surface'] = 'settings'; this.state['loading'] = false; this.state['error'] = ''; this.state['retryVisible'] = false; this.state['amountPresets'] = [1, 3, 5]; this.state['frequencyPresets'] = [5, 10, 20]; this.state['selectedAmount'] = 1; this.state['selectedFrequency'] = 5; this.state['minimumAmount'] = Number(this.external['minimumAmount'] ?? 1); this.state['maximumAmount'] = Number(this.external['maximumAmount'] ?? 100); }
    } else if (name === 'selectDonationPreset') { this.state['selectedAmount'] = Number(event['amount']); this.state['amountSource'] = 'preset:' + String(event['index']); this.state['amountError'] = ''; this.state['confirmEnabled'] = true; this.emit({ name: 'updateDonationAmountState', source: 'preset' });
    } else if (name === 'enterCustomAmount') { const text = String(event['text']); const amount = Number(text); const result = text.length === 0 || Number.isNaN(amount) ? 'required' : amount < Number(this.state['minimumAmount'] ?? 1) ? 'below_minimum' : amount > Number(this.state['maximumAmount'] ?? 100) ? 'above_maximum' : 'valid'; this.state['amountError'] = result === 'valid' ? '' : result; this.state['confirmEnabled'] = result === 'valid'; if (!Number.isNaN(amount)) { this.state['selectedAmount'] = amount; this.state['amountSource'] = 'custom'; } this.emit({ name: 'validateCustomAmount', result });
    } else if (name === 'selectReadFrequency') { this.state['selectedFrequency'] = Number(event['frequency']); this.state['frequencySource'] = 'preset:' + String(event['index']); this.emit({ name: 'updateReadFrequencyState', source: 'preset' });
    } else if (name === 'saveReminder') { this.persistence['userEnabled'] = true; this.persistence['donateAmount'] = Number(this.state['selectedAmount']); this.persistence['articleFrequency'] = Number(this.state['selectedFrequency']); this.persistence['setupTimestamp'] = Number(event['timestamp']); this.state['saved'] = true; this.emit({ name: 'persistDonationReminder' }); this.emit({ name: 'logReminderConfirm', defaultMilestone: false }); await this.persist();
    } else if (name === 'recordQualifiedRead') { this.emit({ name: 'countQualifiedArticleRead' }); const next = Number(this.persistence['articleVisit'] ?? 0) + 1; if (Number(event['timeSpentSec']) >= 5 && this.external['experimentEnabled'] !== false && next >= Number(this.persistence['articleFrequency'])) { this.persistence['articleVisit'] = 0; this.persistence['isReminderReady'] = true; this.persistence['timesReminderShown'] = 0; this.persistence['goalReachedCount'] = Number(this.persistence['goalReachedCount'] ?? 0) + 1; this.emit({ name: 'activateDonationReminder' }); } else this.persistence['articleVisit'] = next; await this.persist();
    } else if (name === 'consumeReminderPrompt') { const current = Number(event['currentEpochDay']); const show = this.persistence['isReminderReady'] === true && Number(this.persistence['timesReminderShown']) < 2 && current - Number(this.persistence['promptLastSeen']) > 0; if (show) { const count = Number(this.persistence['timesReminderShown']) + 1; this.persistence['timesReminderShown'] = count; this.persistence['promptLastSeen'] = current; this.persistence['isReminderReady'] = count < 2; this.state['surface'] = 'donation_reminder'; this.state['reminderVisible'] = true; this.emit({ name: 'showDonationReminder' }); await this.persist(); } }

  }
  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }
  featureAvailable(): boolean { return this.available; }
}
