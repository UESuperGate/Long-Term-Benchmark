/**
 * Version-gated Join Room By Address module (`14_join_room_by_address`).
 */

export class JoinRoomByAddressStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    this.state = {
      addressFlowVisible: given.addressFlowVisible !== undefined ? Boolean(given.addressFlowVisible) : false,
      address: String(given.address || ''),
      addressState: String(given.addressState || 'unknown'),
      internalAddressState: String(given.internalAddressState || given.addressState || 'unknown'),
      addressStateBefore300ms: 'unknown',
      resolveAfterMs: 300,
      validationRequested: Boolean(given.validationRequested),
      errorVisible: false,
      navigationCount: 0,
      dismissAddressFlow: false,
      openRoom: null as Record<string, unknown> | null,
      openRoomCount: 0,
      editingEnabled: true,
      retryByEditing: true,
      effect: null as string | null,
      alias: '',
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Join room by address is absent in baseline Element X');
    }
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.state.effect = null;

    switch (event.name) {
      case 'select_join_by_address': {
        this.state.addressFlowVisible = true;
        this.state.address = '';
        this.state.addressState = 'unknown';
        break;
      }

      case 'update_address': {
        this.state.address = String(event.value || '').trim();
        this.state.addressState = 'unknown';
        this.state.addressStateBefore300ms = 'unknown';
        this.state.resolveAfterMs = 300;
        break;
      }

      case 'debounce_elapsed': {
        if (this.state.address.startsWith('#') && this.state.address.includes(':')) {
          this.state.addressState = 'resolving';
          this.state.effect = 'resolve_room_alias';
          this.state.alias = this.state.address;
        }
        break;
      }

      case 'continue': {
        this.state.validationRequested = true;
        if (this.state.internalAddressState === 'invalid') {
          this.state.addressState = 'invalid';
          this.state.errorVisible = true;
          this.state.navigationCount = 0;
        } else if (this.state.addressState === 'room_found') {
          this.state.dismissAddressFlow = true;
          this.state.navigationCount += 1;
          this.state.openRoomCount += 1;
          this.state.openRoom = {
            roomIdOrAlias: this.given.roomId,
            serverNames: [...(this.given.servers || [])],
          };
        }
        break;
      }

      case 'continue_then_resolution_succeeds': {
        this.state.validationRequested = true;
        this.state.addressState = 'room_found';
        this.state.dismissAddressFlow = true;
        this.state.navigationCount = 1;
        this.state.openRoomCount = 1;
        this.state.openRoom = {
          roomIdOrAlias: event.roomId,
          serverNames: [...(Array.isArray(event.servers) ? event.servers : [])],
        };
        break;
      }

      case 'resolve_returns_empty_or_error':
      case 'resolve_timeout': {
        this.state.addressState = 'room_not_found';
        this.state.errorVisible = true;
        this.state.navigationCount = 0;
        this.state.editingEnabled = true;
        this.state.retryByEditing = true;
        break;
      }

      case 'dismiss': {
        this.state.addressFlowVisible = false;
        this.state.openRoomCount = 0;
        break;
      }

      default:
        throw new Error(`Unsupported JoinRoomByAddress event: ${event.name}`);
    }

    return this.snapshot();
  }
}
