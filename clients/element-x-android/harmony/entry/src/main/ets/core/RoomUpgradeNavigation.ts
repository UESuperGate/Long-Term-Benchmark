/**
 * Version-gated Room Upgrade Navigation module (`11_room_upgrade_navigation`).
 */

export class RoomUpgradeNavigationStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    this.state = {
      roomId: given.currentRoomId || given.roomId || '',
      history: Array.isArray(given.history) ? [...given.history] : [],
      composerVisible: Boolean(given.composerEnabled),
      successorBannerVisible: false,
      navigationState: 'idle',
      effect: null as string | null,
      isTombstoned: false,
      preview: '',
      avatarMarkedTombstoned: false,
      predecessorRoom: null as Record<string, unknown> | null,
      predecessorBannerVisible: false,
      historyVisible: true,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Room upgrade tombstone/predecessor navigation is absent in baseline Element X');
    }
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.state.effect = null;

    switch (event.name) {
      case 'render_messages': {
        const hasSuccessor = Boolean(this.given.successorRoomId);
        this.state.composerVisible = !hasSuccessor;
        this.state.successorBannerVisible = hasSuccessor;
        break;
      }

      case 'open_successor_room': {
        this.state.effect = 'navigate_to_room';
        this.state.roomId = String(this.given.successorRoomId || '');
        this.state.navigationState = 'success';
        break;
      }

      case 'render_room_list_summary': {
        const hasSuccessor = Boolean(this.given.successorRoomId);
        this.state.isTombstoned = hasSuccessor;
        this.state.preview = hasSuccessor ? 'room_replaced' : String(this.given.lastMessage || '');
        this.state.avatarMarkedTombstoned = hasSuccessor;
        break;
      }

      case 'observe_timeline_room_info': {
        this.state.predecessorRoom = this.given.predecessor ? { ...this.given.predecessor } : null;
        break;
      }

      case 'render_room_beginning': {
        this.state.predecessorBannerVisible = Boolean(this.given.predecessorRoomId);
        this.state.historyVisible = true;
        break;
      }

      case 'open_predecessor_room': {
        this.state.effect = 'navigate_to_room';
        this.state.roomId = String(this.given.predecessor?.roomId || '');
        this.state.navigationState = 'success';
        break;
      }

      default:
        throw new Error(`Unsupported RoomUpgradeNavigation event: ${event.name}`);
    }

    return this.snapshot();
  }
}
