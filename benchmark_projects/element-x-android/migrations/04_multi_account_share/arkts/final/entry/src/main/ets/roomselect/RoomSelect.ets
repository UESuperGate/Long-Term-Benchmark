/*
 * ArkTS port of libraries/roomselect/{api,impl} (Element X Android v26.10.1): RoomSelectMode, RoomSelectSearchDataSource,
 * RoomSelectNavigator, RoomSelectEvent, RoomSelectState, RoomSelectPresenter and the entry point callback.
 * The composition is replaced by explicit recomputation of the derived state.
 */
import {
  CurrentUserMembership, MatrixClient, MatrixClientProvider, RoomId, SessionData, SessionId, SessionStore,
  SessionVerifiedStatus
} from '../matrix/MatrixApi';

export enum RoomSelectModeKind {
  Forward = 'Forward',
  Share = 'Share'
}

/** Forward content from [fromRoomId] (excluded from the selectable rooms), or share content coming from outside the app. */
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
  /** The rooms of the session [sessionId] have been selected. It can be another session than the initial one. */
  onRoomSelected(sessionId: SessionId, roomIds: RoomId[]): void;

  onCancel(): void;
}

export interface RoomSelectNavigator {
  navigateToSessionVerification(sessionId: SessionId): void;
}

/** Rooms of one session that can be filtered by a search query, and which only includes rooms content can be sent to. */
export class RoomSelectSearchDataSource {
  private client: MatrixClient;
  private searchQuery: string = '';
  // The room the content is forwarded from cannot be a destination. There is no such room when sharing.
  private excludedRoomId: RoomId | null;

  constructor(client: MatrixClient, mode: RoomSelectMode) {
    this.client = client;
    this.excludedRoomId = mode.kind === RoomSelectModeKind.Forward ? mode.fromRoomId : null;
  }

  setSearchQuery(searchQuery: string): void {
    this.searchQuery = searchQuery;
  }

  get rooms(): SelectRoomInfo[] {
    const query = this.searchQuery.trim().toLowerCase();
    const seen = new Set<RoomId>();
    const result: SelectRoomInfo[] = [];
    for (const info of this.client.roomListService.roomSummaries()) {
      if (info.currentUserMembership !== CurrentUserMembership.JOINED || info.isSpace || info.id === this.excludedRoomId) {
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

export class ToggleAccountListExpanded {
}

export class SelectAccount {
  sessionId: SessionId;

  constructor(sessionId: SessionId) {
    this.sessionId = sessionId;
  }
}

export type RoomSelectEvent = ToggleSelectedRoom | UpdateQuery | ToggleAccountListExpanded | SelectAccount;

export class RoomSelectState {
  mode: RoomSelectMode;
  maxNumberOfRooms: number;
  resultState: SearchBarResultState;
  searchQuery: string;
  selectedRooms: SelectRoomInfo[];
  selectedAccount: SessionId;
  /** True if the rooms of the selected account cannot be loaded. */
  hasRoomListError: boolean;
  otherAccounts: SessionId[];
  isAccountListExpanded: boolean;

  constructor(mode: RoomSelectMode, maxNumberOfRooms: number, resultState: SearchBarResultState, searchQuery: string,
    selectedRooms: SelectRoomInfo[], selectedAccount: SessionId, hasRoomListError: boolean, otherAccounts: SessionId[],
    isAccountListExpanded: boolean) {
    this.mode = mode;
    this.maxNumberOfRooms = maxNumberOfRooms;
    this.resultState = resultState;
    this.searchQuery = searchQuery;
    this.selectedRooms = selectedRooms;
    this.selectedAccount = selectedAccount;
    this.hasRoomListError = hasRoomListError;
    this.otherAccounts = otherAccounts;
    this.isAccountListExpanded = isAccountListExpanded;
  }

  get canSelectMoreRooms(): boolean {
    return this.selectedRooms.length < this.maxNumberOfRooms;
  }

  /** The account switch is only displayed when sharing, and if there are several accounts. */
  get showAccountSwitch(): boolean {
    return this.mode.kind === RoomSelectModeKind.Share && this.otherAccounts.length > 0;
  }
}

export class RoomSelectPresenter {
  private initialSessionId: SessionId;
  private mode: RoomSelectMode;
  private maxNumberOfRooms: number;
  private navigator: RoomSelectNavigator;
  private matrixClientProvider: MatrixClientProvider;
  private sessions: SessionData[] = [];
  private selectedSessionId: SessionId;
  private selectedRooms: SelectRoomInfo[] = [];
  private query: string = '';
  private isAccountListExpanded: boolean = false;
  // key(selectedSessionId, isSelectedSessionInvalid): the data source of the selected session
  private dataSourceKey: string | null = null;
  private dataSource: RoomSelectSearchDataSource | null = null;
  private client: MatrixClient | null = null;
  private hasClientError: boolean = false;
  private lastSessionToVerify: SessionId | null = null;

  constructor(initialSessionId: SessionId, mode: RoomSelectMode, maxNumberOfRooms: number, navigator: RoomSelectNavigator,
    matrixClientProvider: MatrixClientProvider, sessionStore: SessionStore) {
    this.initialSessionId = initialSessionId;
    this.mode = mode;
    this.maxNumberOfRooms = maxNumberOfRooms;
    this.navigator = navigator;
    this.matrixClientProvider = matrixClientProvider;
    this.selectedSessionId = initialSessionId;
    sessionStore.addSessionsListener((stored: SessionData[]) => {
      this.sessions = stored;
      this.refresh();
    });
  }

  /**
   * The selected session can have an invalid token, or be invalidated while this screen is displayed, for instance if it is
   * signed out from another device.
   */
  private get isSelectedSessionInvalid(): boolean {
    return !this.sessions.some((session: SessionData) => session.userId === this.selectedSessionId && session.isTokenValid);
  }

  private refresh(): void {
    const invalid = this.isSelectedSessionInvalid;
    if (invalid) {
      // The rooms of an invalid session cannot be used
      this.selectedRooms = [];
    }
    const key = `${this.selectedSessionId}|${invalid}`;
    if (key !== this.dataSourceKey) {
      this.dataSourceKey = key;
      this.dataSource = null;
      this.client = null;
      this.hasClientError = false;
      if (!invalid) {
        // Do not try to get the client of an invalid session: it cannot be restored.
        const cached = this.matrixClientProvider.getOrNull(this.selectedSessionId);
        let restored: MatrixClient | null = cached;
        if (restored === null) {
          const result = this.matrixClientProvider.getOrRestore(this.selectedSessionId);
          restored = result.client;
          this.hasClientError = result.client === null;
        }
        this.client = restored;
        if (restored !== null) {
          const dataSource = new RoomSelectSearchDataSource(restored, this.mode);
          dataSource.setSearchQuery(this.query);
          this.dataSource = dataSource;
          restored.sessionVerificationService.addListener((_status: SessionVerifiedStatus) => this.refreshVerification());
        }
      }
    }
    this.refreshVerification();
  }

  /** Content cannot be shared with a session which is not verified. The initial session is verified, since the FTUE is complete. */
  private refreshVerification(): void {
    const client = this.client;
    const isSessionNotVerified = this.mode.kind === RoomSelectModeKind.Share && this.selectedSessionId !== this.initialSessionId &&
      client !== null && client.sessionVerificationService.sessionVerifiedStatus() === SessionVerifiedStatus.NotVerified;
    const sessionToVerify = isSessionNotVerified ? this.selectedSessionId : null;
    if (sessionToVerify !== this.lastSessionToVerify) {
      this.lastSessionToVerify = sessionToVerify;
      if (sessionToVerify !== null) {
        this.navigator.navigateToSessionVerification(sessionToVerify);
      }
    }
  }

  get state(): RoomSelectState {
    const rooms = this.dataSource !== null ? this.dataSource.rooms : [];
    let resultState: SearchBarResultState;
    if (rooms.length > 0) {
      resultState = new SearchBarResultState(SearchBarResultType.Results, rooms);
    } else if (this.query.trim().length > 0) {
      resultState = new SearchBarResultState(SearchBarResultType.NoResultsFound);
    } else {
      resultState = new SearchBarResultState(SearchBarResultType.Initial);
    }
    const otherAccounts = this.sessions.map((session: SessionData) => session.userId)
      .filter((sessionId: SessionId) => sessionId !== this.selectedSessionId);
    return new RoomSelectState(this.mode, this.maxNumberOfRooms, resultState, this.query, this.selectedRooms.slice(),
      this.selectedSessionId, this.hasClientError || this.isSelectedSessionInvalid, otherAccounts, this.isAccountListExpanded);
  }

  handleEvent(event: RoomSelectEvent): void {
    if (event instanceof ToggleSelectedRoom) {
      const index = this.selectedRooms.findIndex((room: SelectRoomInfo) => room.roomId === event.roomId);
      if (index >= 0) {
        this.selectedRooms = this.selectedRooms.filter((_room: SelectRoomInfo, i: number) => i !== index);
      } else if (this.dataSource !== null) {
        const room = this.dataSource.rooms.find((candidate: SelectRoomInfo) => candidate.roomId === event.roomId);
        if (room !== undefined) {
          this.selectedRooms = this.selectedRooms.concat([room]);
        }
      }
    } else if (event instanceof UpdateQuery) {
      this.query = event.query;
      if (this.dataSource !== null) {
        this.dataSource.setSearchQuery(event.query);
      }
    } else if (event instanceof ToggleAccountListExpanded) {
      this.isAccountListExpanded = !this.isAccountListExpanded;
    } else if (event instanceof SelectAccount) {
      this.selectedSessionId = event.sessionId;
      // The selected rooms are specific to the session. The search query is kept, and applied to the rooms of the new session.
      this.selectedRooms = [];
      this.isAccountListExpanded = false;
      this.refresh();
    }
  }
}
