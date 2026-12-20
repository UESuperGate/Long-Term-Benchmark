/**
 * Version-gated User Status module (`01_user_status`, v26.08.4 final vs v26.07.0 base).
 * Models capability gating, predefined/custom status editing, persistence propagation across
 * Settings / Home Top Bar / DM Row / Profile / Timeline (emoji-only), and InCall precedence.
 */

export interface UiSnapshot {
  visible: string[];
  hidden: string[];
  enabled: string[];
  disabled: string[];
  properties: Record<string, unknown>;
}

const PREDEFINED_STATUSES: Record<string, { emoji: string; text: string }> = {
  away: { emoji: '🌴', text: 'Away' },
  focus_time: { emoji: '💡', text: 'Focus time' },
  brb: { emoji: '☕', text: 'Be right back' },
};

export class UserStatusStore {
  private readonly finalEnabled: boolean;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, givenState: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.state = JSON.parse(JSON.stringify(givenState || {}));
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('User status feature is absent/gated off in v26.07.0 baseline');
    }
  }

  private effectiveSavedPayload(): { emoji?: string; text?: string } | null {
    if (this.state.update_action === 'failure' && this.state.previous_payload) {
      return this.state.previous_payload;
    }
    return this.state.status_payload || this.state.previous_payload || null;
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

    const supported = s.support === 'supported';
    const ownStatus = s.own_status || 'none';
    const picker = s.picker || 'hidden';
    const updateAction = s.update_action || 'idle';
    const surface = s.surface || 'settings';

    hid.add('unsupported_feature_placeholder');
    hid.add('user_status_timeline_text');
    hid.add('timeline_sender_status_text');
    hid.add('custom_user_status_text_in_timeline');
    hid.add('user_status_full_text_in_message_body');
    hid.add('home_status_text');

    if (!supported) {
      vis.add('profile_settings_entry');
      vis.add('privacy_settings_entry');
      vis.add('security_settings_entry');
      hid.add('user_status_settings_entry');
      hid.add('user_status_editor');
      hid.add('user_status_badge');
      hid.add('user_status_error_blocking_dialog');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    vis.add('profile_settings_entry');
    vis.add('user_status_settings_entry');
    ena.add('open_user_status_editor');

    const saved = this.effectiveSavedPayload();
    const savedEmoji = saved?.emoji || '';

    if (updateAction === 'loading') {
      vis.add('user_status_saving_indicator');
      vis.add('user_status_settings_value');
      hid.add('user_status_editor');
      hid.add('predefined_status_list');
      hid.add('custom_status_text_field');
      hid.add('save_status_button');
    } else {
      hid.add('user_status_saving_indicator');
    }

    if (updateAction === 'failure') {
      vis.add('user_status_error');
    }

    if (ownStatus === 'none' && picker === 'hidden' && updateAction !== 'loading') {
      vis.add('user_status_empty_value');
      hid.add('user_status_emoji_badge');
      hid.add('dm_user_status_badge');
      hid.add('user_profile_status');
    }

    if (ownStatus === 'user_set') {
      vis.add('clear_status_button');
      vis.add('user_status_emoji_badge');
      vis.add('user_status_settings_value');
      vis.add('home_status_badge');
      if (savedEmoji) {
        props.user_status_settings_value = savedEmoji;
        props.home_status_badge = savedEmoji;
      }
      if (updateAction === 'success') {
        vis.add('dm_user_status_badge');
        vis.add('user_profile_status');
      }
    }

    if (ownStatus === 'in_call') {
      vis.add('in_call_status_badge');
      vis.add('home_status_badge');
      props.home_status_badge = '📞';
    } else {
      hid.add('in_call_status_badge');
    }

    if (picker === 'hidden') {
      hid.add('user_status_editor');
      hid.add('predefined_status_list');
      hid.add('custom_status_text_field');
      hid.add('save_status_button');
    } else {
      vis.add('user_status_editor');
      if (picker === 'predefined') {
        vis.add('predefined_status_list');
        vis.add('predefined_status_away');
        vis.add('predefined_status_focus_time');
        vis.add('custom_status_button');
        ena.add('predefined_status_away');
      } else if (picker === 'custom_input' || picker === 'emoji_sheet_loading' || picker === 'emoji_sheet_shown') {
        vis.add('custom_status_text_field');
        vis.add('emoji_picker_button');
        vis.add('cancel_status_button');
        ena.add('custom_status_text_field');
        ena.add('emoji_picker_button');
        const inputText = s.custom_input?.text ?? s.status_payload?.text ?? '';
        const inputEmoji = s.custom_input?.emoji ?? s.status_payload?.emoji ?? '';
        if (s.status_payload?.text) {
          props.custom_status_text_field = s.status_payload.text;
        }
        const dirty = !s.custom_input || inputText.length > 0 || inputEmoji.length > 0;
        if (dirty) {
          vis.add('save_status_button');
          ena.add('save_status_button');
        } else {
          hid.add('save_status_button');
        }
        if (picker === 'emoji_sheet_loading') {
          hid.add('emoji_picker_grid');
        } else if (picker === 'emoji_sheet_shown') {
          vis.add('emoji_picker_grid');
        }
      }
    }

    if (surface === 'home_top_bar') {
      vis.add('home_top_bar_avatar');
    }

    if (surface === 'timeline_sender') {
      vis.add('timeline_sender_name');
      if (s.sender_status?.emoji) {
        vis.add('timeline_sender_status_emoji');
        props.timeline_sender_status_emoji = s.sender_status.emoji;
      }
    }

    if (surface === 'dm_room_row') {
      vis.add('room_summary_row');
      hid.add('group_room_status_badge');
      const remoteObj = s.remote_status || s.dm_user_status;
      if (s.room_kind !== 'group' && remoteObj && remoteObj.emoji) {
        vis.add('dm_user_status_badge');
        props.dm_user_status_badge = remoteObj.emoji;
      } else {
        hid.add('dm_user_status_badge');
      }
      if (s.previous_payload?.emoji) {
        vis.add('home_status_badge');
        props.home_status_badge = s.previous_payload.emoji;
      }
    }

    if (surface === 'user_profile') {
      vis.add('user_profile_header');
      if (s.displayed_status?.kind === 'in_call') {
        vis.add('in_call_status_badge');
        props.in_call_status_badge = 'in_call';
        hid.add('raw_user_status_badge');
        hid.add('raw_user_status_text');
      } else if (s.profile_user_status?.emoji) {
        vis.add('user_profile_status');
        props.user_profile_status = s.profile_user_status.emoji;
      } else {
        hid.add('user_profile_status');
      }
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
      case 'open_user_status_editor':
        this.state.picker = 'predefined';
        break;
      case 'open_emoji_sheet':
        this.state.picker = 'emoji_sheet_loading';
        break;
      case 'emoji_sheet_loaded':
        this.state.picker = 'emoji_sheet_shown';
        break;
      case 'save_status':
        this.state.picker = 'hidden';
        this.state.update_action = 'loading';
        break;
      case 'sdk_set_user_status_success':
        this.state.own_status = 'user_set';
        this.state.picker = 'hidden';
        this.state.update_action = 'success';
        break;
      case 'sdk_set_user_status_failure':
        this.state.own_status = 'user_set';
        this.state.update_action = 'failure';
        break;
      case 'clear_status':
        this.state.update_action = 'loading';
        break;
      case 'sdk_clear_user_status_success':
        this.state.own_status = 'none';
        this.state.status_payload = null;
        this.state.update_action = 'success';
        break;
      case 'call_ended':
        this.state.own_status = 'none';
        break;
      case 'call_ended_restore_previous_status':
        this.state.own_status = 'user_set';
        this.state.status_payload = this.state.previous_payload || this.state.status_payload;
        this.state.update_action = 'success';
        break;
      case 'select_predefined_status': {
        const preset = PREDEFINED_STATUSES[argStr] || { emoji: '🌴', text: argStr };
        this.state.own_status = 'user_set';
        this.state.picker = 'hidden';
        this.state.update_action = 'loading';
        this.state.status_payload = { ...preset };
        break;
      }
      case 'dismiss_status_picker':
        this.state.picker = 'hidden';
        this.state.update_action = 'idle';
        break;
      case 'edit_custom_status': {
        const emojiM = /emoji=([^,]+)/.exec(argStr);
        const textM = /text=(.+)$/.exec(argStr);
        const emoji = emojiM ? emojiM[1].trim() : '';
        const text = textM ? textM[1].trim() : '';
        this.state.custom_input = { emoji, text };
        if (this.state.update_action === 'failure') {
          this.state.status_payload = { emoji, text };
          this.state.update_action = 'idle';
        }
        break;
      }
      case 'cancel_custom_input':
        this.state.picker = 'hidden';
        this.state.custom_input = null;
        break;
      case 'profile_status_refreshed':
      case 'remote_status_refreshed':
      case 'sender_status_refreshed': {
        const emojiM = /emoji=([^,]+)/.exec(argStr);
        const textM = /text=(.+)$/.exec(argStr);
        const payload = {
          emoji: emojiM ? emojiM[1].trim() : '',
          text: textM ? textM[1].trim() : '',
        };
        if (name === 'profile_status_refreshed') this.state.profile_user_status = payload;
        else if (name === 'remote_status_refreshed') this.state.remote_status = payload;
        else this.state.sender_status = payload;
        break;
      }
      case 'remote_user_status_removed':
        this.state.dm_user_status = null;
        this.state.profile_user_status = null;
        break;
      default:
        throw new Error(`Unsupported UserStatus event: ${eventStr}`);
    }

    return this.getState();
  }
}
