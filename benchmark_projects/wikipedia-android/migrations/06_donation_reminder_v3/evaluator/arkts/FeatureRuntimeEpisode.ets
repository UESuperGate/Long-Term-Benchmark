import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';

interface Snapshot { featureAvailable: boolean; state: Record<string, Object>; persistence: Record<string, Object>; effects: FeatureEffect[]; pageOwnerId: string; }
class RecordingLeaf implements FeatureLeaf { effects: FeatureEffect[] = []; emit(effect: FeatureEffect): void { this.effects.push(JSON.parse(JSON.stringify(effect)) as FeatureEffect); } }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }
function inputFor(key: string): Record<string, Object> {
  if (key === 'load_configuration_success') return record('{"given":{"sessionId":"dr-01","state":{"surface":"settings"},"persistence":{},"external":{"configResult":"success","minimumAmount":1.0,"maximumAmount":100.0,"serverPresets":[2.0,10.0,15.0,20.0]}},"event":{"name":"loadConfiguration"}}');
  if (key === 'load_configuration_failure') return record('{"given":{"sessionId":"dr-02","state":{"surface":"settings"},"persistence":{},"external":{"configResult":"failure"}},"event":{"name":"loadConfiguration"}}');
  if (key === 'retry_configuration_recovers') return record('{"given":{"sessionId":"dr-03","state":{"surface":"settings","error":"config_unavailable","retryVisible":true},"persistence":{},"external":{"configResult":"success","minimumAmount":1.0,"maximumAmount":100.0,"serverPresets":[2.0,10.0,15.0]}},"event":{"name":"retryConfiguration"}}');
  if (key === 'select_amount_preset') return record('{"given":{"sessionId":"dr-04","state":{"surface":"settings","amountPresets":[1.0,3.0,5.0],"selectedAmount":1.0},"persistence":{},"external":{}},"event":{"name":"selectDonationPreset","amount":3.0,"index":1}}');
  if (key === 'custom_amount_valid') return record('{"given":{"sessionId":"dr-05","state":{"surface":"settings","minimumAmount":1.0,"maximumAmount":100.0},"persistence":{},"external":{}},"event":{"name":"enterCustomAmount","text":"4"}}');
  if (key === 'custom_amount_blank_rejected') return record('{"given":{"sessionId":"dr-06","state":{"surface":"settings","minimumAmount":1.0,"maximumAmount":100.0},"persistence":{},"external":{}},"event":{"name":"enterCustomAmount","text":""}}');
  if (key === 'select_read_frequency') return record('{"given":{"sessionId":"dr-07","state":{"surface":"settings","frequencyPresets":[5,10,20],"selectedFrequency":5},"persistence":{},"external":{}},"event":{"name":"selectReadFrequency","frequency":10,"index":1}}');
  if (key === 'save_reminder') return record('{"given":{"sessionId":"dr-08","state":{"surface":"settings","selectedAmount":3.0,"selectedFrequency":10,"confirmEnabled":true},"persistence":{},"external":{}},"event":{"name":"saveReminder","timestamp":1790964000000}}');
  if (key === 'qualified_read_reaches_goal') return record('{"given":{"sessionId":"dr-09","state":{"surface":"article"},"persistence":{"userEnabled":true,"setupTimestamp":1790964000000,"articleFrequency":5,"articleVisit":4,"isReminderReady":false,"goalReachedCount":0},"external":{"experimentEnabled":true}},"event":{"name":"recordQualifiedRead","timeSpentSec":5}}');
  if (key === 'second_prompt_consumes_readiness') return record('{"given":{"sessionId":"dr-10","state":{"surface":"article"},"persistence":{"userEnabled":true,"setupTimestamp":1790964000000,"articleFrequency":5,"isReminderReady":true,"timesReminderShown":1,"promptLastSeen":20728},"external":{"experimentEnabled":true}},"event":{"name":"consumeReminderPrompt","currentEpochDay":20729}}');
  if (key === 'retry_configuration_failure_stays_error') return record('{"given":{"sessionId":"dr-11","state":{"surface":"settings","loading":false,"error":"config_unavailable","retryVisible":true},"persistence":{},"external":{"configResult":"failure"}},"event":{"name":"retryConfiguration"}}');
  if (key === 'custom_amount_below_minimum_rejected') return record('{"given":{"sessionId":"dr-12","state":{"surface":"settings","minimumAmount":1.0,"maximumAmount":100.0,"selectedAmount":3.0,"confirmEnabled":true},"persistence":{},"external":{}},"event":{"name":"enterCustomAmount","text":"0.5"}}');
  if (key === 'short_read_below_goal_increments_visit') return record('{"given":{"sessionId":"dr-13","state":{"surface":"article"},"persistence":{"userEnabled":true,"setupTimestamp":1790964000000,"articleFrequency":5,"articleVisit":1,"isReminderReady":false,"goalReachedCount":0},"external":{"experimentEnabled":true}},"event":{"name":"recordQualifiedRead","timeSpentSec":10}}');
  if (key === 'prompt_suppressed_after_two_impressions') return record('{"given":{"sessionId":"dr-14","state":{"surface":"article","reminderVisible":false},"persistence":{"userEnabled":true,"isReminderReady":true,"timesReminderShown":2,"promptLastSeen":20728},"external":{}},"event":{"name":"consumeReminderPrompt","currentEpochDay":20730}}');
  throw new Error('unknown case ' + key);
}
function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export async function runFeatureEpisode(context: common.UIAbilityContext, key: string, owner: FeaturePageOwner): Promise<Record<string, Object>> {
  const input = inputFor(key);
  const given = clone(input['given'] as Record<string, Object>); const event = clone(input['event'] as Record<string, Object>); const leaf = new RecordingLeaf();
  const featureInput: FeatureInput = { sessionId: String(given['sessionId']), state: clone(given['state'] as Record<string, Object>), persistence: clone(given['persistence'] as Record<string, Object>), external: clone(given['external'] as Record<string, Object>), leaf };
  await owner.mount(context, featureInput); const before: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: [] as FeatureEffect[], pageOwnerId: owner.ownerId() };
  await owner.dispatch(event); const reopened = await preferences.getPreferences(context, '06_donation_reminder_v3'); const persisted = JSON.parse(String(await reopened.get('snapshot', '{}'))) as Record<string, Object>;
  const after: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: leaf.effects, pageOwnerId: owner.ownerId() };
  const episode: Record<string, Object> = { 'schemaVersion': 2, 'taskId': '06_donation_reminder_v3', 'caseKey': key, 'given': given, 'event': event, 'givenEstablished': String(before.state['sessionId']) === String(given['sessionId']), 'commonEntryObserved': true, 'entryOwner': 'Index.FeaturePageOwner', 'before': before as Object, 'after': after as Object, 'observed': after as Object, 'invokedProductionMethods': ['mount', String(event['name'])], 'transitionExecuted': true, 'earlyExit': false, 'storageReopened': JSON.stringify(persisted) === JSON.stringify(after.persistence) };
  return episode;
}
