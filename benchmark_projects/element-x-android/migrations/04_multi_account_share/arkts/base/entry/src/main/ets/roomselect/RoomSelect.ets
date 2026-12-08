/*
 * ArkTS port of libraries/roomselect/{api,impl} (Element X Android v26.09.4): RoomSelectMode,
 * RoomSelectSearchDataSource, RoomSelectEvent, RoomSelectState, RoomSelectPresenter and the entry point callback.
 */
import { CurrentUserMembership, MatrixClient, RoomId, RoomInfo } from '../matrix/MatrixApi';

export enum RoomSelectMode {
  Forward = 'Forward',
  Share = 'Share'
}

export const DEFAULT_MAX_NUMBER_OF_ROOMS: number = 10;

export class SelectRoomInfo {
  roomId: RoomId;
  name: string;

  constructor(roomId: RoomId, name: string) {
    this.roomId = roomId;
    this.name = name;
  }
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

/** RoomSelectEntryPoint.Callback */
export interface RoomSelectCallback {
  onRoomSelected(roomIds: RoomId[]): void;

  onCancel(): void;
}

/** Rooms of the session that can be filtered by a search query, and which only includes rooms the user has joined. */
export class RoomSelectSearchDataSource {
  private client: MatrixClient;
  private searchQuery: string = '';

  constructor(client: MatrixClient) {
    this.client = client;
  }

  setSearchQuery(searchQuery: string): void {
    this.searchQuery = searchQuery;
  }

  get roomInfoList(): SelectRoomInfo[] {
    const query = this.searchQuery.trim().toLowerCase();
    const seen = new Set<RoomId>();
    const result: SelectRoomInfo[] = [];
    for (const info of this.client.roomListService.roomSummaries()) {
      if (info.currentUserMembership !== CurrentUserMembership.JOINED) {
        continue;
      }
      if (query.length > 0 && !info.name.toLowerCase().includes(query)) {
        continue;
      }
      if (!seen.has(info.id)) {
        seen.add(info.id);
        result.push(new SelectRoomInfo(info.id, info.name));
      }
    }
    return result;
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

export class ToggleSearchActive {
}

export type RoomSelectEvent = ToggleSelectedRoom | UpdateQuery | ToggleSearchActive;

export class RoomSelectState {
  mode: RoomSelectMode;
  maxNumberOfRooms: number;
  resultState: SearchBarResultState;
  searchQuery: string;
  isSearchActive: boolean;
  selectedRooms: SelectRoomInfo[];

  constructor(mode: RoomSelectMode, maxNumberOfRooms: number, resultState: SearchBarResultState, searchQuery: string,
    isSearchActive: boolean, selectedRooms: SelectRoomInfo[]) {
    this.mode = mode;
    this.maxNumberOfRooms = maxNumberOfRooms;
    this.resultState = resultState;
    this.searchQuery = searchQuery;
    this.isSearchActive = isSearchActive;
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
  private isSearchActive: boolean = false;

  constructor(mode: RoomSelectMode, maxNumberOfRooms: number, client: MatrixClient) {
    this.mode = mode;
    this.maxNumberOfRooms = maxNumberOfRooms;
    this.dataSource = new RoomSelectSearchDataSource(client);
  }

  get state(): RoomSelectState {
    const rooms = this.dataSource.roomInfoList;
    let resultState: SearchBarResultState;
    if (rooms.length > 0) {
      resultState = new SearchBarResultState(SearchBarResultType.Results, rooms);
    } else if (this.isSearchActive) {
      resultState = new SearchBarResultState(SearchBarResultType.NoResultsFound);
    } else {
      resultState = new SearchBarResultState(SearchBarResultType.Initial);
    }
    return new RoomSelectState(this.mode, this.maxNumberOfRooms, resultState, this.query, this.isSearchActive,
      this.selectedRooms.slice());
  }

  handleEvent(event: RoomSelectEvent): void {
    if (event instanceof ToggleSelectedRoom) {
      const index = this.selectedRooms.findIndex((room: SelectRoomInfo) => room.roomId === event.roomId);
      if (index >= 0) {
        this.selectedRooms = this.selectedRooms.filter((_room: SelectRoomInfo, i: number) => i !== index);
      } else {
        const room = this.dataSource.roomInfoList.find((candidate: SelectRoomInfo) => candidate.roomId === event.roomId);
        if (room !== undefined) {
          this.selectedRooms = this.selectedRooms.concat([room]);
        }
      }
    } else if (event instanceof UpdateQuery) {
      this.query = event.query;
      this.dataSource.setSearchQuery(event.query);
    } else if (event instanceof ToggleSearchActive) {
      this.isSearchActive = !this.isSearchActive;
    }
  }
}
