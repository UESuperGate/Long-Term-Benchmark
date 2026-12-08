/*
 * ArkTS port of features/home/impl/.../search/{GlobalSearchEvent,GlobalSearchState,RoomListSearchDataSource,
 * GlobalSearchPresenter}.kt (Element X Android v26.10.0). The composition's LaunchedEffects are replaced by
 * explicit recomputation after each change; formatting of message bodies is reduced to the raw body.
 */
import { AsyncData, Cancellable, FeatureFlagService, FeatureFlags, Poller } from '../core/Platform';
import {
  EventId, MatrixClient, MessageSearch, RoomId, RoomInfo, RoomList, RoomListFilter, SdkPendingTask, SearchBackfillStrategy
} from '../matrix/MatrixApi';
import { SearchHistoryResult, SearchHistoryResultType, SearchHistoryStore } from './history/SearchHistory';

/** The user typed in the search field. */
export class UpdateQuery {
  query: string;

  constructor(query: string) {
    this.query = query;
  }
}

export class ClearQuery {
}

export class ToggleSearchVisibility {
}

export enum GlobalSearchTarget {
  ROOMS = 'ROOMS',
  MESSAGES = 'MESSAGES'
}

export class UpdateTarget {
  target: GlobalSearchTarget;

  constructor(target: GlobalSearchTarget) {
    this.target = target;
  }
}

/** The user triggered the keyboard search action (enter key): save the current query to the search history. */
export class SaveQueryToHistory {
}

/** The user opened a room from the search results: save it to the search history. */
export class SaveRoomToHistory {
  roomId: RoomId;

  constructor(roomId: RoomId) {
    this.roomId = roomId;
  }
}

export enum SearchHistoryListItemKind {
  Query = 'query',
  Room = 'room'
}

/** A single entry in the global search history, displayed in the list of recent searches. */
export class SearchHistoryListItem {
  kind: SearchHistoryListItemKind;
  term: string;
  roomId: RoomId;
  roomInfo: RoomInfo | null;

  private constructor(kind: SearchHistoryListItemKind, term: string, roomId: RoomId, roomInfo: RoomInfo | null) {
    this.kind = kind;
    this.term = term;
    this.roomId = roomId;
    this.roomInfo = roomInfo;
  }

  static query(term: string): SearchHistoryListItem {
    return new SearchHistoryListItem(SearchHistoryListItemKind.Query, term, '', null);
  }

  static room(roomId: RoomId, roomInfo: RoomInfo): SearchHistoryListItem {
    return new SearchHistoryListItem(SearchHistoryListItemKind.Room, '', roomId, roomInfo);
  }

  get id(): string {
    return this.kind === SearchHistoryListItemKind.Query ? `query:${this.term}` : `room:${this.roomId}`;
  }
}

/** The user selected a search result from the search history. */
export class SearchHistoryResultSelected {
  resultItem: SearchHistoryListItem;

  constructor(resultItem: SearchHistoryListItem) {
    this.resultItem = resultItem;
  }
}

/** The user removed a search history entry. */
export class RemoveSearchHistoryResult {
  result: SearchHistoryListItem;

  constructor(result: SearchHistoryListItem) {
    this.result = result;
  }
}

/** The user cleared the search history. */
export class ClearSearchHistory {
}

export type GlobalSearchEvent = UpdateQuery | ClearQuery | ToggleSearchVisibility | UpdateTarget | SaveQueryToHistory |
SaveRoomToHistory | SearchHistoryResultSelected | RemoveSearchHistoryResult | ClearSearchHistory;

export class MessageSearchListItem {
  roomId: RoomId;
  eventId: EventId;
  body: string;
  roomInfo: RoomInfo;

  constructor(roomId: RoomId, eventId: EventId, body: string, roomInfo: RoomInfo) {
    this.roomId = roomId;
    this.eventId = eventId;
    this.body = body;
    this.roomInfo = roomInfo;
  }
}

export enum GlobalSearchResultsType {
  Rooms = 'rooms',
  Messages = 'messages'
}

export class GlobalSearchResults {
  type: GlobalSearchResultsType;
  rooms: RoomInfo[];
  messages: MessageSearchListItem[];

  constructor(type: GlobalSearchResultsType, rooms: RoomInfo[], messages: MessageSearchListItem[]) {
    this.type = type;
    this.rooms = rooms;
    this.messages = messages;
  }
}

export class GlobalSearchState {
  isEnabled: boolean;
  isSearchActive: boolean;
  query: string;
  currentTarget: GlobalSearchTarget;
  results: AsyncData<GlobalSearchResults>;
  history: AsyncData<SearchHistoryListItem[]>;

  constructor(isEnabled: boolean, isSearchActive: boolean, query: string, currentTarget: GlobalSearchTarget,
    results: AsyncData<GlobalSearchResults>, history: AsyncData<SearchHistoryListItem[]>) {
    this.isEnabled = isEnabled;
    this.isSearchActive = isSearchActive;
    this.query = query;
    this.currentTarget = currentTarget;
    this.results = results;
    this.history = history;
  }
}

export class RoomListSearchDataSource {
  private roomList: RoomList;

  constructor(client: MatrixClient) {
    this.roomList = client.roomListService.createRoomList();
  }

  get roomSummaries(): RoomInfo[] {
    return this.roomList.summaries();
  }

  setSearchQuery(searchQuery: string, additionalFilters: RoomListFilter | null): void {
    let filter: RoomListFilter;
    if (searchQuery.trim().length === 0) {
      filter = RoomListFilter.none();
    } else if (additionalFilters !== null) {
      filter = RoomListFilter.all([additionalFilters, RoomListFilter.normalizedMatchRoomName(searchQuery)]);
    } else {
      filter = RoomListFilter.normalizedMatchRoomName(searchQuery);
    }
    this.roomList.updateFilter(filter);
  }
}

export class GlobalSearchPresenter {
  private matrixClient: MatrixClient;
  private isEnabled: boolean;
  private roomListSearchDataSource: RoomListSearchDataSource;
  private currentMessageSearch: MessageSearch;
  private query: string = '';
  private isSearchActive: boolean = false;
  private currentTarget: GlobalSearchTarget = GlobalSearchTarget.ROOMS;
  private searchResults: AsyncData<GlobalSearchResults> = AsyncData.uninitialized<GlobalSearchResults>();
  private searchHistory: AsyncData<SearchHistoryListItem[]> = AsyncData.uninitialized<SearchHistoryListItem[]>();
  private searchHistoryStore: SearchHistoryStore;
  private poller: Poller;
  // StartSearchBackfillWhenVisible
  private hasBackfillRun: boolean = false;
  private isBackfillEffectActive: boolean = false;
  private backfillHandle: SdkPendingTask | null = null;
  private backfillJob: Cancellable | null = null;

  constructor(matrixClient: MatrixClient, featureFlagService: FeatureFlagService, searchHistoryStore: SearchHistoryStore,
    poller: Poller) {
    this.matrixClient = matrixClient;
    this.isEnabled = featureFlagService.isFeatureEnabled(FeatureFlags.MessageSearch);
    this.roomListSearchDataSource = new RoomListSearchDataSource(matrixClient);
    this.currentMessageSearch = matrixClient.messageSearchService.createMessageSearch();
    this.searchHistoryStore = searchHistoryStore;
    this.poller = poller;
    searchHistoryStore.addListener((history: SearchHistoryResult[]) => this.mapHistory(history));
    this.mapHistory(searchHistoryStore.history());
  }

  get state(): GlobalSearchState {
    return new GlobalSearchState(this.isEnabled, this.isSearchActive, this.query, this.currentTarget, this.searchResults,
      this.searchHistory);
  }

  private mapHistory(history: SearchHistoryResult[]): void {
    const mapped: SearchHistoryListItem[] = [];
    for (const result of history) {
      if (result.type === SearchHistoryResultType.Query) {
        mapped.push(SearchHistoryListItem.query(result.value));
      } else {
        const roomInfo = this.matrixClient.getRoomInfo(result.value);
        if (roomInfo !== null) {
          mapped.push(SearchHistoryListItem.room(result.value, roomInfo));
        }
      }
    }
    this.searchHistory = AsyncData.success<SearchHistoryListItem[]>(mapped);
  }

  handleEvent(event: GlobalSearchEvent): void {
    if (event instanceof UpdateQuery) {
      this.setQuery(event.query);
    } else if (event instanceof ClearQuery) {
      this.searchResults = AsyncData.uninitialized<GlobalSearchResults>();
      this.setQuery('');
    } else if (event instanceof ToggleSearchVisibility) {
      this.isSearchActive = !this.isSearchActive;
      this.setQuery('');
    } else if (event instanceof UpdateTarget) {
      this.currentTarget = event.target;
      this.collectResults();
    } else if (event instanceof SaveQueryToHistory) {
      const term = this.query;
      if (term.trim().length > 0) {
        this.searchHistoryStore.add(SearchHistoryResult.query(term));
      }
    } else if (event instanceof SaveRoomToHistory) {
      this.searchHistoryStore.add(SearchHistoryResult.room(event.roomId));
    } else if (event instanceof SearchHistoryResultSelected) {
      if (event.resultItem.kind === SearchHistoryListItemKind.Query) {
        this.currentTarget = GlobalSearchTarget.ROOMS;
        this.setQuery(event.resultItem.term);
      }
    } else if (event instanceof RemoveSearchHistoryResult) {
      const id = event.result.kind === SearchHistoryListItemKind.Query ? event.result.term : event.result.roomId;
      const result = this.searchHistoryStore.history().find((entry: SearchHistoryResult) => entry.id === id);
      if (result !== undefined) {
        this.searchHistoryStore.remove(result);
      }
    } else if (event instanceof ClearSearchHistory) {
      this.searchHistoryStore.clear();
    }
    this.updateBackfillEffect();
  }

  /**
   * StartSearchBackfillWhenVisible: while message search is enabled, the search screen is visible and no backfill
   * completed yet, keep a foreground backfill running; dispose it (cancel polling, close the handle) otherwise.
   */
  private updateBackfillEffect(): void {
    const shouldRun = this.isEnabled && this.isSearchActive && !this.hasBackfillRun;
    if (shouldRun && !this.isBackfillEffectActive) {
      this.isBackfillEffectActive = true;
      // When we open the message search, we want to backfill the search results so that we can show more results.
      const handle = this.matrixClient.searchBackfillService.startSearchBackfill(SearchBackfillStrategy.FOREGROUND);
      if (handle !== null) {
        this.backfillHandle = handle;
        this.backfillJob = this.poller.pollWhile(100, () => handle.isRunning(), () => {
          this.hasBackfillRun = true;
          this.updateBackfillEffect();
        });
      }
    } else if (!shouldRun && this.isBackfillEffectActive) {
      this.isBackfillEffectActive = false;
      if (this.backfillJob !== null) {
        this.backfillJob.cancel();
      }
      if (this.backfillHandle !== null) {
        this.backfillHandle.close();
      }
      this.backfillJob = null;
      this.backfillHandle = null;
    }
  }

  /** LaunchedEffect(queryState.text): apply the query to both searches. */
  private setQuery(text: string): void {
    this.query = text;
    // Apply the query to the room list search, looking only for joined rooms matching the query
    this.roomListSearchDataSource.setSearchQuery(this.query, RoomListFilter.joined());
    // Apply the query to the message search too
    this.currentMessageSearch.setQuery(this.query);
    this.collectResults();
  }

  /** LaunchedEffect(currentTarget): collect the results of the current target. */
  private collectResults(): void {
    if (this.currentTarget === GlobalSearchTarget.ROOMS) {
      // The room list data source always returns some values, even if the query is empty,
      // so we only want to update the search results if the query is not empty
      this.searchResults = this.query.length > 0
        ? AsyncData.success<GlobalSearchResults>(
          new GlobalSearchResults(GlobalSearchResultsType.Rooms, this.roomListSearchDataSource.roomSummaries, []))
        : AsyncData.uninitialized<GlobalSearchResults>();
      return;
    }
    const mappedResults: MessageSearchListItem[] = [];
    for (const result of this.currentMessageSearch.results()) {
      const roomInfo = this.matrixClient.getRoomInfo(result.roomId);
      if (roomInfo !== null) {
        mappedResults.push(new MessageSearchListItem(result.roomId, result.eventId, result.body, roomInfo));
      }
    }
    const paginationState = this.currentMessageSearch.paginationState();
    if (this.query.length === 0) {
      this.searchResults = AsyncData.uninitialized<GlobalSearchResults>();
    } else if (mappedResults.length > 0) {
      this.searchResults = AsyncData.success<GlobalSearchResults>(
        new GlobalSearchResults(GlobalSearchResultsType.Messages, [], mappedResults));
    } else if (!paginationState.isLoading && paginationState.endReached) {
      this.searchResults = AsyncData.success<GlobalSearchResults>(new GlobalSearchResults(GlobalSearchResultsType.Messages, [], []));
    } else if (paginationState.isLoading) {
      this.searchResults = AsyncData.loading<GlobalSearchResults>();
    } else {
      this.searchResults = AsyncData.uninitialized<GlobalSearchResults>();
    }
  }
}
