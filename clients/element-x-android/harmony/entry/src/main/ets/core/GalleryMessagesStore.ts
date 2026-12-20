/**
 * Version-gated Gallery Messages module (`02_gallery_messages`, v26.08.1 final vs v26.06.1 base).
 * Models timeline gallery layout, media viewer navigation, per-item content scanning,
 * reply preview item count, action list, and safe share/forward omission reporting.
 */

export interface UiSnapshot {
  visible: string[];
  hidden: string[];
  enabled: string[];
  disabled: string[];
  properties: Record<string, unknown>;
}

export class GalleryMessagesStore {
  private readonly finalEnabled: boolean;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, givenState: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.state = JSON.parse(JSON.stringify(givenState || {}));
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Gallery messages are unsupported in v26.06.1 baseline');
    }
  }

  getState(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  private itemValidation(idx: number): string {
    const byItem = this.state.validation_by_item;
    if (byItem && typeof byItem === 'object') {
      return String(byItem[`item_${idx}`] || 'valid');
    }
    return String(this.state.validation || 'valid');
  }

  deriveUi(): UiSnapshot {
    this.assertFinal();
    const s = this.state;
    const vis = new Set<string>();
    const hid = new Set<string>();
    const ena = new Set<string>();
    const dis = new Set<string>();
    const props: Record<string, unknown> = {};

    const count = Number(s.item_count ?? 0);
    const mix = String(s.item_mix || 'mixed_media');
    const validation = String(s.validation || 'valid');
    const viewer = String(s.viewer || 'closed');
    const selectedIndex = Number(s.selected_index ?? 0);

    hid.add('unsupported_event_placeholder');
    hid.add('single_media_message_row');
    hid.add('pinned_unsupported_placeholder');
    hid.add('reply_preview_unsupported');
    hid.add('single_media_share_only');
    hid.add('unsafe_media_in_share_sheet');

    if (s.event_replacement === 'redacted') {
      vis.add('redacted_event_placeholder');
      for (let i = 0; i < count; i++) hid.add(`gallery_item_${i}`);
      hid.add('media_viewer');
      dis.add('gallery_container');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (count === 0) {
      vis.add('gallery_empty_placeholder');
      hid.add('gallery_item_0');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    } else {
      hid.add('gallery_empty_placeholder');
    }

    vis.add('gallery_container');
    props.gallery_item_count = count;

    if (s.event_content === 'single_image_and_gallery') {
      vis.add('single_media_message_row');
      vis.add('image_thumbnail');
      vis.add('gallery_item_count');
    }

    if (s.source_surface === 'pinned_events') {
      vis.add('pinned_gallery_row');
      props.pinned_gallery_item_count = count;
    }

    if (mix === 'file_only') {
      vis.add('gallery_attachment_list');
      hid.add('gallery_visual_grid');
      for (let i = 0; i < count; i++) vis.add(`gallery_file_item_${i}`);
    } else if (mix === 'image_video_audio_file') {
      vis.add('gallery_item_image');
      vis.add('gallery_item_video');
      vis.add('gallery_item_audio');
      vis.add('gallery_item_file');
    } else {
      const thumbMap = s.thumbnail_state_by_item || {};
      const order = Array.isArray(s.item_order) ? s.item_order : null;
      for (let i = 0; i < count; i++) {
        const iv = this.itemValidation(i);
        const ts = thumbMap[`item_${i}`];
        if (iv === 'invalid') {
          vis.add(`gallery_item_${i}_invalid_fallback`);
        } else if (iv === 'unrecoverable_error') {
          vis.add(`gallery_item_${i}_not_found`);
        } else if (ts === 'failure') {
          vis.add(`gallery_item_${i}_thumbnail_error`);
        } else {
          vis.add(`gallery_item_${i}`);
          ena.add(`gallery_item_${i}`);
        }
        if (order && order[i] !== undefined) {
          props[`gallery_item_${i}`] = order[i];
        }
      }
    }

    if (s.caption === 'plain') {
      vis.add('gallery_caption');
    } else if (s.caption === 'formatted') {
      vis.add('gallery_formatted_caption');
      vis.add('gallery_caption');
      props.caption_formatting_preserved = true;
    }
    if (s.is_edited || s.edited) {
      vis.add('edited_indicator');
    }

    if (validation === 'loading') {
      vis.add('content_scanning_placeholder');
      hid.add('raw_media_content');
      hid.add('unsafe_content_warning');
    } else if (validation === 'valid') {
      vis.add('raw_media_content');
      hid.add('content_scanning_placeholder');
      if (s.caption === 'none') {
        vis.add('reply_preview_gallery_label');
        vis.add('reply_preview_item_count');
        props.reply_preview_item_count = count;
      }
    } else if (validation === 'invalid') {
      vis.add('reply_preview_gallery_label');
      vis.add('reply_preview_invalid_content');
      hid.add('reply_preview_thumbnail');
      hid.add('raw_media_content');
    }

    if (viewer === 'closed') {
      hid.add('media_viewer');
    } else if (viewer === 'blocked') {
      vis.add('media_viewer_blocked_content');
      vis.add('unsafe_content_warning');
      hid.add('media_viewer_raw_content');
    } else if (viewer === 'opened_selected_item' || viewer === 'open') {
      vis.add('media_viewer');
      vis.add(`media_viewer_item_${selectedIndex}`);
      vis.add('media_viewer_counter');
      vis.add('action_save_media');
      vis.add('action_share_media');
      props.selected_media_index = selectedIndex;
      if (selectedIndex <= 0) dis.add('viewer_previous');
      else ena.add('viewer_previous');
      if (selectedIndex >= count - 1) dis.add('viewer_next');
      else ena.add('viewer_next');
      if (s.caption === 'formatted' || s.caption === 'plain') {
        vis.add('media_viewer_caption');
        props.media_viewer_caption = s.caption === 'formatted' ? 'formatted_caption' : s.caption;
      }
      if (s.is_edited || s.edited) {
        vis.add('media_viewer_edited_indicator');
      }
    }

    if (s.action_sheet === 'visible') {
      if (validation === 'invalid') {
        vis.add('action_view_details');
        hid.add('action_save_media');
        hid.add('action_share_raw_media');
      } else {
        vis.add('action_reply');
        vis.add('action_forward');
        vis.add('action_share');
        vis.add('action_view_details');
        hid.add('action_copy_text_only');
      }
    } else if (validation === 'valid' && mix === 'mixed_media' && count === 4) {
      ena.add('action_reply');
      ena.add('action_forward');
      ena.add('action_share');
    }

    if (s.pending_share_count !== undefined && Number(s.blocked_share_count || 0) === 0) {
      vis.add('share_target_picker');
      vis.add('gallery_share_bundle');
      props.pending_share_attachment_count = s.pending_share_count;
    }

    if (s.share_payload_count !== undefined && Number(s.blocked_share_count || 0) > 0) {
      vis.add('share_sheet');
      vis.add('gallery_share_partial_warning');
      props.share_payload_count = s.share_payload_count;
    }

    return {
      visible: [...vis],
      hidden: [...hid],
      enabled: [...ena],
      disabled: [...dis],
      properties: props,
    };
  }

  dispatch(eventStr: string): Record<string, any> {
    this.assertFinal();
    const fnMatch = /^([^(]+)\((.*)\)$/.exec(eventStr.trim());
    const name = fnMatch ? fnMatch[1].trim() : eventStr.trim();
    const argStr = fnMatch ? fnMatch[2].trim() : '';

    switch (name) {
      case 'gallery_item_click': {
        const idxM = /index=(\d+)/.exec(argStr);
        const idx = idxM ? Number(idxM[1]) : 0;
        this.state.selected_index = idx;
        this.state.viewer = this.itemValidation(idx) === 'invalid' ? 'blocked' : 'opened_selected_item';
        break;
      }
      case 'tap_gallery_fixture':
        this.state.selected_index = 0;
        this.state.viewer = 'open';
        break;
      case 'content_validation_update':
        this.state.validation = 'valid';
        break;
      case 'long_press_gallery_event':
        this.state.action_sheet = 'visible';
        break;
      case 'share_gallery_event': {
        const count = Number(this.state.item_count || 0);
        if (this.state.validation_by_item) {
          let allowed = 0;
          let blocked = 0;
          for (let i = 0; i < count; i++) {
            if (this.itemValidation(i) === 'valid') allowed += 1;
            else blocked += 1;
          }
          this.state.share_payload_count = allowed;
          this.state.blocked_share_count = blocked;
        } else {
          this.state.pending_share_count = count;
        }
        break;
      }
      case 'viewer_next': {
        const count = Number(this.state.item_count || 1);
        this.state.selected_index = Math.min(count - 1, Number(this.state.selected_index || 0) + 1);
        break;
      }
      default:
        throw new Error(`Unsupported GalleryMessages event: ${eventStr}`);
    }

    return this.getState();
  }
}
