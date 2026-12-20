/**
 * Version-gated Media Editor per-video audio removal module (`03_media_editor`).
 * Baseline lacks `videoMuted` / `ToggleVideoMuted` / `setSkipAudio` support;
 * final implements full per-video mute state isolation, persistence, and transcode routing.
 */

export interface MediaEditorEffect {
  name: string;
  [key: string]: unknown;
}

export class MediaEditorStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;
  private effects: MediaEditorEffect[] = [];

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    const saved = given.savedFlowState;
    const baseState = saved ? JSON.parse(JSON.stringify(saved)) : JSON.parse(JSON.stringify(given));
    this.state = {
      selectedItemIds: Array.isArray(baseState.selectedItemIds) ? [...baseState.selectedItemIds] : [],
      focusedItemId: baseState.focusedItemId ?? null,
      editorStateByItem: baseState.editorStateByItem ? { ...baseState.editorStateByItem } : {},
      focusedEditorState: baseState.focusedItemId && baseState.editorStateByItem
        ? baseState.editorStateByItem[baseState.focusedItemId] || null
        : null,
      screen: baseState.screen || '',
      muteControlByItem: {},
      transformProperties: baseState.media?.transformProperties ?? null,
      videoMuted: false,
      videoEdited: false,
      videoTrim: false,
      sentMediaQuality: 0,
      output: null,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Per-video audio removal is absent in Signal base media editor');
    }
  }

  private snapshot(): Record<string, any> {
    return {
      ...JSON.parse(JSON.stringify(this.state)),
      effects: this.effects.map(e => ({ ...e })),
    };
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.effects = [];

    switch (event.name) {
      case 'renderEditorThenFocusEachItem': {
        const available = Boolean(this.given.audioRemovalAvailable);
        const items: Array<{ id: string; kind: string; isVideoGif: boolean }> = this.given.items || [];
        const map: Record<string, boolean> = {};
        for (const item of items) {
          map[item.id] = available && item.kind === 'video' && !item.isVideoGif;
        }
        this.state.muteControlByItem = map;
        break;
      }

      case 'toggleVideoMuted': {
        const focusedId = this.state.focusedItemId;
        const current = this.state.editorStateByItem[focusedId];
        if (current) {
          const nextMuted = !Boolean(current.isMuted);
          this.state.editorStateByItem[focusedId] = { ...current, isMuted: nextMuted };
          this.state.focusedEditorState = { ...this.state.editorStateByItem[focusedId] };
          this.effects.push({ name: 'cancelPreUpload', itemId: focusedId, count: 1 });
          if (nextMuted) {
            this.effects.push({ name: 'showMutedFeedback', count: 1 });
          }
        }
        break;
      }

      case 'setFocusedItem': {
        const itemId = String(event.itemId || '');
        this.state.focusedItemId = itemId;
        this.state.focusedEditorState = this.state.editorStateByItem[itemId] || null;
        break;
      }

      case 'reorderSelectedMedia': {
        const fromIdx = Number(event.fromIndex);
        const toIdx = Number(event.toIndex);
        const ids = [...this.state.selectedItemIds];
        if (fromIdx >= 0 && fromIdx < ids.length && toIdx >= 0 && toIdx < ids.length) {
          const [moved] = ids.splice(fromIdx, 1);
          ids.splice(toIdx, 0, moved);
        }
        this.state.selectedItemIds = ids;
        this.effects.push({ name: 'updatePreUploadDisplayOrder', itemIds: [...ids], count: 1 });
        break;
      }

      case 'recreateMediaSendFlow': {
        const saved = this.given.savedFlowState || {};
        this.state.selectedItemIds = [...(saved.selectedItemIds || [])];
        this.state.focusedItemId = saved.focusedItemId ?? null;
        this.state.editorStateByItem = JSON.parse(JSON.stringify(saved.editorStateByItem || {}));
        this.state.focusedEditorState = this.state.focusedItemId
          ? this.state.editorStateByItem[this.state.focusedItemId] || null
          : null;
        break;
      }

      case 'requestCloseThenCancelDiscard': {
        this.effects.push({ name: 'showDiscardConfirmation', count: 1 });
        break;
      }

      case 'restoreStoredTransform': {
        const stored = this.given.storedTransformJson || {};
        const videoMuted = Boolean(stored.videoMuted);
        const videoTrim = Boolean(stored.videoTrim);
        this.state.videoMuted = videoMuted;
        this.state.videoTrim = videoTrim;
        this.state.videoEdited = Boolean(stored.videoEdited) || videoMuted || videoTrim;
        this.state.sentMediaQuality = Number(stored.sentMediaQuality || 0);
        break;
      }

      case 'prepareEditedVideoForSend': {
        const media = this.given.media || {};
        const es = this.given.editorState || {};
        const trimEdited = Boolean(es.isDurationEdited);
        const muted = Boolean(es.isMuted);
        this.state.transformProperties = {
          videoTrim: trimEdited,
          videoTrimStartTimeUs: trimEdited ? Number(es.startTimeUs || 0) : 0,
          videoTrimEndTimeUs: trimEdited ? Number(es.endTimeUs || 0) : 0,
          videoMuted: muted,
          videoEdited: trimEdited || muted,
        };
        this.effects.push({ name: 'applyVideoTransform', itemId: media.id, count: 1 });
        break;
      }

      case 'transcodePreparedVideo': {
        const pv = this.given.preparedVideo || {};
        const props = pv.transformProperties || {};
        const skipAudio = Boolean(props.videoMuted);
        this.state.output = {
          videoTrack: Boolean(pv.videoTrack),
          audioTrack: Boolean(pv.audioTrack) && !skipAudio,
        };
        this.effects.push({ name: 'setSkipAudio', value: skipAudio, count: 1 });
        this.effects.push({ name: 'convertVideo', count: 1 });
        break;
      }

      default:
        throw new Error(`Unsupported MediaEditor event: ${event.name}`);
    }

    return this.snapshot();
  }
}
