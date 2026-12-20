/**
 * Version-gated Paged Media Viewer module (`09_paged_media_viewer`).
 * Baseline v8.31.2 lacks the paged anchoring / deferred scroll / monotonic mediaReady / drag-dismiss state machine;
 * final v8.34.0 implements all transitions cleanly.
 */

export interface PagedViewerEffect {
  name: string;
  [key: string]: unknown;
}

export class PagedMediaViewerStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;
  private effects: PagedViewerEffect[] = [];

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    const pageIds = Array.isArray(given.page) ? given.page.map((p: any) => p.id) : [];
    const items = given.initialItem
      ? [given.initialItem.id]
      : pageIds;
    const pos = Number(given.position || 0);
    this.state = {
      startingAttachmentId: given.startingAttachmentId,
      items,
      position: pos,
      currentAttachmentId: items[pos] ?? given.startingAttachmentId ?? null,
      scrollRequest: given.scrollRequest ? { ...given.scrollRequest } : null,
      pendingPage: [] as number[],
      pagedDataApplied: given.pagedDataApplied !== undefined ? Boolean(given.pagedDataApplied) : pageIds.length > 0,
      pagingControllerRequests: 0,
      pagingControllerPosition: pos,
      finished: false,
      action: null,
      dataSourceGeneration: 1,
      mediaReady: Boolean(given.mediaReady),
      isReturningToSharedElement: false,
      checkpoint: null,
      after: null,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Paged media viewer state machine is absent in v8.31.2 baseline');
    }
  }

  private snapshot(): Record<string, any> {
    return {
      ...JSON.parse(JSON.stringify(this.state)),
      effects: this.effects.map(e => ({ ...e })),
    };
  }

  private applyPageIds(pageIds: number[]): void {
    const startId = Number(this.given.startingAttachmentId);
    const idx = pageIds.indexOf(startId);
    this.effects.push({ name: 'findDisplayIndex', attachmentId: startId, count: 1 });
    this.state.items = [...pageIds];
    this.state.pagedDataApplied = true;
    if (idx >= 0) {
      this.state.position = idx;
      this.state.currentAttachmentId = pageIds[idx];
      this.state.scrollRequest = { position: idx, animated: false };
    } else {
      this.state.position = 0;
      this.state.currentAttachmentId = pageIds[0] ?? startId;
      this.state.scrollRequest = null;
    }
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.effects = [];
    this.state.action = null;

    switch (event.name) {
      case 'applyPagedData': {
        const pageIds = (this.given.page || []).map((p: any) => p.id);
        this.applyPageIds(pageIds);
        break;
      }

      case 'applyPagedDataThenPagerIdle': {
        const pageIds = (this.given.page || []).map((p: any) => p.id);
        if (this.given.pagerScrollInProgress) {
          this.state.pendingPage = [...pageIds];
          this.state.checkpoint = {
            items: [...this.state.items],
            pendingPage: [...this.state.pendingPage],
          };
        }
        const pending = [...this.state.pendingPage];
        const startId = Number(this.given.startingAttachmentId);
        const idx = pending.indexOf(startId);
        this.state.items = pending;
        this.state.position = idx >= 0 ? idx : 0;
        this.state.currentAttachmentId = this.state.items[this.state.position];
        this.state.pendingPage = [];
        this.state.after = {
          items: [...this.state.items],
          position: this.state.position,
          pendingPage: [],
        };
        this.effects.push({ name: 'applyPendingPagedData', count: 1 });
        break;
      }

      case 'pageScrolledAndSettled': {
        // Ignore preload callbacks before first paged emission
        break;
      }

      case 'railItemClicked': {
        const targetId = Number(event.attachmentId);
        const idx = this.state.items.indexOf(targetId);
        if (idx >= 0) {
          this.state.position = idx;
          this.state.currentAttachmentId = targetId;
          this.state.scrollRequest = { position: idx, animated: true };
          this.effects.push({ name: 'railSelectionChanged', attachmentId: targetId, count: 1 });
        }
        break;
      }

      case 'pageSettled': {
        const pos = Number(event.position);
        this.state.position = pos;
        this.state.currentAttachmentId = this.state.items[pos] ?? this.state.currentAttachmentId;
        this.state.scrollRequest = null;
        this.state.pagingControllerPosition = pos;
        this.effects.push({ name: 'pagingControllerOnSettled', position: pos, count: 1 });
        break;
      }

      case 'dataInvalidated': {
        const repo = this.given.repository || {};
        const curId = this.state.currentAttachmentId;
        this.effects.push({ name: 'attachmentExists', attachmentId: curId, count: 1 });
        if (!repo.currentExists) {
          this.state.finished = true;
          this.state.action = { name: 'finish' };
        } else {
          this.state.finished = false;
          this.state.dataSourceGeneration += 1;
          this.effects.push({ name: 'rebuildPagedData', count: 1 });
        }
        break;
      }

      case 'mediaReadyThenApplyPagedData': {
        this.state.mediaReady = true;
        const pageIds = (this.given.laterPage || []).map((p: any) => p.id);
        const startId = Number(this.given.startingAttachmentId);
        const idx = pageIds.indexOf(startId);
        this.state.items = [...pageIds];
        this.state.position = idx >= 0 ? idx : 0;
        this.state.currentAttachmentId = this.state.items[this.state.position];
        this.effects.push({ name: 'applyPagedData', count: 1 });
        break;
      }

      case 'dragDismissed': {
        const toShared = Boolean(event.toSharedElement);
        this.state.finished = true;
        this.state.isReturningToSharedElement = toShared;
        this.state.action = {
          name: toShared ? 'finish_after_transition' : 'finish_after_drag_dismiss',
        };
        this.effects.push({ name: 'completeDragDismiss', toSharedElement: toShared, count: 1 });
        break;
      }

      default:
        throw new Error(`Unsupported PagedMediaViewer event: ${event.name}`);
    }

    return this.snapshot();
  }
}
