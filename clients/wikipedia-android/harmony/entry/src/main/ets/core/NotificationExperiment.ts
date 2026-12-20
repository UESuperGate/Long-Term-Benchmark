/**
 * Version-gated Notifications Experiment V1 module (`09_notification_experiment`).
 * Baseline r/50603 does not implement Notifications Experiment V1; final beta/50604+ supports it.
 */

export interface NotificationExperimentEffect {
  name: string;
  [key: string]: unknown;
}

export interface NotificationExperimentState {
  sessionId: string;
  surface: string;
  eligible: boolean;
  ineligibleReason: string;
  retainedEnrollment: boolean;
  experimentEnabled: boolean;
  groupName: 'control' | 'treatment';
  scheduledLocal: string;
  notificationPosted: boolean;
  postError: string;
  retryVisible: boolean;
  title: string;
  longText: string;
  persistence: {
    testActive: boolean;
    rescheduled: boolean;
    notificationEnabled: boolean;
    resetRecommendedReadingList: boolean;
  };
  effects: NotificationExperimentEffect[];
}

export interface NotificationExperimentGiven {
  sessionId?: string;
  state?: Partial<NotificationExperimentState>;
  persistence?: Partial<NotificationExperimentState['persistence']>;
  external?: Record<string, unknown>;
}

export class NotificationExperimentStore {
  private readonly enabled: boolean;
  private state: NotificationExperimentState;
  private external: Record<string, unknown>;

  constructor(enabled: boolean, given: NotificationExperimentGiven = {}) {
    this.enabled = enabled;
    const gs = given.state || {};
    const gp = given.persistence || {};
    this.external = { ...(given.external || {}) };
    this.state = {
      sessionId: String(given.sessionId || gs.sessionId || ''),
      surface: String(gs.surface || 'main'),
      eligible: Boolean(gs.eligible),
      ineligibleReason: String(gs.ineligibleReason || ''),
      retainedEnrollment: Boolean(gs.retainedEnrollment),
      experimentEnabled: Boolean(gs.experimentEnabled),
      groupName: gs.groupName === 'treatment' ? 'treatment' : 'control',
      scheduledLocal: String(gs.scheduledLocal || ''),
      notificationPosted: Boolean(gs.notificationPosted),
      postError: String(gs.postError || ''),
      retryVisible: Boolean(gs.retryVisible),
      title: String(gs.title || ''),
      longText: String(gs.longText || ''),
      persistence: {
        testActive: Boolean(gp.testActive),
        rescheduled: Boolean(gp.rescheduled),
        notificationEnabled: Boolean(gp.notificationEnabled),
        resetRecommendedReadingList: Boolean(gp.resetRecommendedReadingList),
      },
      effects: [],
    };
  }

  private assertEnabled(): void {
    if (!this.enabled) {
      throw new Error('Notification experiment V1 is disabled in r/50603 baseline');
    }
  }

  private snapshot(): NotificationExperimentState {
    return {
      ...this.state,
      persistence: { ...this.state.persistence },
      effects: this.state.effects.map(e => ({ ...e })),
    };
  }

  private checkEligibility(): boolean {
    const language = String(this.external.language || '');
    const supported = Array.isArray(this.external.supportedLanguages)
      ? this.external.supportedLanguages.map(String)
      : [];
    const { testActive, rescheduled, notificationEnabled } = this.state.persistence;

    this.state.retainedEnrollment = false;
    this.state.ineligibleReason = '';

    if (!testActive || !notificationEnabled) {
      this.state.eligible = false;
      this.state.ineligibleReason = !testActive ? 'inactive' : 'notifications_disabled';
      return false;
    }

    if (rescheduled) {
      this.state.eligible = true;
      this.state.retainedEnrollment = true;
      return true;
    }

    if (supported.includes(language)) {
      this.state.eligible = true;
      return true;
    }

    this.state.eligible = false;
    this.state.ineligibleReason = 'language';
    return false;
  }

  private computeNextMonday1800(nowIso: string, fromFiredAlarm: boolean): string {
    const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(nowIso);
    if (!m) {
      throw new Error(`Invalid local timestamp: ${nowIso}`);
    }
    const year = Number(m[1]);
    const month = Number(m[2]);
    const day = Number(m[3]);
    const hour = Number(m[4]);
    const minute = Number(m[5]);

    const dt = new Date(Date.UTC(year, month - 1, day));
    const dow = dt.getUTCDay(); // 0=Sun, 1=Mon
    let daysAhead = (1 - dow + 7) % 7;
    if (daysAhead === 0 && (fromFiredAlarm || hour > 18 || (hour === 18 && minute >= 0))) {
      daysAhead = 7;
    }
    const target = new Date(Date.UTC(year, month - 1, day + daysAhead));
    const ty = target.getUTCFullYear();
    const tm = String(target.getUTCMonth() + 1).padStart(2, '0');
    const td = String(target.getUTCDate()).padStart(2, '0');
    return `${ty}-${tm}-${td}T18:00`;
  }

  private postNotification(): void {
    const result = String(this.external.notificationPostResult || 'success');
    if (result === 'failure') {
      this.state.notificationPosted = false;
      this.state.postError = 'notification_service_rejected';
      this.state.retryVisible = true;
      this.state.persistence.resetRecommendedReadingList = true;
      this.state.effects.push({ name: 'postRecommendedReadingNotification', result: 'failure' });
      return;
    }

    const articleTitle = String(this.external.articleTitle || '');
    const source = String(this.external.discoverSource || 'trending');
    this.state.notificationPosted = true;
    this.state.postError = '';
    this.state.retryVisible = false;
    this.state.title = articleTitle ? `Explore ${articleTitle}` : 'Recommended reading';
    this.state.longText =
      source === 'interests'
        ? 'Discover more from your interests'
        : 'Explore trending Wikipedia articles';
    this.state.effects.push({ name: 'postRecommendedReadingNotification', result: 'success' });
    this.state.effects.push({ name: 'sendExperimentExposure' });
  }

  dispatch(event: { name: string; [key: string]: unknown }): NotificationExperimentState {
    this.assertEnabled();
    this.state.effects = [];

    switch (event.name) {
      case 'evaluateEligibility':
        this.checkEligibility();
        this.state.effects.push({ name: 'evaluateNotificationExperimentEligibility' });
        break;

      case 'evaluateExperimentEnabled': {
        const eligible = this.checkEligibility();
        const group: 'control' | 'treatment' =
          this.external.group === 'treatment' ? 'treatment' : 'control';
        this.state.groupName = group;
        this.state.experimentEnabled = Boolean(eligible && group === 'treatment');
        this.state.effects.push({ name: 'resolveNotificationExperimentGroup' });
        break;
      }

      case 'scheduleExperimentNotification': {
        const nowStr = String(event.now || '');
        const fromFired = Boolean(event.fromFiredAlarm);
        const localTime = this.computeNextMonday1800(nowStr, fromFired);
        this.state.scheduledLocal = localTime;
        if (!fromFired) {
          this.state.effects.push({ name: 'cancelExistingRecommendedAlarm' });
        }
        this.state.effects.push({ name: 'setAndAllowWhileIdle', localTime });
        break;
      }

      case 'showExperimentNotification':
      case 'retryExperimentNotification':
        this.postNotification();
        break;

      default:
        throw new Error(`Unsupported NotificationExperiment event: ${event.name}`);
    }

    return this.snapshot();
  }
}
