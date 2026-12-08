/*
 * ArkTS port of features/home/impl/.../search/{GlobalSearchEvent,GlobalSearchState,RoomListSearchDataSource,
 * GlobalSearchPresenter}.kt (Element X Android v26.09.2). The composition's LaunchedEffects are replaced by
 * explicit recomputation after each change; formatting of message bodies is reduced to the raw body.
 */
import { AsyncData, FeatureFlagService, FeatureFlags } from '../core/Platform';
import { EventId, MatrixClient, MessageSearch, RoomId, RoomInfo, RoomList, RoomListFilter } from '../matrix/MatrixApi';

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

export type GlobalSearchEvent = UpdateQuery | ClearQuery | ToggleSearchVisibility | UpdateTarget;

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

  constructor(isEnabled: boolean, isSearchActive: boolean, query: string, currentTarget: GlobalSearchTarget,
    results: AsyncData<GlobalSearchResults>) {
    this.isEnabled = isEnabled;
    this.isSearchActive = isSearchActive;
    this.query = query;
    this.currentTarget = currentTarget;
    this.results = results;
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

  setSearchQuery(searchQuery: string): void {
    const filter = searchQuery.trim().length === 0 ? RoomListFilter.none() : RoomListFilter.normalizedMatchRoomName(searchQuery);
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

  constructor(matrixClient: MatrixClient, featureFlagService: FeatureFlagService) {
    this.matrixClient = matrixClient;
    this.isEnabled = featureFlagService.isFeatureEnabled(FeatureFlags.MessageSearch);
    this.roomListSearchDataSource = new RoomListSearchDataSource(matrixClient);
    this.currentMessageSearch = matrixClient.messageSearchService.createMessageSearch();
  }

  get state(): GlobalSearchState {
    return new GlobalSearchState(this.isEnabled, this.isSearchActive, this.query, this.currentTarget, this.searchResults);
  }

  handleEvent(event: GlobalSearchEvent): void {
    if (event instanceof UpdateQuery) {
      this.setQuery(event.query);
    } else if (event instanceof ClearQuery) {
      this.setQuery('');
    } else if (event instanceof ToggleSearchVisibility) {
      this.isSearchActive = !this.isSearchActive;
      this.setQuery('');
    } else if (event instanceof UpdateTarget) {
      this.currentTarget = event.target;
      this.collectResults();
    }
  }

  /** LaunchedEffect(queryState.text): apply the query to both searches. */
  private setQuery(text: string): void {
    this.query = text;
    this.roomListSearchDataSource.setSearchQuery(this.query);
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
