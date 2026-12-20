/**
 * Version-gated Timeline Protection & Rich Events module (`03_timeline_protection_rich_events`, v26.08.0 final vs v26.07.1 base).
 * Models timeline content scanner states, RenderOnlySelected shields, validation cache monotonicity,
 * active call timeline cards, and blocked-media viewer/action restrictions.
 */

export interface UiSnapshot {
  visible: string[];
  hidden: string[];
  enabled: string[];
  disabled: string[];
  properties: Record<string, unknown>;
}

export class TimelineProtectionRichEventsStore {
  private readonly finalEnabled: boolean;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, givenState: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.state = JSON.parse(JSON.stringify(givenState || {}));
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Timeline protection & active call cards are absent in v26.07.1 baseline');
    }
  }

  getState(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  deriveUi(): UiSnapshot {
    this.assertFinal();
    const s = this.state;
    const vis = new Set<string>();
    const hid = new Set<string>();
    const ena = new Set<string>();
    const dis = new Set<string>();
    const props: Record<string, unknown> = {};

    const protection = s.protection || 'render_all';
    const validation = s.validation || 'valid';
    const content = s.event_content || 'image';
    const viewer = s.viewer || 'closed';

    hid.add('unsupported_event_placeholder');
    hid.add('event_content_validation_error');

    if (s.group_header) {
      vis.add('timeline_group_header');
      hid.add('message_shield_on_group_header');
      if (s.group_header === 'collapsed') {
        vis.add('group_expand_toggle');
        props.accessibility_state = 'collapsed';
      } else {
        vis.add('group_collapse_toggle');
        props.accessibility_state = 'expanded';
      }
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (s.focused_event_id) {
      vis.add('unread_marker_target_row');
      vis.add('timeline_scroll_position_stable');
    }

    if (content === 'active_call') {
      vis.add('active_call_card');
      hid.add('rtc_started_plain_notice');
      hid.add('blocked_media_notice');
      hid.add('participant_avatar_error');
      const cs = s.call_state || 'active_joinable';
      if (s.participant_count !== undefined) {
        props.active_call_participant_count = s.participant_count;
        if (Number(s.participant_count) > 1) {
          vis.add('active_call_participant_count_label');
        }
      }
      if (cs === 'active_joinable') {
        vis.add('active_call_title');
        vis.add('active_call_participants');
        vis.add('active_call_participant_count');
        vis.add('join_call_button');
        vis.add('active_call_join_button');
        ena.add('join_call_button');
        ena.add('active_call_join_button');
      } else if (cs === 'active_joined') {
        vis.add('in_call_indicator');
        hid.add('join_call_button');
      } else if (cs === 'joining') {
        vis.add('joining_call_indicator');
        dis.add('join_call_button');
      } else if (cs === 'started_tombstoned') {
        vis.add('active_call_ended_label');
        hid.add('active_call_join_button');
      }
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (content === 'rtc_declined') {
      vis.add('rtc_declined_notice');
      hid.add('join_call_button');
      hid.add('active_call_card');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (protection === 'render_only_selected') {
      const allowed: string[] = Array.isArray(s.allowed_event_ids) ? s.allowed_event_ids : [];
      const isAllowed = s.is_mine || allowed.includes(s.current_event_id);
      if (!isAllowed) {
        vis.add('message_shield');
        hid.add('raw_media_content');
        return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
      } else {
        vis.add('raw_media_content');
        if (s.is_mine) vis.add('own_sender_marker');
        hid.add('message_shield');
        hid.add('content_scanning_placeholder');
        return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
      }
    }

    if (content === 'gallery' && s.validation_by_item) {
      vis.add('gallery_container');
      for (const [k, v] of Object.entries(s.validation_by_item)) {
        if (v === 'loading') vis.add(`gallery_${k}_scanning`);
        else if (v === 'invalid') {
          vis.add(`gallery_${k}_invalid_fallback`);
          vis.add('unsafe_content_warning');
          hid.add(`raw_media_content_for_${k}`);
        } else vis.add(`gallery_${k}`);
      }
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (content === 'text_and_image' || content === 'mixed_text_and_image') {
      vis.add('text_message_body');
      vis.add('text_event_body');
      ena.add('text_event_action_menu');
      hid.add('message_shield');
    }

    if (s.scanner_service === 'unavailable') {
      vis.add('content_validation_unavailable_fallback');
      vis.add('timeline_row_shell');
      hid.add('raw_media_content');
      hid.add('media_viewer');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (validation === 'unknown') {
      vis.add('media_row_placeholder');
      vis.add('content_validation_pending');
      hid.add('unsafe_content_warning');
    } else if (validation === 'loading') {
      vis.add('content_scanning_placeholder');
      hid.add('unsafe_content_warning');
      if (s.reply_preview) {
        vis.add('reply_preview_scanning');
        hid.add('reply_preview_thumbnail');
        hid.add('reply_preview_invalid_content');
      }
      if (content === 'voice') {
        vis.add('voice_message_row');
        dis.add('voice_play_button');
      }
    } else if (validation === 'valid') {
      vis.add('raw_media_content');
      vis.add('image_thumbnail');
      vis.add('video_thumbnail');
      vis.add('video_play_affordance');
      hid.add('content_scanning_placeholder');
      hid.add('unsafe_content_warning');
      if (content === 'voice') {
        vis.add('voice_message_row');
        vis.add('voice_waveform');
        ena.add('voice_play_button');
      }
      if (viewer === 'opened') {
        vis.add('media_viewer');
        vis.add('media_viewer_image');
        hid.add('media_viewer_invalid_state');
      }
    } else if (validation === 'invalid') {
      vis.add('unsafe_content_warning');
      vis.add('blocked_media_placeholder');
      hid.add('raw_media_content');
      hid.add('media_viewer_raw_content');
      hid.add('download_file_button');
      hid.add('video_play_affordance');
      dis.add('open_media_viewer');
      if (content === 'sticker') {
        hid.add('sticker_image');
        hid.add('sticker_alt_text');
      }
      if (s.reply_preview) {
        vis.add('reply_preview_invalid_content');
        hid.add('reply_preview_thumbnail');
      }
      if (s.unread_marker_target) {
        vis.add('jump_to_unread_button');
        ena.add('jump_to_unread_button');
      }
    } else if (validation === 'unrecoverable_error') {
      vis.add('media_not_found_placeholder');
      hid.add('raw_media_content');
      hid.add('content_scanning_placeholder');
    }

    if (s.action_sheet === 'visible') {
      vis.add('action_view_details');
      vis.add('action_report');
      hid.add('action_download_media');
      hid.add('action_play_media');
    } else if (s.action_sheet === 'opened') {
      vis.add('message_details_action');
      vis.add('report_content_action');
      hid.add('download_media_action');
      hid.add('play_media_action');
      hid.add('share_media_action');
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
      case 'scanner_started':
        if (this.state.validation !== 'valid') this.state.validation = 'loading';
        break;
      case 'content_validation_update':
        if (argStr.includes('=')) {
          const [k, v] = argStr.split('=').map(x => x.trim());
          this.state.validation_by_item = { ...(this.state.validation_by_item || {}), [k]: v };
        } else {
          this.state.validation = argStr || 'valid';
        }
        break;
      case 'async_image_state_loading_after_valid':
        // Monotonic: already valid media is never downgraded back to loading
        break;
      case 'scanner_banned_mime_type':
        this.state.validation = 'invalid';
        break;
      case 'tap_blocked_media':
        this.state.viewer = 'blocked';
        break;
      case 'open_media_viewer':
        if (this.state.validation === 'valid') this.state.viewer = 'opened';
        break;
      case 'join_active_call':
        this.state.call_state = 'active_joined';
        break;
      case 'join_call':
        this.state.call_state = 'joining';
        break;
      case 'active_call_members_updated': {
        const cntM = /count=(\d+)/.exec(argStr);
        if (cntM) this.state.participant_count = Number(cntM[1]);
        break;
      }
      case 'active_call_state_update':
        if (argStr === 'ended') this.state.call_state = 'started_tombstoned';
        break;
      case 'allow_event':
        this.state.allowed_event_ids = [...(this.state.allowed_event_ids || []), argStr];
        break;
      case 'expand_group':
        this.state.group_header = 'expanded';
        break;
      case 'jump_to_unread':
        this.state.focused_event_id = this.state.unread_marker_target;
        break;
      case 'long_press_blocked_media':
        this.state.action_sheet = this.state.viewer === 'blocked' ? 'opened' : 'visible';
        break;
      case 'timeline_row_rebound':
        // Preserves cached validation keyed by event_id
        break;
      default:
        throw new Error(`Unsupported TimelineProtection event: ${eventStr}`);
    }

    return this.getState();
  }
}
