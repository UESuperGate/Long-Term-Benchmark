import {
  copyJetpackSecuritySettingsValues,
  JetpackSecuritySettingsApi,
  JetpackSecuritySettingsValues
} from '../../plugins/jetpack/JetpackSecuritySettingsApi';
import { JetpackSiteSnapshot, resolveSiteFromParams, SiteRouteParams } from '../../sites/repository/SiteRepository';

@ObservedV2
export class JetpackSecuritySettingsPageViewModel {
  @Trace monitor: boolean = false
  @Trace email: boolean = false
  @Trace wpNotifications: boolean = false
  @Trace protect: boolean = false
  @Trace sso: boolean = false
  @Trace matchEmail: boolean = false
  @Trace twoFactor: boolean = false
  private site: JetpackSiteSnapshot | undefined = undefined;
  private remoteSnapshot: JetpackSecuritySettingsValues = JetpackSecuritySettingsApi.empty();
  private fetchedRemote: boolean = false;

  initialize(params?: SiteRouteParams): void {
    this.site = resolveSiteFromParams(params);
  }

  async onFirstAppear(): Promise<void> {
    if (this.fetchedRemote) {
      return;
    }
    await new Promise<void>((resolve) => setTimeout(resolve, 1000));
    if (this.site === undefined || !this.site.isWpCom) {
      this.fetchedRemote = true;
      return;
    }
    const remote = await JetpackSecuritySettingsApi.fetch(this.site);
    this.applyRemote(remote);
    this.remoteSnapshot = copyJetpackSecuritySettingsValues(remote);
    this.fetchedRemote = true;
  }

  async onForeground(): Promise<void> {
    // Cached site settings only — Jetpack remote not re-fetched per spec.
  }

  private applyRemote(remote: JetpackSecuritySettingsValues): void {
    this.monitor = remote.monitor;
    this.email = remote.email_notifications;
    this.wpNotifications = remote.wp_note_notifications;
    this.protect = remote.protect;
    this.sso = remote.sso;
    this.matchEmail = remote.jetpack_sso_match_by_email;
    this.twoFactor = remote.jetpack_sso_require_two_step;
  }

  private currentValues(): JetpackSecuritySettingsValues {
    return {
      monitor: this.monitor,
      email_notifications: this.email,
      wp_note_notifications: this.wpNotifications,
      protect: this.protect,
      sso: this.sso,
      jetpack_sso_match_by_email: this.matchEmail,
      jetpack_sso_require_two_step: this.twoFactor
    };
  }

  value(key: string): boolean {
    switch (key) {
      case 'monitor': return this.monitor
      case 'email': return this.email
      case 'wp': return this.wpNotifications
      case 'protect': return this.protect
      case 'sso': return this.sso
      case 'match': return this.matchEmail
      case 'twoFactor': return this.twoFactor
      default: return false
    }
  }

  enabled(key: string): boolean {
    if (key === 'email' || key === 'wp') { return this.monitor }
    if (key === 'match' || key === 'twoFactor') { return this.sso }
    return true
  }

  setValue(key: string, value: boolean | null): void {
    if (value === null) {
      return;
    }
    switch (key) {
      case 'monitor': this.monitor = value; break
      case 'email': this.email = value; break
      case 'wp': this.wpNotifications = value; break
      case 'protect': this.protect = value; break
      case 'sso': this.sso = value; break
      case 'match': this.matchEmail = value; break
      case 'twoFactor': this.twoFactor = value; break
    }
    this.persist();
  }

  private async persist(): Promise<void> {
    if (this.site === undefined || !this.site.isWpCom) {
      return;
    }
    const current = this.currentValues();
    await JetpackSecuritySettingsApi.saveSecurityFields(this.site, current, this.remoteSnapshot);
    if (monitorFieldsDirty(current, this.remoteSnapshot)) {
      await JetpackSecuritySettingsApi.saveMonitorNotifications(this.site, current);
    }
    this.remoteSnapshot = copyJetpackSecuritySettingsValues(current);
  }
}

function monitorFieldsDirty(a: JetpackSecuritySettingsValues, b: JetpackSecuritySettingsValues): boolean {
  return a.monitor !== b.monitor || a.email_notifications !== b.email_notifications ||
    a.wp_note_notifications !== b.wp_note_notifications;
}