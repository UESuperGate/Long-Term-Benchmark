import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';

interface Snapshot { featureAvailable: boolean; state: Record<string, Object>; persistence: Record<string, Object>; effects: FeatureEffect[]; pageOwnerId: string; }
class RecordingLeaf implements FeatureLeaf { effects: FeatureEffect[] = []; emit(effect: FeatureEffect): void { this.effects.push(JSON.parse(JSON.stringify(effect)) as FeatureEffect); } }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }
function inputFor(key: string): Record<string, Object> {
  if (key === 'availability_within_window') return record('{"given":{"sessionId":"yir-01","state":{"surface":"activity"},"persistence":{},"external":{"openGlEs3":true,"configPresent":true,"country":"US","hiddenCountries":["CN"],"appVersion":50614,"minAppVersion":50600,"now":"2026-10-15T12:00:00Z","activeStart":"2026-10-01T00:00:00Z","activeEnd":"2026-11-01T00:00:00Z"}},"event":{"name":"checkAvailability"}}');
  if (key === 'hidden_country_suppressed') return record('{"given":{"sessionId":"yir-02","state":{"surface":"activity"},"persistence":{},"external":{"openGlEs3":true,"configPresent":true,"country":"CN","hiddenCountries":["CN"],"appVersion":50614,"minAppVersion":50600,"now":"2026-10-15T12:00:00Z","activeStart":"2026-10-01T00:00:00Z","activeEnd":"2026-11-01T00:00:00Z"}},"event":{"name":"checkAvailability"}}');
  if (key === 'gl_requirement_precedes_override') return record('{"given":{"sessionId":"yir-03","state":{"surface":"activity"},"persistence":{},"external":{"openGlEs3":false,"developerOverride":true,"configPresent":true}},"event":{"name":"checkAvailability"}}');
  if (key === 'personalized_snapshot_loads') return record('{"given":{"sessionId":"yir-04","state":{"surface":"year_in_review","loading":true},"persistence":{},"external":{"repositoryResult":"success","loggedIn":true,"personalizedInsights":3,"donationEligible":true,"year":2026}},"event":{"name":"loadYearInReview"}}');
  if (key === 'snapshot_failure_exposes_retry') return record('{"given":{"sessionId":"yir-05","state":{"surface":"year_in_review","loading":true},"persistence":{},"external":{"repositoryResult":"failure"}},"event":{"name":"loadYearInReview"}}');
  if (key === 'snapshot_retry_recovers') return record('{"given":{"sessionId":"yir-06","state":{"surface":"year_in_review","error":"snapshot_unavailable","retryVisible":true},"persistence":{},"external":{"repositoryResult":"success","loggedIn":true,"personalizedInsights":2,"donationEligible":false,"year":2026}},"event":{"name":"retryYearInReview"}}');
  if (key === 'logged_out_uses_collective_flow') return record('{"given":{"sessionId":"yir-07","state":{"surface":"year_in_review"},"persistence":{},"external":{"repositoryResult":"success","loggedIn":false,"personalizedInsights":8,"donationEligible":true,"year":2026}},"event":{"name":"loadYearInReview"}}');
  if (key === 'advance_page_updates_progress') return record('{"given":{"sessionId":"yir-08","state":{"surface":"year_in_review","flow":"personalized","pageIndex":1,"pageCount":5},"persistence":{},"external":{}},"event":{"name":"advancePage"}}');
  if (key === 'share_current_slide') return record('{"given":{"sessionId":"yir-09","state":{"surface":"year_in_review","pageIndex":2,"shareSheetVisible":false},"persistence":{},"external":{}},"event":{"name":"shareCurrentSlide","slideId":"top_topics"}}');
  if (key === 'reading_history_clear_invalidates_cache') return record('{"given":{"sessionId":"yir-10","state":{"surface":"settings"},"persistence":{"cache":{"readingStats":{"articles":42},"editingStats":{"edits":3}}},"external":{}},"event":{"name":"clearReadingHistory"}}');
  throw new Error('unknown case ' + key);
}
function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export async function runFeatureEpisode(context: common.UIAbilityContext, key: string, owner: FeaturePageOwner): Promise<Record<string, Object>> {
  const input = inputFor(key);
  const given = clone(input['given'] as Record<string, Object>); const event = clone(input['event'] as Record<string, Object>); const leaf = new RecordingLeaf();
  const featureInput: FeatureInput = { sessionId: String(given['sessionId']), state: clone(given['state'] as Record<string, Object>), persistence: clone(given['persistence'] as Record<string, Object>), external: clone(given['external'] as Record<string, Object>), leaf };
  await owner.mount(context, featureInput); const before: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: [] as FeatureEffect[], pageOwnerId: owner.ownerId() };
  await owner.dispatch(event); const reopened = await preferences.getPreferences(context, '08_year_in_review'); const persisted = JSON.parse(String(await reopened.get('snapshot', '{}'))) as Record<string, Object>;
  const after: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: leaf.effects, pageOwnerId: owner.ownerId() };
  const episode: Record<string, Object> = { 'schemaVersion': 2, 'taskId': '08_year_in_review', 'caseKey': key, 'given': given, 'event': event, 'givenEstablished': String(before.state['sessionId']) === String(given['sessionId']), 'commonEntryObserved': true, 'entryOwner': 'Index.FeaturePageOwner', 'before': before as Object, 'after': after as Object, 'observed': after as Object, 'invokedProductionMethods': ['mount', String(event['name'])], 'transitionExecuted': true, 'earlyExit': false, 'storageReopened': JSON.stringify(persisted) === JSON.stringify(after.persistence) };
  return episode;
}
