/**
 * Version-gated Threads navigation and composer isolation module (`08_threads`).
 */

export class ThreadsStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    this.state = {
      surface: given.surface || 'room',
      timelineMode: given.threadRootId ? 'thread' : 'room',
      threadRootId: given.threadRootId ?? null,
      visibleEvents: Array.isArray(given.visibleEvents)
        ? [...given.visibleEvents]
        : (Array.isArray(given.roomTimeline) ? [...given.roomTimeline] : []),
      focusedEventId: given.focusedEventId ?? null,
      focusState: 'idle',
      composerText: given.composerText || '',
      composerMode: 'normal',
      sendState: given.sendState || 'idle',
      replyTargetId: given.replyTargetId ?? null,
      attachmentId: given.attachmentId ?? null,
      caption: given.caption || '',
      attempts: Number(given.attempts || 0),
      mainRoomFocus: given.mainRoomFocus ?? null,
      effect: null as string | null,
      body: '',
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Thread timeline/composer isolation is absent in baseline Element X');
    }
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.state.effect = null;

    switch (event.name) {
      case 'open_thread': {
        this.state.surface = 'thread';
        this.state.timelineMode = 'thread';
        this.state.threadRootId = event.rootEventId;
        this.state.visibleEvents = Array.isArray(this.given.roomTimeline) ? [...this.given.roomTimeline] : [];
        break;
      }

      case 'focus_event': {
        this.state.timelineMode = 'thread';
        this.state.focusedEventId = event.eventId;
        this.state.focusState = 'success';
        break;
      }

      case 'focus_event_failed': {
        this.state.timelineMode = 'thread';
        this.state.focusedEventId = null;
        this.state.focusState = 'failure';
        break;
      }

      case 'send_message': {
        this.state.body = this.state.composerText;
        this.state.composerText = '';
        this.state.sendState = 'success';
        this.state.effect = 'send_message';
        break;
      }

      case 'send_reply': {
        this.state.effect = 'reply_message';
        this.state.sendState = 'success';
        this.state.composerMode = 'normal';
        break;
      }

      case 'send_attachment': {
        this.state.effect = 'send_attachment';
        this.state.sendState = 'success';
        break;
      }

      case 'return_to_thread': {
        this.state.surface = 'thread';
        break;
      }

      case 'retry_send': {
        this.state.attempts += 1;
        this.state.body = this.state.composerText;
        this.state.sendState = 'success';
        this.state.effect = 'send_message';
        break;
      }

      case 'navigate_back': {
        this.state.surface = 'room';
        this.state.threadRootId = null;
        break;
      }

      default:
        throw new Error(`Unsupported Threads event: ${event.name}`);
    }

    return this.snapshot();
  }
}
