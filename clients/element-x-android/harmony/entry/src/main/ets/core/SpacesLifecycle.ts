/**
 * Version-gated Spaces Lifecycle module (`09_spaces_lifecycle`).
 */

export class SpacesLifecycleStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    const memberships: Record<string, string | null> = given.memberships ? { ...given.memberships } : {};
    if (Array.isArray(given.children)) {
      for (const ch of given.children) {
        if (ch && typeof ch === 'object' && ch.roomId) {
          memberships[ch.roomId] = ch.membership ?? null;
        }
      }
    }
    this.state = {
      surface: 'home',
      selectedSpaceId: given.selectedSpaceId ?? null,
      childrenState: 'idle',
      children: Array.isArray(given.children) ? [...given.children] : [],
      hasMoreToLoad: Boolean(given.hasMoreToLoad),
      paginationState: 'idle',
      memberships,
      joinActions: given.joinActions ? { ...given.joinActions } : {},
      attempts: {} as Record<string, number> | number,
      seenInvites: Array.isArray(given.seenInvites) ? [...given.seenInvites] : [],
      membership: null as string | null,
      visibleChildren: [] as string[],
      selectedRoomIds: Array.isArray(given.selectedRoomIds) ? [...given.selectedRoomIds] : [],
      disabledRoomIds: [] as string[],
      afterDeselectAll: [] as string[],
      afterSelectAll: [] as string[],
      lastAdminSelected: false,
      leaveState: given.leaveState || 'idle',
      firstState: '',
      finalState: '',
      selectionAfterFailure: [] as string[],
      effect: null as string | null,
      payload: null as unknown,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Spaces lifecycle is absent in baseline Element X');
    }
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.state.effect = null;
    this.state.payload = null;

    switch (event.name) {
      case 'open_space': {
        this.state.surface = 'space';
        this.state.selectedSpaceId = event.spaceId;
        this.state.childrenState = 'loading';
        break;
      }

      case 'load_more': {
        const page = Array.isArray(event.page) ? event.page : [];
        const existing = new Set(this.state.children);
        const merged = [...this.state.children];
        for (const id of page) {
          if (!existing.has(id)) {
            existing.add(id);
            merged.push(id);
          }
        }
        this.state.children = merged;
        this.state.hasMoreToLoad = false;
        this.state.paginationState = 'idle';
        break;
      }

      case 'join_child': {
        const roomId = String(event.roomId || '');
        this.state.effect = 'join_room';
        if (event.result === 'success') {
          this.state.memberships[roomId] = 'joined';
          this.state.joinActions[roomId] = 'cleared';
        } else {
          this.state.joinActions[roomId] = 'failure';
        }
        break;
      }

      case 'clear_failure_then_retry': {
        const roomId = String(event.roomId || '');
        this.state.attempts = { [roomId]: 2 };
        if (event.result === 'success') {
          this.state.joinActions[roomId] = 'cleared';
          this.state.memberships[roomId] = 'joined';
        }
        break;
      }

      case 'accept_invite': {
        this.state.effect = 'accept_invite';
        this.state.membership = 'joined';
        break;
      }

      case 'open_leave_space': {
        const children: Array<{ roomId: string; isDirect: boolean; isLastAdmin: boolean }> =
          this.given.children || [];
        const nonDm = children.filter(c => !c.isDirect);
        this.state.visibleChildren = nonDm.map(c => c.roomId);
        this.state.disabledRoomIds = nonDm.filter(c => c.isLastAdmin).map(c => c.roomId);
        this.state.selectedRoomIds = nonDm.filter(c => !c.isLastAdmin).map(c => c.roomId);
        break;
      }

      case 'deselect_all_select_all_toggle': {
        const eligible: string[] = Array.isArray(this.given.eligibleRoomIds) ? this.given.eligibleRoomIds : [];
        const lastAdmin: string[] = Array.isArray(this.given.lastAdminRoomIds) ? this.given.lastAdminRoomIds : [];
        // Step 1: deselect all
        this.state.selectedRoomIds = [];
        this.state.afterDeselectAll = [];
        // Step 2: select all eligible (never last-admin)
        this.state.selectedRoomIds = eligible.filter(id => !lastAdmin.includes(id));
        this.state.afterSelectAll = [...this.state.selectedRoomIds];
        // Step 3: toggle specified roomId
        const toggleId = String(event.roomId || '');
        if (!lastAdmin.includes(toggleId)) {
          if (this.state.selectedRoomIds.includes(toggleId)) {
            this.state.selectedRoomIds = this.state.selectedRoomIds.filter((id: string) => id !== toggleId);
          } else {
            this.state.selectedRoomIds = [...this.state.selectedRoomIds, toggleId];
          }
        }
        this.state.lastAdminSelected = this.state.selectedRoomIds.some((id: string) => lastAdmin.includes(id));
        break;
      }

      case 'leave_failure_then_retry': {
        this.state.firstState = 'failure';
        this.state.selectionAfterFailure = [...this.state.selectedRoomIds];
        this.state.finalState = event.secondResult === 'success' ? 'success' : 'failure';
        this.state.attempts = 2;
        break;
      }

      case 'confirm_leave': {
        this.state.effect = 'leave_space';
        this.state.payload = [...this.state.selectedRoomIds];
        this.state.leaveState = 'success';
        this.state.surface = 'home';
        break;
      }

      default:
        throw new Error(`Unsupported SpacesLifecycle event: ${event.name}`);
    }

    return this.snapshot();
  }
}
