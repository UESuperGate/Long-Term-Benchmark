/*
 * ArkTS port of libraries/roomselect/{api,impl} (Element X Android v26.10.1):
 * RoomSelectMode, RoomSelectSearchDataSource, RoomSelectRooms, RoomSelectEvent, RoomSelectState, RoomSelectPresenter.
 */
import { CurrentUserMembership, MatrixClient, RoomId, RoomInfo } from '../matrix/MatrixApi';

export enum RoomSelectModeKind {
  Forward = 'Forward',
  Share = 'Share'
}

/**
 * Forward content from [fromRoomId] to other rooms (the source room is excluded from the selectable rooms),
 * or share content coming from outside the application, with no source room.
 */
export class RoomSelectMode {
  kind: RoomSelectModeKind;
  fromRoomId: RoomId | null;

  private constructor(kind: RoomSelectModeKind, fromRoomId: RoomId | null) {
    this.kind = kind;
    this.fromRoomId = fromRoomId;
  }

  static forward(fromRoomId: RoomId): RoomSelectMode {
    return new RoomSelectMode(RoomSelectModeKind.Forward, fromRoomId);
  }

  static share(): RoomSelectMode {
    return new RoomSelectMode(RoomSelectModeKind.Share, null);
  }
}

const MAX_SUGGESTIONS_COUNT: number = 5;

export const DEFAULT_MAX_NUMBER_OF_ROOMS: number = 10;

export class SelectRoomInfo {
  roomId: RoomId;
  name: string;

  constructor(roomId: RoomId, name: string) {
    this.roomId = roomId;
    this.name = name;
  }
}

export function toSelectRoomInfo(info: RoomInfo): SelectRoomInfo {
  return new SelectRoomInfo(info.id, info.name);
}

export enum SearchBarResultType {
  Initial = 'Initial',
  NoResultsFound = 'NoResultsFound',
  Results = 'Results'
}

export class SearchBarResultState {
  type: SearchBarResultType;
  results: SelectRoomInfo[];

  constructor(type: SearchBarResultType, results: SelectRoomInfo[] = []) {
    this.type = type;
    this.results = results;
  }
}

export class RoomSelectRooms {
  suggestions: SelectRoomInfo[];
  allRooms: SelectRoomInfo[];
  roomsWithoutSuggestions: SelectRoomInfo[];

  constructor(suggestions: SelectRoomInfo[], allRooms: SelectRoomInfo[], roomsWithoutSuggestions: SelectRoomInfo[]) {
    this.suggestions = suggestions;
    this.allRooms = allRooms;
    this.roomsWithoutSuggestions = roomsWithoutSuggestions;
  }
}

/**
 * DataSource for RoomSummaryDetails that can be filtered by a search query,
 * and which only includes rooms the user can forward or share content to.
 */
export class RoomSelectSearchDataSource {
  private client: MatrixClient;
  private searchQuery: string = '';
  // The room the content is forwarded from cannot be a destination. There is no such room when sharing.
  private excludedRoomId: RoomId | null;
  /** The most recently visited rooms. They are only loaded once, and kept for as long as this data source lives. */
  private loadedSuggestions: SelectRoomInfo[];

  constructor(client: MatrixClient, mode: RoomSelectMode) {
    this.client = client;
    this.excludedRoomId = mode.kind === RoomSelectModeKind.Forward ? mode.fromRoomId : null;
    if (mode.kind === RoomSelectModeKind.Forward) {
      const infos = new Map<RoomId, RoomInfo>();
      for (const info of client.roomListService.roomSummaries()) {
        infos.set(info.id, info);
      }
      const suggestions: SelectRoomInfo[] = [];
      for (const roomId of client.recentlyVisitedRoomIds()) {
        const info = infos.get(roomId);
        if (info !== undefined && this.filterRoom(info) && suggestions.length < MAX_SUGGESTIONS_COUNT) {
          suggestions.push(toSelectRoomInfo(info));
        }
      }
      this.loadedSuggestions = suggestions;
    } else {
      // Rooms are only suggested when forwarding
      this.loadedSuggestions = [];
    }
  }

  private filterRoom(info: RoomInfo): boolean {
    return info.currentUserMembership === CurrentUserMembership.JOINED && !info.isSpace && info.id !== this.excludedRoomId;
  }

  setSearchQuery(searchQuery: string): void {
    this.searchQuery = searchQuery;
  }

  /** Every list the screen can display, computed together so that the rendered state is always consistent. */
  get rooms(): RoomSelectRooms {
    const query = this.searchQuery.trim().toLowerCase();
    const seen = new Set<RoomId>();
    const allRooms: SelectRoomInfo[] = [];
    for (const info of this.client.roomListService.roomSummaries()) {
      if (!this.filterRoom(info)) {
        continue;
      }
      if (query.length > 0 && !info.name.toLowerCase().includes(query)) {
        continue;
      }
      if (seen.has(info.id)) {
        continue;
      }
      seen.add(info.id);
      allRooms.push(toSelectRoomInfo(info));
    }
    const suggested = this.loadedSuggestions.map((room: SelectRoomInfo) => room.roomId);
    return new RoomSelectRooms(
      this.loadedSuggestions.slice(),
      allRooms,
      allRooms.filter((room: SelectRoomInfo) => !suggested.includes(room.roomId))
    );
  }
}

export class ToggleSelectedRoom {
  roomId: RoomId;

  constructor(roomId: RoomId) {
    this.roomId = roomId;
  }
}

export class UpdateQuery {
  query: string;

  constructor(query: string) {
    this.query = query;
  }
}

export type RoomSelectEvent = ToggleSelectedRoom | UpdateQuery;

export class RoomSelectState {
  mode: RoomSelectMode;
  maxNumberOfRooms: number;
  resultState: SearchBarResultState;
  suggestions: SelectRoomInfo[];
  searchQuery: string;
  selectedRooms: SelectRoomInfo[];

  constructor(mode: RoomSelectMode, maxNumberOfRooms: number, resultState: SearchBarResultState,
    suggestions: SelectRoomInfo[], searchQuery: string, selectedRooms: SelectRoomInfo[]) {
    this.mode = mode;
    this.maxNumberOfRooms = maxNumberOfRooms;
    this.resultState = resultState;
    this.suggestions = suggestions;
    this.searchQuery = searchQuery;
    this.selectedRooms = selectedRooms;
  }

  get canSelectMoreRooms(): boolean {
    return this.selectedRooms.length < this.maxNumberOfRooms;
  }
}

export class RoomSelectPresenter {
  private mode: RoomSelectMode;
  private maxNumberOfRooms: number;
  private dataSource: RoomSelectSearchDataSource;
  private selectedRooms: SelectRoomInfo[] = [];
  private query: string = '';

  constructor(mode: RoomSelectMode, maxNumberOfRooms: number, client: MatrixClient) {
    this.mode = mode;
    this.maxNumberOfRooms = maxNumberOfRooms;
    this.dataSource = new RoomSelectSearchDataSource(client, mode);
  }

  get state(): RoomSelectState {
    const rooms = this.dataSource.rooms;
    const isQueryBlank = this.query.trim().length === 0;
    const suggestions = isQueryBlank ? rooms.suggestions : [];
    // While searching the suggestions are hidden, so their rooms have to be part of the results
    const displayedRooms = isQueryBlank ? rooms.roomsWithoutSuggestions : rooms.allRooms;
    let resultState: SearchBarResultState;
    if (displayedRooms.length > 0) {
      resultState = new SearchBarResultState(SearchBarResultType.Results, displayedRooms);
    } else if (!isQueryBlank) {
      resultState = new SearchBarResultState(SearchBarResultType.NoResultsFound);
    } else {
      resultState = new SearchBarResultState(SearchBarResultType.Initial);
    }
    return new RoomSelectState(this.mode, this.maxNumberOfRooms, resultState, suggestions, this.query,
      this.selectedRooms.slice());
  }

  handleEvent(event: RoomSelectEvent): void {
    if (event instanceof ToggleSelectedRoom) {
      const index = this.selectedRooms.findIndex((room: SelectRoomInfo) => room.roomId === event.roomId);
      if (index >= 0) {
        this.selectedRooms = this.selectedRooms.filter((_room: SelectRoomInfo, i: number) => i !== index);
      } else {
        const rooms = this.dataSource.rooms;
        const room = rooms.suggestions.concat(rooms.allRooms)
          .find((candidate: SelectRoomInfo) => candidate.roomId === event.roomId);
        if (room === undefined) {
          return;
        }
        this.selectedRooms = this.selectedRooms.concat([room]);
      }
    } else if (event instanceof UpdateQuery) {
      this.query = event.query;
      this.dataSource.setSearchQuery(event.query);
    }
  }
}
