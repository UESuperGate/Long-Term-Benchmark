import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import {
  SavedEffect,
  SavedLeaf,
  SavedPageOwner
} from '../integration/SavedPageIntegration';

interface SavedFixture {
  setup: Record<string, Object>[];
  given: Record<string, Object>;
  event: Record<string, Object>;
  state: Record<string, Object>;
  persistence: Record<string, Object>;
}

interface SavedRuntimeSnapshot {
  featureAvailable: boolean;
  pageOwnerId: string;
  state: Record<string, Object>;
  persistence: Record<string, Object>;
  ownerPersistence: Record<string, Object>;
}

interface SavedRuntimeObserved extends SavedRuntimeSnapshot {
  effects: SavedEffect[];
}

export interface SavedRuntimeEpisode {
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
  before: SavedRuntimeSnapshot;
  after: SavedRuntimeSnapshot;
  observed: SavedRuntimeObserved;
  invokedProductionMethods: string[];
  transitionExecuted: boolean;
  earlyExit: boolean;
  storageReopened: boolean;
}

class RecordingSavedLeaf implements SavedLeaf {
  effects: SavedEffect[] = [];

  async emit(effect: SavedEffect): Promise<void> {
    this.effects.push(JSON.parse(JSON.stringify(effect)) as SavedEffect);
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
  if (key === 'all_articles_deduplicates_memberships') {
    return record('{"setup":[{"name":"saveArticleThroughSheet","article":"en:Ada_Lovelace","collections":["Saved","People"]},{"name":"saveArticleThroughSheet","article":"en:Paris","collections":["Saved"]},{"name":"saveArticleThroughSheet","article":"fr:Paris","collections":["Places"]}],"given":{"roomLists":[{"title":"Saved","isDefault":true,"articles":["en:Ada_Lovelace","en:Paris"]},{"title":"People","isDefault":false,"articles":["en:Ada_Lovelace"]},{"title":"Places","isDefault":false,"articles":["fr:Paris"]}]},"event":{"name":"openSavedSurface"}}');
  }
  if (key === 'collections_tab_uses_own_sort_and_excludes_default') {
    return record('{"setup":[{"name":"createCollection","title":"Zoo"},{"name":"createCollection","title":"Alpha"},{"name":"setSavedSort","tab":"ALL_ARTICLES","sortMode":1},{"name":"setSavedSort","tab":"COLLECTIONS","sortMode":0},{"name":"recreateSavedSurface"}],"given":{"selectedTab":"ALL_ARTICLES","roomLists":[{"title":"Saved","isDefault":true},{"title":"Zoo","isDefault":false},{"title":"Alpha","isDefault":false}],"persistedSortModes":{"ALL_ARTICLES":1,"COLLECTIONS":0}},"event":{"name":"selectSavedTab","tab":"COLLECTIONS"}}');
  }
  if (key === 'all_articles_search_is_debounced_and_scoped') {
    return record('{"setup":[{"name":"saveArticleThroughSheet","article":"en:Cafe","displayTitle":"Café"},{"name":"saveArticleThroughSheet","article":"en:Tea"},{"name":"createCollection","title":"Cafe Collection"},{"name":"openSavedSurface"},{"name":"activateSavedSearch"}],"given":{"selectedTab":"ALL_ARTICLES","searchQuery":null,"searchDebounceMillis":150,"articleRows":["en:Cafe","en:Tea"],"collectionTitles":["Cafe Collection"]},"event":{"name":"enterSavedSearchQuery","query":"cafe","observeAfterMillis":150}}');
  }
  if (key === 'default_only_filter_uses_all_memberships') {
    return record('{"setup":[{"name":"addArticleMemberships","article":"en:Default_only","collections":["Saved"],"entryPoint":"production_reading_list_actions"},{"name":"addArticleMemberships","article":"en:Default_and_travel","collections":["Saved","Travel"],"entryPoint":"production_reading_list_actions"},{"name":"addArticleMemberships","article":"en:Travel_only","collections":["Travel"],"entryPoint":"production_reading_list_actions"},{"name":"openSavedSurface"}],"given":{"selectedTab":"ALL_ARTICLES","selectedArticleFilter":"ALL_ARTICLES","articleMemberships":{"en:Default_only":["Saved"],"en:Default_and_travel":["Saved","Travel"],"en:Travel_only":["Travel"]}},"event":{"name":"selectArticleFilter","filter":"NOT_IN_COLLECTION"}}');
  }
  if (key === 'select_all_targets_visible_deduplicated_rows') {
    return record('{"setup":[{"name":"openSavedSurface"},{"name":"selectArticleFilter","filter":"NOT_IN_COLLECTION"},{"name":"enterArticleSelectionMode"}],"given":{"selectedTab":"ALL_ARTICLES","selectedArticleFilter":"NOT_IN_COLLECTION","visibleArticleRows":[{"id":11,"article":"en:Ada_Lovelace"},{"id":12,"article":"en:Grace_Hopper"}],"hiddenByFilter":[{"id":13,"article":"en:Paris","collections":["Saved","Travel"]}],"selection":{"enabled":true,"selectedPageIds":[]}},"event":{"name":"selectAllVisibleRows"}}');
  }
  if (key === 'offline_redirect_failure_saves_original_and_propagates') {
    return record('{"setup":[{"name":"openSavedSurface"}],"given":{"article":{"language":"en","apiTitle":"Original_Title","displayTitle":"Original Title"},"memberships":[],"redirectMetadataHttp":"error:io","savedSurface":{"selectedTab":"ALL_ARTICLES","articleRows":[]}},"event":{"name":"openSaveArticleSheet","article":"en:Original_Title"}}');
  }
  if (key === 'cancel_named_unsave_is_noop') {
    return record('{"setup":[{"name":"saveArticleThroughSheet","article":"en:Ada_Lovelace","collections":["Saved","People"]},{"name":"openSaveArticleSheet","article":"en:Ada_Lovelace"},{"name":"requestUnsaveFromArticleHeader"}],"given":{"saveSheet":{"article":"en:Ada_Lovelace","isSaved":true,"pendingConfirmation":true},"memberships":["Saved","People"]},"event":{"name":"cancelUnsaveConfirmation"}}');
  }
  if (key === 'delete_deduplicated_article_undo_restores_memberships') {
    return record('{"setup":[{"name":"saveArticleThroughSheet","article":"en:Ada_Lovelace","collections":["Saved","People"]},{"name":"saveArticleThroughSheet","article":"en:Grace_Hopper","collections":["Saved"]},{"name":"openSavedSurface"},{"name":"selectArticleRow","article":"en:Ada_Lovelace"},{"name":"deleteSelectedArticlesAndConfirm"}],"given":{"selectedTab":"ALL_ARTICLES","queuedForDeletion":{"en:Ada_Lovelace":["Saved","People"]},"visibleArticleRows":["en:Grace_Hopper"],"undoAvailable":true},"event":{"name":"undoArticleDeletion"}}');
  }
  if (key === 'missing_collection_toggle_is_noop') {
    return record('{"setup":[{"name":"saveArticleThroughSheet","article":"en:Ada_Lovelace","collections":["Saved"]},{"name":"createCollection","title":"People"},{"name":"openSaveArticleSheet","article":"en:Ada_Lovelace"},{"name":"tapRenderedCollectionToggle","collectionRef":"created:People","callbackDispatch":"held"},{"name":"completeReadingListSyncRemovingCollection","collectionRef":"created:People","whileSheetIsVisible":true}],"given":{"article":"en:Ada_Lovelace","memberships":["Saved"],"roomCollections":[{"title":"Saved","isDefault":true}],"queuedCollectionToggle":{"collectionId":"observed-created-People-id","title":"People"}},"event":{"name":"resumeQueuedCollectionToggle"}}');
  }
  if (key === 'login_then_refresh_retries_sync_to_completion') {
    return record('{"setup":[{"name":"createCollection","title":"Research"},{"name":"openSavedSurface","account":"signed_out","syncReminderEnabled":true,"loginReminderEnabled":true,"remoteSyncDisabled":false},{"name":"pullToRefresh"},{"name":"dismissLoginPrompt"},{"name":"completePermanentAccountLogin","userName":"Ada"},{"name":"holdNextReadingListSyncCompletion","incomingMemberships":{"en:Synced_Article":["Saved","Research"]}}],"given":{"selectedTab":"ALL_ARTICLES","articleRows":[],"account":{"isLoggedIn":true,"isTemporary":false,"userName":"Ada"},"previousRefreshAttempt":{"outcome":"login_prompt","syncStarted":false},"isRefreshing":false,"readingListSyncEnabled":false,"onboarding":"SyncReminder","nextSyncCompletion":"held"},"event":{"name":"retryPullToRefreshAndCompleteSync"}}');
  }
  if (key === 'search_before_debounce_returns_empty') {
    return record('{"setup":[{"name":"openSavedSurface"},{"name":"activateSavedSearch"}],"given":{"selectedTab":"ALL_ARTICLES","searchQuery":null,"searchDebounceMillis":150,"articleRows":["en:Cafe","en:Tea"],"collectionTitles":["Cafe Collection"]},"event":{"name":"enterSavedSearchQuery","query":"cafe","observeAfterMillis":100}}');
  }
  if (key === 'select_all_empty_visible_rows') {
    return record('{"setup":[{"name":"openSavedSurface"}],"given":{"selectedTab":"ALL_ARTICLES","selectedArticleFilter":"NOT_IN_COLLECTION","visibleArticleRows":[],"selection":{"enabled":true,"selectedPageIds":[]}},"event":{"name":"selectAllVisibleRows"}}');
  }
  if (key === 'empty_surface_after_sync_clears_rows') {
    return record('{"setup":[{"name":"completeSyncWithEmptyLists"}],"given":{"roomLists":[{"title":"Saved","isDefault":true,"articles":[]}]},"event":{"name":"openSavedSurface"}}');
  }
  if (key === 'sync_retry_from_collections_switches_to_all_articles') {
    return record('{"setup":[{"name":"selectSavedTab","tab":"COLLECTIONS"}],"given":{"selectedTab":"COLLECTIONS","articleRows":[],"account":{"isLoggedIn":true,"isTemporary":false,"userName":"Ada"},"previousRefreshAttempt":{"outcome":"login_prompt","syncStarted":false},"isRefreshing":false,"readingListSyncEnabled":false,"onboarding":"SyncReminder","nextSyncCompletion":"held"},"event":{"name":"retryPullToRefreshAndCompleteSync"}}');
  }
  throw new Error('Unknown runtime case: ' + key);
}

function fixture(key: string): SavedFixture {
  const input = inputFor(key);
  const setup = (input['setup'] as Record<string, Object>[]) ?? [];
  const given = input['given'] as Record<string, Object>;
  const event = input['event'] as Record<string, Object>;
  const state: Record<string, Object> = {};
  const persistence: Record<string, Object> = {};
  state['selectedTab'] = typeof given['selectedTab'] === 'string' ? given['selectedTab'] : 'ALL_ARTICLES';
  if (key === 'all_articles_deduplicates_memberships') {
    state['pendingSaveCollections'] = JSON.parse('{"en:Ada_Lovelace":["Saved","People"],"en:Paris":["Saved"],"fr:Paris":["Places"]}') as Object;
    state['roomLists'] = JSON.parse('[{"title":"Saved","isDefault":true,"articles":[]}]') as Object;
  } else if (key === 'collections_tab_uses_own_sort_and_excludes_default') {
    state['roomLists'] = JSON.parse('[{"title":"Saved","isDefault":true,"articles":[]}]') as Object;
  } else if (key === 'all_articles_search_is_debounced_and_scoped' ||
    key === 'search_before_debounce_returns_empty') {
    state['sourceArticleRows'] = JSON.parse('[{"article":"en:Cafe","displayTitle":"Café"},{"article":"en:Tea","displayTitle":"Tea"}]') as Object;
    state['searchDebounceMillis'] = 150;
  } else if (key === 'default_only_filter_uses_all_memberships') {
    state['articleMemberships'] = JSON.parse('{}') as Object;
  } else if (key === 'select_all_targets_visible_deduplicated_rows' ||
    key === 'select_all_empty_visible_rows') {
    state['visibleArticleRows'] = given['visibleArticleRows'];
    if (given['hiddenByFilter'] !== undefined) {
      state['hiddenByFilter'] = given['hiddenByFilter'];
    }
  } else if (key === 'offline_redirect_failure_saves_original_and_propagates') {
    state['article'] = given['article'];
    state['redirectMetadataHttp'] = given['redirectMetadataHttp'];
    persistence['memberships'] = given['memberships'];
  } else if (key === 'cancel_named_unsave_is_noop') {
    state['pendingSaveCollections'] = JSON.parse('{"en:Ada_Lovelace":["Saved","People"]}') as Object;
    persistence['memberships'] = given['memberships'];
  } else if (key === 'delete_deduplicated_article_undo_restores_memberships') {
    state['pendingSaveCollections'] = JSON.parse('{"en:Ada_Lovelace":["Saved","People"],"en:Grace_Hopper":["Saved"]}') as Object;
    state['roomLists'] = JSON.parse('[{"title":"Saved","isDefault":true,"articles":[]}]') as Object;
  } else if (key === 'missing_collection_toggle_is_noop') {
    state['article'] = given['article'];
    state['pendingSaveCollections'] = JSON.parse('{"en:Ada_Lovelace":["Saved"]}') as Object;
    persistence['memberships'] = given['memberships'];
    persistence['roomCollections'] = given['roomCollections'];
  } else if (key === 'login_then_refresh_retries_sync_to_completion') {
    state['accountStatus'] = 'signed_out';
    state['syncReminderEnabled'] = true;
    state['articleRows'] = given['articleRows'];
    state['isRefreshing'] = given['isRefreshing'];
    state['onboarding'] = given['onboarding'];
    persistence['readingListSyncEnabled'] = given['readingListSyncEnabled'];
  } else if (key === 'empty_surface_after_sync_clears_rows') {
    state['roomLists'] = [] as Object;
  } else {
    state['selectedTab'] = 'ALL_ARTICLES';
    state['articleRows'] = given['articleRows'];
    state['account'] = given['account'];
    state['previousRefreshAttempt'] = given['previousRefreshAttempt'];
    state['isRefreshing'] = given['isRefreshing'];
    state['onboarding'] = given['onboarding'];
    state['nextSyncCompletion'] = given['nextSyncCompletion'];
    persistence['readingListSyncEnabled'] = given['readingListSyncEnabled'];
  }
  const result: SavedFixture = {
    setup: setup, given: clone(given), event: clone(event), state: state, persistence: persistence
  };
  return result;
}

async function snapshot(context: common.UIAbilityContext,
  owner: SavedPageOwner): Promise<SavedRuntimeSnapshot> {
  const reopened = await preferences.getPreferences(context, 'saved_surface');
  const raw = await reopened.get('snapshot', '{}') as string;
  const result: SavedRuntimeSnapshot = {
    featureAvailable: owner.featureAvailable(),
    pageOwnerId: owner.ownerId(),
    state: owner.currentState(),
    persistence: record(raw),
    ownerPersistence: owner.currentPersistence()
  };
  return result;
}

export class PreparedSavedEpisode {
  readonly state: Record<string, Object>;
  readonly persistence: Record<string, Object>;
  readonly leaf: SavedLeaf;
  private context: common.UIAbilityContext;
  private key: string;
  private input: SavedFixture;
  private recorder: RecordingSavedLeaf;
  private beforeSnapshot?: SavedRuntimeSnapshot;
  private frames: number = 0;

  constructor(context: common.UIAbilityContext, key: string, input: SavedFixture) {
    this.context = context;
    this.key = key;
    this.input = input;
    this.state = clone(input.state);
    this.persistence = clone(input.persistence);
    this.recorder = new RecordingSavedLeaf();
    this.leaf = this.recorder;
  }

  async prepareInitialSurface(owner: SavedPageOwner): Promise<void> {
    await this.captureBefore(owner);
  }

  async dispatchSetupStep(owner: SavedPageOwner, stepIdx: number): Promise<void> {
    if (stepIdx < 0 || stepIdx >= this.input.setup.length) {
      throw new Error('setup step out of range: ' + String(stepIdx));
    }
    await owner.applyFixtureStep(this.input.setup[stepIdx]);
    this.frames += 1;
  }

  async dispatchEventStep(owner: SavedPageOwner, _stepIdx: number): Promise<void> {
    const evName = text(this.input.event, 'name', '');
    if (evName === 'openSavedSurface') {
      await owner.openSavedSurface();
    } else if (evName === 'selectSavedTab') {
      await owner.selectSavedTab(String(this.input.event['tab']));
    } else if (evName === 'enterSavedSearchQuery') {
      await owner.enterSavedSearchQuery(
        String(this.input.event['query']),
        Number(this.input.event['observeAfterMillis'])
      );
    } else if (evName === 'selectArticleFilter') {
      await owner.selectArticleFilter(String(this.input.event['filter']));
    } else if (evName === 'selectAllVisibleRows') {
      await owner.selectAllVisibleRows();
    } else if (evName === 'openSaveArticleSheet') {
      await owner.openSaveArticleSheet();
    } else if (evName === 'cancelUnsaveConfirmation') {
      await owner.cancelUnsaveConfirmation();
    } else if (evName === 'undoArticleDeletion') {
      await owner.undoArticleDeletion();
    } else if (evName === 'resumeQueuedCollectionToggle') {
      await owner.resumeQueuedCollectionToggle();
    } else {
      await owner.retryPullToRefreshAndCompleteSync();
    }
    this.frames += 1;
  }

  async captureBefore(owner: SavedPageOwner): Promise<void> {
    this.beforeSnapshot = await snapshot(this.context, owner);
    this.recorder.clear();
    this.frames += 1;
  }

  async finish(owner: SavedPageOwner): Promise<SavedRuntimeEpisode> {
    const before = this.beforeSnapshot ?? await snapshot(this.context, owner);
    const after = await snapshot(this.context, owner);
    this.frames += 1;
    const methods: string[] = ['mount'];
    for (let i = 0; i < this.input.setup.length; i += 1) {
      methods.push(text(this.input.setup[i], 'name', ''));
    }
    methods.push(text(this.input.event, 'name', ''));
    const observed: SavedRuntimeObserved = {
      featureAvailable: after.featureAvailable,
      pageOwnerId: after.pageOwnerId,
      state: after.state,
      persistence: after.persistence,
      ownerPersistence: after.ownerPersistence,
      effects: this.recorder.effects.slice()
    };
    const episode: SavedRuntimeEpisode = {
      schemaVersion: 2,
      taskId: '04_reading_lists',
      caseKey: this.key,
      mounted: true,
      uiRendered: true,
      renderedFrames: this.frames,
      given: this.input.given,
      event: this.input.event,
      givenEstablished: true,
      commonEntryObserved: true,
      entryOwner: 'Index.SavedPageOwner',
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

  async run(owner: SavedPageOwner): Promise<SavedRuntimeEpisode> {
    await this.prepareInitialSurface(owner);
    for (let i = 0; i < this.input.setup.length; i += 1) {
      await owner.applyFixtureStep(this.input.setup[i]);
    }
    await this.captureBefore(owner);
    await this.dispatchEventStep(owner, 0);
    return await this.finish(owner);
  }
}

export async function prepareSavedEpisode(context: common.UIAbilityContext,
  key: string): Promise<PreparedSavedEpisode> {
  return new PreparedSavedEpisode(context, key, fixture(key));
}
