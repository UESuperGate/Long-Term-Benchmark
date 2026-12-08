/*
 * Page owner of the home screen global search: the production entry point that wires the global search
 * presenter to the session leaves, renders its state for pages/Index, and is the public observation
 * surface described in the integration contract.
 */
import { common } from '@kit.AbilityKit';
import { AsyncData, AsyncStatus } from '../core/Platform';
import { RoomId, RoomInfo } from '../matrix/MatrixApi';
import {
  ClearQuery, GlobalSearchPresenter, GlobalSearchResults, GlobalSearchResultsType, GlobalSearchTarget, MessageSearchListItem,
  ToggleSearchVisibility, UpdateQuery, UpdateTarget
} from '../search/GlobalSearchPresenter';
import { EffectLog, FixtureFeatureFlagService, FixtureMatrixClient, FixturePoller, FixtureSessionFiles } from './sdk/FixtureSdk';

/** Navigation requests leaving the search screen, handled by the home flow. */
export interface HomeNavigator {
  navigateToRoom(roomId: RoomId): void;
}

class LoggingHomeNavigator implements HomeNavigator {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  navigateToRoom(roomId: RoomId): void {
    const row: Record<string, Object> = { 'name': 'navigateToRoom', 'roomId': roomId };
    this.log.emit(row);
  }
}

function text(event: Record<string, Object>, key: string): string {
  const value = event[key];
  if (typeof value !== 'string') {
    throw new Error(`event field ${key} is missing`);
  }
  return value;
}

export class GlobalSearchOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private poller: FixturePoller = new FixturePoller();
  private navigator: HomeNavigator;
  private client: FixtureMatrixClient | null = null;
  private presenter: GlobalSearchPresenter | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
    this.navigator = new LoggingHomeNavigator(this.log);
  }

  private get sessionDirectory(): string {
    return `${this.context.filesDir}/session`;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('GlobalSearchOwner.mount');
    const paths = FixtureSessionFiles.prepare(this.sessionDirectory, given);
    const client = new FixtureMatrixClient(given, this.log, paths);
    this.client = client;
    const flags = given['featureFlags'];
    this.presenter = new GlobalSearchPresenter(client,
      new FixtureFeatureFlagService(flags !== undefined ? flags as Record<string, Object> : undefined));
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = text(event, 'name');
    this.trace.push(`GlobalSearchOwner.${name}`);
    const presenter = this.requirePresenter();
    switch (name) {
      case 'toggleSearchVisibility':
        presenter.handleEvent(new ToggleSearchVisibility());
        break;
      case 'typeQuery':
        presenter.handleEvent(new UpdateQuery(text(event, 'query')));
        break;
      case 'clearQuery':
        presenter.handleEvent(new ClearQuery());
        break;
      case 'selectTarget':
        presenter.handleEvent(new UpdateTarget(text(event, 'target') as GlobalSearchTarget));
        break;
      case 'openRoomResult':
        // A tap on a room of the search results.
        this.navigator.navigateToRoom(text(event, 'roomId'));
        break;
      case 'sdkBackfillFinished':
        if (this.client !== null) {
          this.client.finishBackfills();
        }
        this.poller.advance();
        break;
      default:
        throw new Error(`Unsupported search screen event: ${name}`);
    }
  }

  snapshot(): Record<string, Object | null> {
    const state = this.requirePresenter().state;
    const result: Record<string, Object | null> = {
      'isEnabled': state.isEnabled,
      'isSearchActive': state.isSearchActive,
      'query': state.query,
      'target': state.currentTarget as string,
      'results': this.resultsJson(state.results),
      'persistedHistory': FixtureSessionFiles.readSearchHistory(this.sessionDirectory)
    };
    return result;
  }

  effects(): Record<string, Object>[] {
    return JSON.parse(JSON.stringify(this.log.rows)) as Record<string, Object>[];
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }

  private resultsJson(results: AsyncData<GlobalSearchResults>): Record<string, Object> {
    const json: Record<string, Object> = { 'status': results.status as string };
    if (results.status === AsyncStatus.Success && results.data !== null) {
      json['type'] = results.data.type as string;
      if (results.data.type === GlobalSearchResultsType.Rooms) {
        json['roomIds'] = results.data.rooms.map((room: RoomInfo) => room.id);
        json['roomItems'] = results.data.rooms.map((room: RoomInfo) => {
          const item: Record<string, Object> = { 'roomId': room.id, 'name': room.name };
          return item;
        });
      } else {
        json['eventIds'] = results.data.messages.map((message: MessageSearchListItem) => message.eventId);
        json['messageItems'] = results.data.messages.map((message: MessageSearchListItem) => {
          const item: Record<string, Object> = {
            'roomId': message.roomId,
            'eventId': message.eventId,
            'body': message.body,
            'roomName': message.roomInfo.name
          };
          return item;
        });
      }
    }
    return json;
  }

  private requirePresenter(): GlobalSearchPresenter {
    if (this.presenter === null) {
      throw new Error('the search screen is not mounted');
    }
    return this.presenter;
  }
}
