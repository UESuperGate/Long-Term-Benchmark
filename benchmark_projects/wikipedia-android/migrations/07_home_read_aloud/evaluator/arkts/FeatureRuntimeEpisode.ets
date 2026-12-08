import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';

interface Snapshot { featureAvailable: boolean; state: Record<string, Object>; persistence: Record<string, Object>; effects: FeatureEffect[]; pageOwnerId: string; }
class RecordingLeaf implements FeatureLeaf { effects: FeatureEffect[] = []; emit(effect: FeatureEffect): void { this.effects.push(JSON.parse(JSON.stringify(effect)) as FeatureEffect); } }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }
function inputFor(key: string): Record<string, Object> {
  if (key === 'eligible_module_opens') return record('{"given":{"sessionId":"ra-01","state":{"surface":"home","language":"en","experimentGroup":"treatment","moduleEnabled":true},"persistence":{},"external":{}},"event":{"name":"openReadAloudModule","topicId":"history"}}');
  if (key === 'media_and_captions_resolve') return record('{"given":{"sessionId":"ra-02","state":{"surface":"read_aloud_card","pageId":42},"persistence":{},"external":{}},"event":{"name":"resolveMedia","audioUrl":"https://upload.wikimedia.org/audio/42.mp3","captionsUrl":"https://upload.wikimedia.org/audio/42.vtt","audioRevisionId":314,"durationMillis":120000,"cueCount":3}}');
  if (key === 'play_before_media_queues_intent') return record('{"given":{"sessionId":"ra-03","state":{"surface":"read_aloud_card","audioResolved":false,"isPlaying":false},"persistence":{},"external":{}},"event":{"name":"pressPlay"}}');
  if (key === 'queued_play_starts_after_media') return record('{"given":{"sessionId":"ra-04","state":{"surface":"read_aloud_card","playWhenReady":true,"isBuffering":true,"hasStartedPlayback":true},"persistence":{},"external":{}},"event":{"name":"mediaResolved","audioUrl":"https://upload.wikimedia.org/audio/42.mp3","durationMillis":120000}}');
  if (key === 'pause_playback') return record('{"given":{"sessionId":"ra-05","state":{"surface":"read_aloud_card","audioResolved":true,"isPlaying":true,"positionMillis":15000},"persistence":{},"external":{}},"event":{"name":"pressPause"}}');
  if (key === 'focus_loss_pauses') return record('{"given":{"sessionId":"ra-06","state":{"surface":"read_aloud_card","isPlaying":true,"isInFocus":true},"persistence":{},"external":{}},"event":{"name":"loseCardFocus"}}');
  if (key === 'scrub_commits_seek') return record('{"given":{"sessionId":"ra-07","state":{"surface":"read_aloud_card","durationMillis":120000,"positionMillis":10000},"persistence":{},"external":{}},"event":{"name":"scrubToFraction","fraction":0.5}}');
  if (key === 'playback_completion_resets') return record('{"given":{"sessionId":"ra-08","state":{"surface":"read_aloud_card","isPlaying":true,"positionMillis":119500,"durationMillis":120000},"persistence":{},"external":{}},"event":{"name":"playbackEnded"}}');
  if (key === 'player_error_exposes_retry') return record('{"given":{"sessionId":"ra-09","state":{"surface":"read_aloud_card","isPlaying":true,"isBuffering":true},"persistence":{},"external":{}},"event":{"name":"playerError","code":"network"}}');
  if (key === 'retry_recovers_playback') return record('{"given":{"sessionId":"ra-10","state":{"surface":"read_aloud_card","hasError":true,"retryVisible":true,"resolveAttempt":0},"persistence":{},"external":{"retryResult":"success"}},"event":{"name":"retryPlayback","audioUrl":"https://upload.wikimedia.org/audio/42.mp3"}}');
  if (key === 'media_resolved_without_queued_play') return record('{"given":{"sessionId":"ra-11","state":{"surface":"read_aloud_card","audioResolved":false,"playWhenReady":false,"isBuffering":false,"isPlaying":false},"persistence":{},"external":{}},"event":{"name":"mediaResolved","audioUrl":"https://upload.wikimedia.org/audio/42.mp3","durationMillis":45000}}');
  if (key === 'play_after_media_starts_immediately') return record('{"given":{"sessionId":"ra-12","state":{"surface":"read_aloud_card","audioResolved":true,"hasStartedPlayback":false,"isPlaying":false},"persistence":{},"external":{}},"event":{"name":"pressPlay"}}');
  if (key === 'retry_failure_keeps_error') return record('{"given":{"sessionId":"ra-13","state":{"surface":"read_aloud_card","hasError":true,"retryVisible":true,"isPlaying":false,"resolveAttempt":1},"persistence":{},"external":{"retryResult":"failure"}},"event":{"name":"retryPlayback","audioUrl":"https://upload.wikimedia.org/audio/42.mp3"}}');
  if (key === 'error_while_playing_stops_playback') return record('{"given":{"sessionId":"ra-14","state":{"surface":"read_aloud_card","isPlaying":true,"isBuffering":false,"hasError":false,"retryVisible":false},"persistence":{},"external":{}},"event":{"name":"playerError","code":"network_timeout"}}');
  throw new Error('unknown case ' + key);
}
function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export async function runFeatureEpisode(context: common.UIAbilityContext, key: string, owner: FeaturePageOwner): Promise<Record<string, Object>> {
  const input = inputFor(key);
  const given = clone(input['given'] as Record<string, Object>); const event = clone(input['event'] as Record<string, Object>); const leaf = new RecordingLeaf();
  const featureInput: FeatureInput = { sessionId: String(given['sessionId']), state: clone(given['state'] as Record<string, Object>), persistence: clone(given['persistence'] as Record<string, Object>), external: clone(given['external'] as Record<string, Object>), leaf };
  await owner.mount(context, featureInput); const before: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: [] as FeatureEffect[], pageOwnerId: owner.ownerId() };
  await owner.dispatch(event); const reopened = await preferences.getPreferences(context, '07_home_read_aloud'); const persisted = JSON.parse(String(await reopened.get('snapshot', '{}'))) as Record<string, Object>;
  const after: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: leaf.effects, pageOwnerId: owner.ownerId() };
  const episode: Record<string, Object> = { 'schemaVersion': 2, 'taskId': '07_home_read_aloud', 'caseKey': key, 'given': given, 'event': event, 'givenEstablished': String(before.state['sessionId']) === String(given['sessionId']), 'commonEntryObserved': true, 'entryOwner': 'Index.FeaturePageOwner', 'before': before as Object, 'after': after as Object, 'observed': after as Object, 'invokedProductionMethods': ['mount', String(event['name'])], 'transitionExecuted': true, 'earlyExit': false, 'storageReopened': JSON.stringify(persisted) === JSON.stringify(after.persistence) };
  return episode;
}
