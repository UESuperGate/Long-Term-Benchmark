/**
 * Version-gated Media Keyboard module (`01_media_keyboard`).
 * Baseline has legacy tab/GIF/sticker behavior; final enforces product tab ordering,
 * preference preservation across restrictions, GIF pagination isolation, and 2-step sticker confirmation.
 */

export interface MediaKeyboardEffect {
  name: string;
  [key: string]: unknown;
}

export interface StickerRef {
  packId: string;
  packKey?: string;
  stickerId: number;
}

export interface MediaKeyboardState {
  initialized: boolean;
  availableTabs: string[];
  selectedTab: string | null;
  preferredTab: string | null;
  searchActive: boolean;
  searchQuery: string;
  gifs: string[];
  isLoading: boolean;
  isLoadingMore: boolean;
  hasMore: boolean;
  loadFailed: boolean;
  confirmation: { packId: string; packKey?: string; stickerId: number } | null;
  effects: MediaKeyboardEffect[];
}

const PRODUCT_TAB_ORDER = ['EMOJI', 'STICKER', 'GIF'];

export function sortTabsInProductOrder(tabs: string[]): string[] {
  const rank = (t: string) => {
    const idx = PRODUCT_TAB_ORDER.indexOf(t);
    return idx >= 0 ? idx : PRODUCT_TAB_ORDER.length;
  };
  return [...tabs].sort((a, b) => rank(a) - rank(b));
}

export class MediaKeyboardStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: MediaKeyboardState;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    const offered = given.offeredTabs || given.availableTabs || [];
    const restricted = given.restrictedTo || null;
    const initialAvail = restricted
      ? sortTabsInProductOrder(offered.filter((t: string) => restricted.includes(t)))
      : sortTabsInProductOrder(offered);
    this.state = {
      initialized: Boolean(given.initialized),
      availableTabs: initialAvail,
      selectedTab: given.selectedTab ?? given.initialTab ?? (initialAvail[0] || null),
      preferredTab: given.preferredTab ?? given.selectedTab ?? null,
      searchActive: Boolean(given.searchActive),
      searchQuery: String(given.searchQuery || ''),
      gifs: Array.isArray(given.gifs) ? [...given.gifs] : [],
      isLoading: Boolean(given.isLoading),
      isLoadingMore: Boolean(given.isLoadingMore),
      hasMore: given.hasMore !== undefined ? Boolean(given.hasMore) : false,
      loadFailed: Boolean(given.loadFailed),
      confirmation: given.confirmation ? { ...given.confirmation } : null,
      effects: [],
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Media keyboard modern state machine requires final release semantics');
    }
  }

  private snapshot(): MediaKeyboardState {
    return {
      ...this.state,
      availableTabs: [...this.state.availableTabs],
      gifs: [...this.state.gifs],
      confirmation: this.state.confirmation ? { ...this.state.confirmation } : null,
      effects: this.state.effects.map(e => ({ ...e })),
    };
  }

  dispatch(event: { name: string; [key: string]: unknown }): MediaKeyboardState {
    this.assertFinal();
    this.state.effects = [];

    switch (event.name) {
      case 'initialize': {
        const repoTabs = Array.isArray(this.given.repositoryTabs) ? this.given.repositoryTabs : [];
        const ordered = sortTabsInProductOrder(repoTabs);
        this.state.initialized = true;
        this.state.availableTabs = ordered;
        const initTab = this.given.initialTab;
        this.state.selectedTab = initTab && ordered.includes(initTab) ? initTab : (ordered[0] || null);
        this.state.preferredTab = this.state.selectedTab;
        this.state.effects.push({ name: 'getAvailableTabs', count: 1 });
        break;
      }

      case 'restrictTabs': {
        const offered: string[] = Array.isArray(this.given.offeredTabs)
          ? this.given.offeredTabs
          : this.state.availableTabs;
        const tabs = event.tabs as string[] | null;
        const nextTabs =
          tabs === null
            ? sortTabsInProductOrder(offered)
            : sortTabsInProductOrder(offered.filter(t => tabs.includes(t)));
        this.state.availableTabs = nextTabs;
        if (this.state.preferredTab && nextTabs.includes(this.state.preferredTab)) {
          this.state.selectedTab = this.state.preferredTab;
        } else {
          this.state.selectedTab = nextTabs[0] || null;
        }
        break;
      }

      case 'selectTab': {
        const tab = String(event.tab || '');
        if (this.state.availableTabs.includes(tab)) {
          this.state.selectedTab = tab;
          this.state.preferredTab = tab;
          this.state.searchQuery = '';
        }
        break;
      }

      case 'loadFirstPage':
      case 'retry': {
        const repo = this.given.repositoryFirstPage || {};
        this.state.effects.push({ name: 'getGifs', query: this.state.searchQuery, offset: 0, limit: 20 });
        if (repo.result === 'success') {
          this.state.gifs = Array.isArray(repo.gifIds) ? [...repo.gifIds] : [];
          this.state.isLoading = false;
          this.state.isLoadingMore = false;
          this.state.hasMore = Boolean(repo.hasMore);
          this.state.loadFailed = false;
        } else {
          this.state.gifs = [];
          this.state.isLoading = false;
          this.state.isLoadingMore = false;
          this.state.hasMore = false;
          this.state.loadFailed = true;
        }
        break;
      }

      case 'loadMore': {
        const offset = this.state.gifs.length;
        const repo = this.given.repositoryNextPage || {};
        this.state.effects.push({ name: 'getGifs', query: this.state.searchQuery, offset, limit: 20 });
        if (repo.result === 'success') {
          const nextIds = Array.isArray(repo.gifIds) ? repo.gifIds : [];
          this.state.gifs = [...this.state.gifs, ...nextIds];
          this.state.isLoadingMore = false;
          this.state.hasMore = Boolean(repo.hasMore);
          this.state.loadFailed = false;
        } else {
          this.state.isLoadingMore = false;
          this.state.hasMore = false;
          this.state.loadFailed = false;
        }
        break;
      }

      case 'tapSticker': {
        const st: StickerRef = this.given.sticker;
        const wasNull = this.state.confirmation === null;
        this.state.confirmation = { packId: st.packId, stickerId: st.stickerId };
        if (wasNull) {
          this.state.effects.push({ name: 'confirmationVisibility', value: true });
        }
        break;
      }

      case 'cancelStickerConfirmation': {
        this.state.confirmation = null;
        this.state.effects.push({ name: 'confirmationVisibility', value: false });
        break;
      }

      case 'confirmStickerSend': {
        const pending = this.state.confirmation;
        this.state.confirmation = null;
        this.state.effects.push({ name: 'confirmationVisibility', value: false });
        if (pending) {
          this.state.effects.push({ name: 'onSend', stickerId: pending.stickerId, count: 1 });
        }
        break;
      }

      default:
        throw new Error(`Unsupported MediaKeyboard event: ${event.name}`);
    }

    return this.snapshot();
  }
}
