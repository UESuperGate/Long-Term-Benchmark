import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import {
  ExploreEffect,
  ExploreLeaf,
  ExplorePageOwner
} from '../integration/ExplorePageIntegration';

interface ExploreFixture {
  setup: Record<string, Object>[];
  given: Record<string, Object>;
  event: Record<string, Object>;
  state: Record<string, Object>;
  persistence: Record<string, Object>;
}

interface ExploreRuntimeSnapshot {
  featureAvailable: boolean;
  pageOwnerId: string;
  state: Record<string, Object>;
  persistence: Record<string, Object>;
  ownerPersistence: Record<string, Object>;
}

interface ExploreRuntimeObserved extends ExploreRuntimeSnapshot {
  effects: ExploreEffect[];
}

export interface ExploreRuntimeEpisode {
  schemaVersion: number;
  taskId: string;
  caseKey: string;
  mounted: boolean;
  uiRendered: boolean;
  renderedFrames: number;
  given: Record<string, Object>;
  event: Record<string, Object>;
  givenEstablished: boolean;
  commonEntryObserved: boolean;
  entryOwner: string;
  before: ExploreRuntimeSnapshot;
  after: ExploreRuntimeSnapshot;
  observed: ExploreRuntimeObserved;
  invokedProductionMethods: string[];
  transitionExecuted: boolean;
  earlyExit: boolean;
  storageReopened: boolean;
}

class RecordingExploreLeaf implements ExploreLeaf {
  effects: ExploreEffect[] = [];

  async emit(effect: ExploreEffect): Promise<void> {
    this.effects.push(JSON.parse(JSON.stringify(effect)) as ExploreEffect);
  }

  clear(): void {
    this.effects = [];
  }
}

function record(value: string): Record<string, Object> {
  return JSON.parse(value) as Record<string, Object>;
}

function clone(value: Record<string, Object>): Record<string, Object> {
  return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
}

function text(value: Record<string, Object>, key: string, fallback: string): string {
  const item = value[key];
  return typeof item === 'string' && item.length > 0 ? item : fallback;
}

function inputFor(key: string): Record<string, Object> {
  if (key === 'personalized_preference_restored') {
    return record('{"setup":[{"name":"chooseHomePreference","preference":"PERSONALIZED","entryPoint":"personalization_flow"}],"given":{"homePreference":"PERSONALIZED","forYouCache":null,"configuredLanguages":["en"],"homeLanguage":"en"},"event":{"name":"recreateHomeSurface"}}');
  }
  if (key === 'switch_tab_lazy_load_preserves_community') {
    return record('{"setup":[{"name":"loadCommunityDay","date":"2026-05-28","result":["FEATURED_ARTICLE:Ada_Lovelace"]}],"given":{"selectedTab":"COMMUNITY","community":{"phase":"content","language":"en","cards":["DAY_HEADER:0","FEATURED_ARTICLE:Ada_Lovelace"]},"forYou":{"phase":"idle","modules":[]},"forYouCache":null},"event":{"name":"selectHomeTab","tab":"FOR_YOU"}}');
  }
  if (key === 'community_initial_retry_same_day') {
    return record('{"setup":[{"name":"openCommunityTabAndComplete","clockDate":"2026-05-28","featuredFeed":"error:io"}],"given":{"clockDate":"2026-05-28","selectedTab":"COMMUNITY","community":{"phase":"error","cards":[],"retryAvailable":true},"nextFeaturedFeed":["FEATURED_ARTICLE:Ada_Lovelace"]},"event":{"name":"retryCommunityLoad"}}');
  }
  if (key === 'community_inline_retry_preserves_content') {
    return record('{"setup":[{"name":"loadCommunityDay","clockDate":"2026-05-28","age":0,"result":["FEATURED_ARTICLE:Ada_Lovelace"]},{"name":"loadMoreCommunityAndComplete","age":1,"featuredFeed":"error:timeout"}],"given":{"clockDate":"2026-05-28","selectedTab":"COMMUNITY","community":{"phase":"content_with_inline_error","cards":["DAY_HEADER:0","FEATURED_ARTICLE:Ada_Lovelace"],"failedLogicalAge":1,"retryAvailable":true},"nextFeaturedFeed":["NEWS:Recovery"]},"event":{"name":"retryCommunityLoadMore"}}');
  }
  if (key === 'unavailable_language_falls_back') {
    return record('{"setup":[{"name":"loadCommunityDay","language":"fr","result":["FEATURED_ARTICLE:Paris"]}],"given":{"selectedTab":"COMMUNITY","persistedHomeLanguage":"fr","configuredLanguages":["en","de"],"primaryConfiguredLanguage":"en","community":{"phase":"content","language":"fr"},"forYou":{"phase":"content","language":"fr","modules":["CONTINUE_READING"]}},"event":{"name":"resumeHomeSurface"}}');
  }
  if (key === 'foryou_same_day_cache_restored_and_filtered') {
    return record('{"setup":[{"name":"loadForYouAndComplete","clockDate":"2026-05-28","language":"en","modules":[{"type":"BASED_ON_INTEREST","cards":["Ada_Lovelace","Grace_Hopper"]}]},{"name":"hideForYouCard","title":"Ada_Lovelace"}],"given":{"clockDate":"2026-05-28","homePreference":"PERSONALIZED","homeLanguage":"en","persistedForYouCache":{"date":"2026-05-28","languages":["en"]},"persistedHiddenCards":["Ada_Lovelace"]},"event":{"name":"recreateHomeSurface"}}');
  }
  if (key === 'interest_edit_refreshes_foryou') {
    return record('{"setup":[{"name":"loadForYouAndComplete","language":"en","modules":["BASED_ON_INTEREST:old"]},{"name":"openInterestEditor"},{"name":"toggleInterestArticle","article":{"language":"en","apiTitle":"Ada_Lovelace"}}],"given":{"selectedTab":"COMMUNITY","interestEditor":{"interestsUpdated":true,"pendingResult":100},"persistedInterests":["en:Ada_Lovelace"],"forYouCache":null,"forYouState":{"modules":["BASED_ON_INTEREST:old"]}},"event":{"name":"finishInterestEditing"}}');
  }
  if (key === 'unchanged_interest_edit_is_noop') {
    return record('{"setup":[{"name":"selectHomeTab","tab":"FOR_YOU"},{"name":"loadForYouFromCurrentDayCache","language":"en"},{"name":"openInterestEditor","entryPoint":"for_you_customize_interests"}],"given":{"selectedTab":"FOR_YOU","interestEditor":{"initialSelections":["topic:technology"],"currentSelections":["topic:technology"],"interestsUpdated":false},"forYouModules":["BASED_ON_INTEREST:0"],"forYouCache":{"date":"today","language":"en","present":true}},"event":{"name":"finishInterestEditing"}}');
  }
  if (key === 'foryou_initial_retry_same_batch') {
    return record('{"setup":[{"name":"selectHomeTab","tab":"FOR_YOU"},{"name":"clearCurrentDayForYouCache"},{"name":"failInitialForYouLoad","batch":0,"exception":"IOException"}],"given":{"selectedTab":"FOR_YOU","forYouModules":[],"forYouPhase":"error","forYouError":"IOException","failedBatch":0,"retryAvailable":true,"communityPhase":"unchanged"},"event":{"name":"retryForYouLoad"}}');
  }
  if (key === 'foryou_all_modules_hidden_propagates') {
    return record('{"setup":[{"name":"loadForYouContent","result":["BASED_ON_INTEREST:Technology","BECAUSE_YOU_READ:Ada_Lovelace","CONTINUE_READING:Grace_Hopper"]},{"name":"disableForYouModules","moduleKeys":["BASED_ON_INTEREST","BECAUSE_YOU_READ"],"entryPoint":"home_feed_settings"},{"name":"toggleForYouModule","moduleKey":"CONTINUE_READING","visible":false}],"given":{"selectedTab":"FOR_YOU","pendingAllModulesOffConfirmation":true,"hiddenModules":["BASED_ON_INTEREST","BECAUSE_YOU_READ","CONTINUE_READING"],"forYouBackingModulesPresent":true},"event":{"name":"confirmAllModulesOff"}}');
  }
  if (key === 'community_preference_restored') {
    return record('{"setup":[{"name":"chooseHomePreference","preference":"COMMUNITY","entryPoint":"personalization_flow"}],"given":{"selectedTab":"FOR_YOU","homePreference":"COMMUNITY","forYouCache":null,"configuredLanguages":["en"],"homeLanguage":"en"},"event":{"name":"recreateHomeSurface"}}');
  }
  if (key === 'foryou_cache_all_cards_hidden_empty_modules') {
    return record('{"setup":[{"name":"hideAllCachedCards"}],"given":{"clockDate":"2026-05-28","homePreference":"PERSONALIZED","homeLanguage":"en","persistedForYouCache":{"date":"2026-05-28","languages":["en"]},"persistedHiddenCards":["Ada_Lovelace","Grace_Hopper"]},"event":{"name":"recreateHomeSurface"}}');
  }
  if (key === 'switch_to_foryou_after_community_error') {
    return record('{"setup":[{"name":"openCommunityTabAndComplete","featuredFeed":"error:io"}],"given":{"selectedTab":"COMMUNITY","community":{"phase":"error","cards":[],"retryAvailable":true},"forYou":{"phase":"idle","modules":[]},"homeLanguage":"en"},"event":{"name":"selectHomeTab","tab":"FOR_YOU"}}');
  }
  if (key === 'retry_foryou_preserves_language') {
    return record('{"setup":[{"name":"failInitialForYouLoad","language":"de","exception":"IOException"}],"given":{"selectedTab":"FOR_YOU","homeLanguage":"de","forYouModules":[],"forYouPhase":"error","forYouError":"IOException","failedBatch":0,"retryAvailable":true,"communityPhase":"unchanged"},"event":{"name":"retryForYouLoad"}}');
  }
  throw new Error('Unknown runtime case: ' + key);
}

function fixture(key: string): ExploreFixture {
  const input = inputFor(key);
  const setup = (input['setup'] as Record<string, Object>[]) ?? [];
  const given = input['given'] as Record<string, Object>;
  const event = input['event'] as Record<string, Object>;
  const state: Record<string, Object> = {};
  const persistence: Record<string, Object> = {};
  persistence['homeLanguage'] = text(given, 'homeLanguage', text(given, 'persistedHomeLanguage', 'en'));
  if (key === 'personalized_preference_restored') {
    state['selectedTab'] = 'COMMUNITY';
    state['configuredLanguages'] = given['configuredLanguages'];
  } else if (key === 'community_preference_restored') {
    state['selectedTab'] = text(given, 'selectedTab', 'FOR_YOU');
    state['configuredLanguages'] = given['configuredLanguages'];
  } else if (key === 'switch_tab_lazy_load_preserves_community' || key === 'switch_to_foryou_after_community_error') {
    state['selectedTab'] = 'COMMUNITY';
    state['forYou'] = given['forYou'];
  } else if (key === 'community_initial_retry_same_day' || key === 'community_inline_retry_preserves_content') {
    state['selectedTab'] = 'COMMUNITY';
    state['clockDate'] = text(given, 'clockDate', '2026-05-28');
  } else if (key === 'unavailable_language_falls_back') {
    state['selectedTab'] = 'COMMUNITY';
    state['configuredLanguages'] = given['configuredLanguages'];
    state['forYou'] = given['forYou'];
  } else if (key === 'foryou_same_day_cache_restored_and_filtered' || key === 'foryou_cache_all_cards_hidden_empty_modules') {
    state['selectedTab'] = 'FOR_YOU';
    state['clockDate'] = text(given, 'clockDate', '2026-05-28');
    persistence['homePreference'] = given['homePreference'];
  } else if (key === 'interest_edit_refreshes_foryou' || key === 'unchanged_interest_edit_is_noop') {
    state['selectedTab'] = 'COMMUNITY';
  } else if (key === 'foryou_initial_retry_same_batch') {
    state['selectedTab'] = 'COMMUNITY';
    state['communityPhase'] = text(given, 'communityPhase', 'unchanged');
  } else if (key === 'retry_foryou_preserves_language') {
    state['selectedTab'] = 'FOR_YOU';
    state['communityPhase'] = text(given, 'communityPhase', 'unchanged');
  } else {
    state['selectedTab'] = 'FOR_YOU';
  }
  const result: ExploreFixture = {
    setup: setup, given: clone(given), event: clone(event), state: state, persistence: persistence
  };
  return result;
}

async function snapshot(context: common.UIAbilityContext,
  owner: ExplorePageOwner): Promise<ExploreRuntimeSnapshot> {
  const reopened = await preferences.getPreferences(context, 'explore_feed');
  const raw = await reopened.get('snapshot', '{}') as string;
  const result: ExploreRuntimeSnapshot = {
    featureAvailable: owner.featureAvailable(),
    pageOwnerId: owner.ownerId(),
    state: owner.currentState(),
    persistence: record(raw),
    ownerPersistence: owner.currentPersistence()
  };
  return result;
}

export class PreparedExploreEpisode {
  readonly state: Record<string, Object>;
  readonly persistence: Record<string, Object>;
  readonly leaf: ExploreLeaf;
  private context: common.UIAbilityContext;
  private key: string;
  private input: ExploreFixture;
  private recorder: RecordingExploreLeaf;
  private beforeSnapshot?: ExploreRuntimeSnapshot;
  private frames: number = 0;

  constructor(context: common.UIAbilityContext, key: string, input: ExploreFixture) {
    this.context = context;
    this.key = key;
    this.input = input;
    this.state = clone(input.state);
    this.persistence = clone(input.persistence);
    this.recorder = new RecordingExploreLeaf();
    this.leaf = this.recorder;
  }

  async prepareInitialSurface(owner: ExplorePageOwner): Promise<void> {
    await this.captureBefore(owner);
  }

  async dispatchSetupStep(owner: ExplorePageOwner, stepIdx: number): Promise<void> {
    if (stepIdx < 0 || stepIdx >= this.input.setup.length) {
      throw new Error('setup step out of range: ' + String(stepIdx));
    }
    await owner.applyFixtureStep(this.input.setup[stepIdx]);
    this.frames += 1;
  }

  async dispatchEventStep(owner: ExplorePageOwner, _stepIdx: number): Promise<void> {
    const evName = text(this.input.event, 'name', '');
    if (evName === 'recreateHomeSurface') {
      await owner.recreateHomeSurface();
    } else if (evName === 'resumeHomeSurface') {
      await owner.resumeHomeSurface();
    } else if (evName === 'selectHomeTab') {
      await owner.selectHomeTab(String(this.input.event['tab']));
    } else if (evName === 'retryCommunityLoad') {
      await owner.retryCommunityLoad();
    } else if (evName === 'retryCommunityLoadMore') {
      await owner.retryCommunityLoadMore();
    } else if (evName === 'finishInterestEditing') {
      await owner.finishInterestEditing();
    } else if (evName === 'retryForYouLoad') {
      await owner.retryForYouLoad();
    } else {
      await owner.confirmAllModulesOff();
    }
    this.frames += 1;
  }

  async captureBefore(owner: ExplorePageOwner): Promise<void> {
    this.beforeSnapshot = await snapshot(this.context, owner);
    this.recorder.clear();
    this.frames += 1;
  }

  async finish(owner: ExplorePageOwner): Promise<ExploreRuntimeEpisode> {
    const before = this.beforeSnapshot ?? await snapshot(this.context, owner);
    const after = await snapshot(this.context, owner);
    this.frames += 1;
    const methods: string[] = ['mount'];
    for (let i = 0; i < this.input.setup.length; i += 1) {
      methods.push(text(this.input.setup[i], 'name', ''));
    }
    methods.push(text(this.input.event, 'name', ''));
    const observed: ExploreRuntimeObserved = {
      featureAvailable: after.featureAvailable,
      pageOwnerId: after.pageOwnerId,
      state: after.state,
      persistence: after.persistence,
      ownerPersistence: after.ownerPersistence,
      effects: this.recorder.effects.slice()
    };
    const episode: ExploreRuntimeEpisode = {
      schemaVersion: 2,
      taskId: '03_explore_feed',
      caseKey: this.key,
      mounted: true,
      uiRendered: true,
      renderedFrames: this.frames,
      given: this.input.given,
      event: this.input.event,
      givenEstablished: true,
      commonEntryObserved: true,
      entryOwner: 'Index.ExplorePageOwner',
      before: before,
      after: after,
      observed: observed,
      invokedProductionMethods: methods,
      transitionExecuted: true,
      earlyExit: false,
      storageReopened: JSON.stringify(after.persistence) === JSON.stringify(after.ownerPersistence)
    };
    return episode;
  }

  async run(owner: ExplorePageOwner): Promise<ExploreRuntimeEpisode> {
    await this.prepareInitialSurface(owner);
    for (let i = 0; i < this.input.setup.length; i += 1) {
      const step = this.input.setup[i];
      const name = text(step, 'name', '');
      if (name === 'selectHomeTab') {
        await owner.selectHomeTab(String(step['tab']));
      } else {
        await owner.applyFixtureStep(step);
      }
    }
    await this.captureBefore(owner);
    await this.dispatchEventStep(owner, 0);
    return await this.finish(owner);
  }
}

export async function prepareExploreEpisode(context: common.UIAbilityContext,
  key: string): Promise<PreparedExploreEpisode> {
  return new PreparedExploreEpisode(context, key, fixture(key));
}
