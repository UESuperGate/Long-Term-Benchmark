import { wpComV11RestClient } from '../../connectivity/WpComV11RestClient';
import { JetpackSiteSnapshot } from '../../sites/repository/SiteRepository';
import { JetpackTunnelRestBody } from './JetpackInstallService';

export interface JetpackSecuritySettingsValues {
  monitor: boolean;
  email_notifications: boolean;
  wp_note_notifications: boolean;
  protect: boolean;
  sso: boolean;
  jetpack_sso_match_by_email: boolean;
  jetpack_sso_require_two_step: boolean;
}

interface JetpackSecuritySettingsDelta {
  monitor?: boolean;
  protect?: boolean;
  sso?: boolean;
  jetpack_sso_match_by_email?: boolean;
  jetpack_sso_require_two_step?: boolean;
}

interface JetpackSettingsPathQuery {
  path: string;
}

interface JetpackMonitorNotificationsBody {
  email_notifications: string;
  wp_note_notifications: string;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

export function copyJetpackSecuritySettingsValues(src: JetpackSecuritySettingsValues): JetpackSecuritySettingsValues {
  const copy: JetpackSecuritySettingsValues = {
    monitor: src.monitor,
    email_notifications: src.email_notifications,
    wp_note_notifications: src.wp_note_notifications,
    protect: src.protect,
    sso: src.sso,
    jetpack_sso_match_by_email: src.jetpack_sso_match_by_email,
    jetpack_sso_require_two_step: src.jetpack_sso_require_two_step
  };
  return copy;
}

export class JetpackSecuritySettingsApi {
  static empty(): JetpackSecuritySettingsValues {
    const values: JetpackSecuritySettingsValues = {
      monitor: false,
      email_notifications: false,
      wp_note_notifications: false,
      protect: false,
      sso: false,
      jetpack_sso_match_by_email: false,
      jetpack_sso_require_two_step: false
    };
    return values;
  }

  private static readMonitor(data: Record<string, Object> | undefined): boolean {
    return data !== undefined && data['monitor'] === true;
  }

  private static readProtect(data: Record<string, Object> | undefined): boolean {
    return data !== undefined && data['protect'] === true;
  }

  private static readSso(data: Record<string, Object> | undefined): boolean {
    return data !== undefined && data['sso'] === true;
  }

  private static readSsoEmail(data: Record<string, Object> | undefined): boolean {
    return data !== undefined && data['jetpack_sso_match_by_email'] === true;
  }

  private static readSsoTwoStep(data: Record<string, Object> | undefined): boolean {
    return data !== undefined && data['jetpack_sso_require_two_step'] === true;
  }

  private static readEmailNotifications(settings: Record<string, Object> | undefined): boolean {
    return settings !== undefined && settings['email_notifications'] === true;
  }

  private static readWpNoteNotifications(settings: Record<string, Object> | undefined): boolean {
    return settings !== undefined && settings['wp_note_notifications'] === true;
  }

  static async fetch(site: JetpackSiteSnapshot): Promise<JetpackSecuritySettingsValues> {
    const result = JetpackSecuritySettingsApi.empty();
    if (site.siteId <= 0) {
      return result;
    }
    const settingsQuery = stringQuery();
    settingsQuery.path = '/jetpack/v4/settings';
    const settingsResponse = await wpComV11RestClient.getV11(`jetpack-blogs/${site.siteId}/rest-api/`, settingsQuery);
    if (settingsResponse.statusCode >= 200 && settingsResponse.statusCode < 300) {
      try {
        const outer = JSON.parse(settingsResponse.body) as Record<string, Object>;
        const data = outer['data'] as Record<string, Object> | undefined;
        result.monitor = JetpackSecuritySettingsApi.readMonitor(data);
        result.protect = JetpackSecuritySettingsApi.readProtect(data);
        result.sso = JetpackSecuritySettingsApi.readSso(data);
        result.jetpack_sso_match_by_email = JetpackSecuritySettingsApi.readSsoEmail(data);
        result.jetpack_sso_require_two_step = JetpackSecuritySettingsApi.readSsoTwoStep(data);
      } catch (_) {
      }
    }
    const monitorResponse = await wpComV11RestClient.getV11(`jetpack-blogs/${site.siteId}`);
    if (monitorResponse.statusCode >= 200 && monitorResponse.statusCode < 300) {
      try {
        const row = JSON.parse(monitorResponse.body) as Record<string, Object>;
        const settings = row['settings'] as Record<string, Object> | undefined;
        result.email_notifications = JetpackSecuritySettingsApi.readEmailNotifications(settings);
        result.wp_note_notifications = JetpackSecuritySettingsApi.readWpNoteNotifications(settings);
      } catch (_) {
      }
    }
    return result;
  }

  static async saveSecurityFields(
    site: JetpackSiteSnapshot,
    current: JetpackSecuritySettingsValues,
    previous: JetpackSecuritySettingsValues
  ): Promise<void> {
    if (site.siteId <= 0) {
      return;
    }
    const changed: JetpackSecuritySettingsDelta = {};
    if (current.monitor !== previous.monitor) {
      changed.monitor = current.monitor;
    }
    if (current.protect !== previous.protect) {
      changed.protect = current.protect;
    }
    if (current.sso !== previous.sso) {
      changed.sso = current.sso;
    }
    if (current.jetpack_sso_match_by_email !== previous.jetpack_sso_match_by_email) {
      changed.jetpack_sso_match_by_email = current.jetpack_sso_match_by_email;
    }
    if (current.jetpack_sso_require_two_step !== previous.jetpack_sso_require_two_step) {
      changed.jetpack_sso_require_two_step = current.jetpack_sso_require_two_step;
    }
    const hasMonitor = changed.monitor !== undefined;
    const hasProtect = changed.protect !== undefined;
    const hasSso = changed.sso !== undefined;
    const hasSsoEmail = changed.jetpack_sso_match_by_email !== undefined;
    const hasSsoTwoStep = changed.jetpack_sso_require_two_step !== undefined;
    if (!hasMonitor && !hasProtect && !hasSso && !hasSsoEmail && !hasSsoTwoStep) {
      return;
    }
    const tunnelBody: JetpackTunnelRestBody = {
      path: '/jetpack/v4/settings/',
      json: 'true',
      body: JSON.stringify(changed)
    };
    await wpComV11RestClient.postV11(`jetpack-blogs/${site.siteId}/rest-api/`, tunnelBody);
  }

  static async saveMonitorNotifications(site: JetpackSiteSnapshot, current: JetpackSecuritySettingsValues): Promise<void> {
    if (site.siteId <= 0) {
      return;
    }
    const notifyBody: JetpackMonitorNotificationsBody = {
      email_notifications: String(current.email_notifications),
      wp_note_notifications: String(current.wp_note_notifications)
    };
    await wpComV11RestClient.postV11(`jetpack-blogs/${site.siteId}`, notifyBody);
  }
}