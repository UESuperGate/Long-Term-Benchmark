/**
 * Version-gated Sticker Management module (`02_sticker_management`).
 * Handles pack install lifecycle, linger settling, drag-and-drop swap persistence,
 * multi-selection mode, and two-step batch uninstall with linked-device propagation.
 */

export interface StickerManagementEffect {
  name: string;
  [key: string]: unknown;
}

export interface StickerManagementState {
  installedPackIds: string[];
  selectedPackIds: string[];
  availablePackIds: string[];
  multiSelectEnabled: boolean;
  downloadStatus: string | null;
  confirmation: Record<string, unknown> | null;
  prompt: { numItemsToDelete: number } | null;
  orderedStates: string[];
  effects: StickerManagementEffect[];
}

export class StickerManagementStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: StickerManagementState;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    this.state = {
      installedPackIds: Array.isArray(given.installedPackIds) ? [...given.installedPackIds] : [],
      selectedPackIds: Array.isArray(given.selectedPackIds) ? [...given.selectedPackIds] : [],
      availablePackIds: Array.isArray(given.availablePackIds) ? [...given.availablePackIds] : [],
      multiSelectEnabled: Boolean(given.multiSelectEnabled),
      downloadStatus: given.downloadStatus ?? null,
      confirmation: given.confirmation ? { ...given.confirmation } : null,
      prompt: given.prompt ? { ...given.prompt } : null,
      orderedStates: [],
      effects: [],
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Sticker management state machine requires final release semantics');
    }
  }

  private swapIndices(fromIdx: number, toIdx: number): void {
    const arr = [...this.state.installedPackIds];
    if (fromIdx >= 0 && fromIdx < arr.length && toIdx >= 0 && toIdx < arr.length) {
      const tmp = arr[fromIdx];
      arr[fromIdx] = arr[toIdx];
      arr[toIdx] = tmp;
    }
    this.state.installedPackIds = arr;
  }

  private snapshot(): StickerManagementState {
    return {
      ...this.state,
      installedPackIds: [...this.state.installedPackIds],
      selectedPackIds: [...this.state.selectedPackIds],
      availablePackIds: [...this.state.availablePackIds],
      confirmation: this.state.confirmation ? { ...this.state.confirmation } : null,
      prompt: this.state.prompt ? { ...this.state.prompt } : null,
      orderedStates: [...this.state.orderedStates],
      effects: this.state.effects.map(e => ({ ...e })),
    };
  }

  dispatch(event: { name: string; [key: string]: unknown }): StickerManagementState {
    this.assertFinal();
    this.state.effects = [];

    switch (event.name) {
      case 'setMultiSelectEnabled': {
        const enabled = Boolean(event.enabled);
        this.state.multiSelectEnabled = enabled;
        if (!enabled) {
          this.state.selectedPackIds = [];
        }
        break;
      }

      case 'installPack': {
        const pack = this.given.availablePack;
        this.state.orderedStates = ['IN_PROGRESS', 'DOWNLOADED'];
        this.state.effects.push({
          name: 'installStickerPack',
          packId: pack.id,
          notify: true,
          count: 1,
        });
        if (this.given.linkedDevices) {
          this.state.effects.push({
            name: 'enqueueLinkedOperation',
            packId: pack.id,
            operation: 'INSTALL',
            count: 1,
          });
        }
        this.state.downloadStatus = 'DOWNLOADED';
        this.state.confirmation = {
          type: 'INSTALLED',
          title: pack.title,
        };
        break;
      }

      case 'installationLingerElapsed': {
        const packId = String(event.packId || '');
        this.state.downloadStatus = null;
        this.state.availablePackIds = this.state.availablePackIds.filter(id => id !== packId);
        this.state.effects.push({
          name: 'clearTransientDownloadStatus',
          packId,
          count: 1,
        });
        break;
      }

      case 'movePack': {
        this.swapIndices(Number(event.fromIndex), Number(event.toIndex));
        break;
      }

      case 'completeDrag': {
        this.swapIndices(Number(event.fromIndex), Number(event.toIndex));
        this.state.effects.push({
          name: 'setStickerPacksOrder',
          packIds: [...this.state.installedPackIds],
          count: 1,
        });
        break;
      }

      case 'toggleSelection': {
        const packId = String(event.packId || '');
        if (this.state.selectedPackIds.includes(packId)) {
          this.state.selectedPackIds = this.state.selectedPackIds.filter(id => id !== packId);
        } else {
          this.state.selectedPackIds = [...this.state.selectedPackIds, packId];
        }
        this.state.multiSelectEnabled = this.state.selectedPackIds.length > 0;
        break;
      }

      case 'toggleSelectAll': {
        this.state.selectedPackIds = [...this.state.installedPackIds];
        this.state.multiSelectEnabled = true;
        break;
      }

      case 'requestUninstall': {
        const packIds = Array.isArray(event.packIds) ? event.packIds.map(String) : [];
        this.state.prompt = { numItemsToDelete: packIds.length };
        break;
      }

      case 'cancelUninstall': {
        this.state.prompt = null;
        break;
      }

      case 'confirmUninstall': {
        const packIds = Array.isArray(event.packIds) ? event.packIds.map(String) : [];
        this.state.prompt = null;
        this.state.selectedPackIds = this.state.selectedPackIds.filter(id => !packIds.includes(id));
        this.state.installedPackIds = this.state.installedPackIds.filter(id => !packIds.includes(id));
        this.state.confirmation = {
          type: 'UNINSTALLED_MULTIPLE',
          count: packIds.length,
        };
        this.state.effects.push({
          name: 'uninstallStickerPacks',
          packIds: [...packIds],
          count: 1,
        });
        if (this.given.linkedDevices) {
          for (const id of packIds) {
            this.state.effects.push({
              name: 'enqueueLinkedOperation',
              packId: id,
              operation: 'REMOVE',
              count: 1,
            });
          }
        }
        break;
      }

      default:
        throw new Error(`Unsupported StickerManagement event: ${event.name}`);
    }

    return this.snapshot();
  }
}
