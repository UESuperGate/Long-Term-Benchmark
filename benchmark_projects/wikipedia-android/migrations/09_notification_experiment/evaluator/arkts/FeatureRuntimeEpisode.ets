import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';

interface Snapshot { featureAvailable: boolean; state: Record<string, Object>; persistence: Record<string, Object>; effects: FeatureEffect[]; pageOwnerId: string; }
class RecordingLeaf implements FeatureLeaf { effects: FeatureEffect[] = []; emit(effect: FeatureEffect): void { this.effects.push(JSON.parse(JSON.stringify(effect)) as FeatureEffect); } }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }
function inputFor(key: string): Record<string, Object> {
  if (key === 'supported_language_eligible') return record('{"given":{"sessionId":"ne-01","state":{"surface":"settings"},"persistence":{"testActive":true,"rescheduled":false,"notificationEnabled":true},"external":{"language":"en","supportedLanguages":["en","fr"]}},"event":{"name":"evaluateEligibility"}}');
  if (key === 'unsupported_language_ineligible') return record('{"given":{"sessionId":"ne-02","state":{"surface":"settings"},"persistence":{"testActive":true,"rescheduled":false,"notificationEnabled":true},"external":{"language":"de","supportedLanguages":["en","fr"]}},"event":{"name":"evaluateEligibility"}}');
  if (key === 'enrolled_user_survives_language_change') return record('{"given":{"sessionId":"ne-03","state":{"surface":"settings"},"persistence":{"testActive":true,"rescheduled":true,"notificationEnabled":true},"external":{"language":"de","supportedLanguages":["en","fr"]}},"event":{"name":"evaluateEligibility"}}');
  if (key === 'control_group_not_enabled') return record('{"given":{"sessionId":"ne-04","state":{"surface":"settings"},"persistence":{"testActive":true,"notificationEnabled":true},"external":{"language":"en","supportedLanguages":["en"],"group":"control"}},"event":{"name":"evaluateExperimentEnabled"}}');
  if (key === 'treatment_group_enabled') return record('{"given":{"sessionId":"ne-05","state":{"surface":"settings"},"persistence":{"testActive":true,"notificationEnabled":true},"external":{"language":"en","supportedLanguages":["en"],"group":"treatment"}},"event":{"name":"evaluateExperimentEnabled"}}');
  if (key === 'schedule_before_monday_send') return record('{"given":{"sessionId":"ne-06","state":{"surface":"main"},"persistence":{},"external":{}},"event":{"name":"scheduleExperimentNotification","now":"2026-10-26T09:00:00-04:00[America/New_York]","fromFiredAlarm":false}}');
  if (key === 'schedule_after_monday_send') return record('{"given":{"sessionId":"ne-07","state":{"surface":"main"},"persistence":{},"external":{}},"event":{"name":"scheduleExperimentNotification","now":"2026-10-26T18:00:00-04:00[America/New_York]","fromFiredAlarm":false}}');
  if (key === 'fired_alarm_skips_same_day') return record('{"given":{"sessionId":"ne-08","state":{"surface":"main"},"persistence":{},"external":{}},"event":{"name":"scheduleExperimentNotification","now":"2026-10-26T15:00:00-04:00[America/New_York]","fromFiredAlarm":true}}');
  if (key === 'post_failure_withholds_exposure') return record('{"given":{"sessionId":"ne-09","state":{"surface":"main"},"persistence":{"resetRecommendedReadingList":false},"external":{"notificationPostResult":"failure","group":"treatment","discoverSource":"interests","articleTitle":"Mars"}},"event":{"name":"showExperimentNotification"}}');
  if (key === 'retry_post_sends_exposure') return record('{"given":{"sessionId":"ne-10","state":{"surface":"main","postError":"notification_service_rejected","retryVisible":true},"persistence":{"resetRecommendedReadingList":true},"external":{"notificationPostResult":"success","group":"treatment","discoverSource":"interests","articleTitle":"Mars"}},"event":{"name":"retryExperimentNotification"}}');
  if (key === 'notifications_disabled_ineligible') return record('{"given":{"sessionId":"ne-11","state":{"surface":"settings"},"persistence":{"testActive":true,"rescheduled":false,"notificationEnabled":false},"external":{"language":"en","supportedLanguages":["en","fr"]}},"event":{"name":"evaluateEligibility"}}');
  if (key === 'ineligible_treatment_not_enabled') return record('{"given":{"sessionId":"ne-12","state":{"surface":"settings"},"persistence":{"testActive":true,"notificationEnabled":false},"external":{"language":"en","supportedLanguages":["en","fr"],"group":"treatment"}},"event":{"name":"evaluateExperimentEnabled"}}');
  if (key === 'default_group_falls_back_to_control') return record('{"given":{"sessionId":"ne-13","state":{"surface":"settings"},"persistence":{"testActive":true,"notificationEnabled":true},"external":{"language":"en","supportedLanguages":["en","fr"]}},"event":{"name":"evaluateExperimentEnabled"}}');
  if (key === 'non_monday_schedules_next_monday') return record('{"given":{"sessionId":"ne-14","state":{"surface":"main"},"persistence":{},"external":{}},"event":{"name":"scheduleExperimentNotification","now":"2026-10-21T10:00:00-04:00[America/New_York]","fromFiredAlarm":false}}');
  throw new Error('unknown case ' + key);
}
function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export async function runFeatureEpisode(context: common.UIAbilityContext, key: string, owner: FeaturePageOwner): Promise<Record<string, Object>> {
  const input = inputFor(key);
  const given = clone(input['given'] as Record<string, Object>); const event = clone(input['event'] as Record<string, Object>); const leaf = new RecordingLeaf();
  const featureInput: FeatureInput = { sessionId: String(given['sessionId']), state: clone(given['state'] as Record<string, Object>), persistence: clone(given['persistence'] as Record<string, Object>), external: clone(given['external'] as Record<string, Object>), leaf };
  await owner.mount(context, featureInput); const before: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: [] as FeatureEffect[], pageOwnerId: owner.ownerId() };
  await owner.dispatch(event); const reopened = await preferences.getPreferences(context, '09_notification_experiment'); const persisted = JSON.parse(String(await reopened.get('snapshot', '{}'))) as Record<string, Object>;
  const after: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: leaf.effects, pageOwnerId: owner.ownerId() };
  const episode: Record<string, Object> = { 'schemaVersion': 2, 'taskId': '09_notification_experiment', 'caseKey': key, 'given': given, 'event': event, 'givenEstablished': String(before.state['sessionId']) === String(given['sessionId']), 'commonEntryObserved': true, 'entryOwner': 'Index.FeaturePageOwner', 'before': before as Object, 'after': after as Object, 'observed': after as Object, 'invokedProductionMethods': ['mount', String(event['name'])], 'transitionExecuted': true, 'earlyExit': false, 'storageReopened': JSON.stringify(persisted) === JSON.stringify(after.persistence) };
  return episode;
}
