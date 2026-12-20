/**
 * Version-gated Live Location Sharing module (`04_live_location`, v26.05.1 final vs v26.04.0 base).
 * Models room-vs-thread gating, disclaimer/constraints/permission flow, multi-room active manager,
 * live map updates & staleness indicators, manual stop, expiry tick, and mid-share revocation.
 */

export interface UiSnapshot {
  visible: string[];
  hidden: string[];
  enabled: string[];
  disabled: string[];
  properties: Record<string, unknown>;
}

export class LiveLocationStore {
  private readonly finalEnabled: boolean;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, givenState: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.state = JSON.parse(JSON.stringify(givenState || {}));
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Live location sharing is absent in v26.04.0 baseline');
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

    const context = s.context || s.room_context || 'room';
    const perm = s.permission || 'granted';
    const dialog = s.dialog || 'none';
    const session = s.live_session || (s.active_share && s.active_share !== 'none' ? 'active' : 'inactive');
    const shareAction = s.share_action || 'idle';
    const mapState = s.map || 'closed';

    hid.add('unsupported_event_placeholder');
    hid.add('unsupported_live_location_placeholder');

    if (s.surface === 'room_timeline') {
      vis.add('room_timeline');
      vis.add('live_location_timeline_card');
      vis.add('open_live_location_map');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (s.notification === 'live_location_started') {
      vis.add('live_location_notification_label');
    }

    if (s.notification_event === 'live_location_start') {
      vis.add('notification_live_location_start');
      vis.add('notification_room_name');
      hid.add('notification_generic_unsupported_event');
      hid.add('notification_static_location_label');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (context === 'thread') {
      vis.add('share_location_entry');
      vis.add('thread_live_location_blocked_message');
      dis.add('live_location_entry');
      hid.add('live_location_duration_picker');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (s.can_share_live_location === false) {
      vis.add('share_static_location_entry');
      dis.add('live_location_entry');
      hid.add('live_location_duration_picker');
      return { visible: [...vis], hidden: [...hid], enabled: [...ena], disabled: [...dis], properties: props };
    }

    if (context === 'room' && session === 'inactive') {
      vis.add('share_location_entry');
      vis.add('live_location_entry');
      ena.add('live_location_entry');
      hid.add('thread_live_location_blocked_message');
    }

    if (dialog === 'disclaimer') {
      vis.add('live_location_disclaimer');
      ena.add('accept_live_location_disclaimer');
    } else if (dialog === 'duration_picker') {
      vis.add('live_location_duration_picker');
      vis.add('start_live_location_button');
      hid.add('live_location_disclaimer');
      hid.add('location_permission_prompt_or_constraints');
    } else if (dialog === 'constraints') {
      vis.add('location_permission_prompt_or_constraints');
      vis.add('location_constraints_dialog');
      vis.add('live_location_entry_blocked');
      hid.add('live_location_duration_picker');
      hid.add('start_live_location_button');
      hid.add('live_location_banner');
    }

    if (perm === 'denied') {
      vis.add('location_permission_error');
      vis.add('live_location_permission_error');
      hid.add('live_location_banner');
      hid.add('stop_live_location_button');
    }

    if (shareAction === 'loading') {
      if (session === 'starting') vis.add('start_live_location_loading');
      else vis.add('stop_live_location_loading');
    } else if (shareAction === 'failure') {
      vis.add('live_location_error');
    }

    if (s.event_content === 'static_and_live_location') {
      vis.add('static_location_timeline_item');
      vis.add('static_map_preview');
    }

    if (s.active_session_count_for_room !== undefined) {
      props.active_session_count_for_room = s.active_session_count_for_room;
    }

    if (Array.isArray(s.active_rooms)) {
      props.active_live_location_room_count = s.active_rooms.length;
      for (const r of s.active_rooms) {
        vis.add(`active_room_chip_${r}`);
      }
      if (s.current_room && !s.active_rooms.includes(s.current_room)) {
        hid.add(`active_room_chip_${s.current_room}`);
      }
    }

    if (session === 'active') {
      if (s.is_own_user === false) {
        hid.add('stop_live_location_button');
      } else {
        vis.add('live_location_banner');
        vis.add('stop_live_location_button');
        ena.add('stop_live_location_button');
      }
      vis.add('live_location_timeline_item');
      vis.add('live_location_timeline_card');
      vis.add('live_location_last_update');
      ena.add('open_live_map');
      hid.add('live_location_ended_label');
      hid.add('start_live_location_loading');
    } else if (session === 'stopped' || session === 'expired' || s.timeline_item === 'live_ended') {
      vis.add('live_location_ended_label');
      hid.add('live_location_banner');
      hid.add('stop_live_location_button');
    } else if (session === 'inactive') {
      hid.add('live_location_banner');
      hid.add('stop_live_location_button');
    }

    if (mapState === 'opened_with_location' || mapState === 'open') {
      vis.add('live_map');
      vis.add('live_location_map');
      if (mapState === 'opened_with_location' || s.location) {
        vis.add('live_location_marker');
        hid.add('live_location_no_location_yet');
      }
      if (s.location) {
        props.live_location_marker = `${s.location.lat},${s.location.lon}`;
      }
      if (s.last_location) {
        if (s.last_location.age === 'stale') {
          vis.add('live_location_stale_indicator');
          hid.add('live_location_fresh_indicator');
        } else {
          vis.add('live_location_fresh_indicator');
          hid.add('live_location_stale_indicator');
        }
      }
    } else if (mapState === 'opened_no_location') {
      vis.add('live_map');
      vis.add('live_location_no_location_yet');
      hid.add('live_location_marker');
    }

    if (s.last_location && s.last_location.lat !== undefined) {
      props.live_location_timeline_coordinates = `${s.last_location.lat},${s.last_location.lon}`;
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
      case 'initiate_live_location_share':
        if (this.state.permission !== 'granted') {
          this.state.dialog = 'constraints';
        } else if (this.state.disclaimer_accepted === false) {
          this.state.dialog = 'disclaimer';
        } else {
          this.state.dialog = 'duration_picker';
        }
        break;
      case 'deny_permission':
        this.state.permission = 'denied';
        this.state.live_session = 'inactive';
        break;
      case 'accept_disclaimer':
        this.state.disclaimer_accepted = true;
        this.state.dialog = 'duration_picker';
        break;
      case 'start_live_location_share':
        this.state.live_session = 'starting';
        this.state.share_action = 'loading';
        if (this.state.active_session_count_for_room !== undefined) {
          this.state.active_session_count_for_room = 1;
        }
        break;
      case 'sdk_start_live_location_success':
        this.state.live_session = 'active';
        this.state.share_action = 'success';
        this.state.dialog = 'none';
        if (this.state.active_session_count_for_room !== undefined) {
          this.state.active_session_count_for_room = 1;
        }
        break;
      case 'sdk_start_live_location_failure':
        this.state.live_session = 'inactive';
        this.state.share_action = 'failure';
        break;
      case 'live_location_update': {
        const latM = /lat=([^,]+)/.exec(argStr);
        const lonM = /lon=([^,]+)/.exec(argStr);
        if (latM && lonM) {
          this.state.location = { lat: Number(latM[1].trim()), lon: Number(lonM[1].trim()) };
          if (this.state.map === 'opened_no_location') this.state.map = 'opened_with_location';
        }
        break;
      }
      case 'stop_live_location_share':
        if (argStr && Array.isArray(this.state.active_rooms)) {
          this.state.active_rooms = this.state.active_rooms.filter((r: string) => r !== argStr);
          this.state.current_room_session = 'stopped';
        } else {
          this.state.share_action = 'loading';
        }
        break;
      case 'sdk_stop_live_location_success':
        this.state.live_session = 'stopped';
        this.state.share_action = 'success';
        break;
      case 'sdk_stop_live_location_failure':
      case 'timeout_stop_live_location_failure':
        this.state.live_session = 'active';
        this.state.share_action = 'failure';
        break;
      case 'time_tick': {
        const nowM = /now_ms=(\d+)/.exec(argStr);
        if (nowM) {
          this.state.now_ms = Number(nowM[1]);
          if (this.state.expires_at_ms !== undefined && this.state.now_ms > Number(this.state.expires_at_ms)) {
            this.state.live_session = 'expired';
          }
        }
        const ageM = /location_age=(\w+)/.exec(argStr);
        if (ageM && this.state.last_location) {
          this.state.last_location = { ...this.state.last_location, age: ageM[1] };
        }
        break;
      }
      case 'live_location_manager_unrecoverable_error':
        this.state.live_session = 'inactive';
        this.state.active_rooms = [];
        this.state.share_action = 'failure';
        break;
      case 'permission_revoked_while_sharing':
        this.state.permission = 'denied';
        this.state.active_share = 'none';
        this.state.timeline_item = 'live_ended';
        break;
      case 'app_resumed_with_last_location': {
        const latM = /lat=([^,]+)/.exec(argStr);
        const lonM = /lon=([^,]+)/.exec(argStr);
        if (latM && lonM) {
          this.state.last_location = { lat: Number(latM[1].trim()), lon: Number(lonM[1].trim()), age: 'fresh' };
        }
        break;
      }
      case 'tap_live_location_notification':
        this.state.surface = 'room_timeline';
        if (argStr) this.state.room_id = argStr;
        break;
      default:
        throw new Error(`Unsupported LiveLocation event: ${eventStr}`);
    }

    return this.getState();
  }
}
