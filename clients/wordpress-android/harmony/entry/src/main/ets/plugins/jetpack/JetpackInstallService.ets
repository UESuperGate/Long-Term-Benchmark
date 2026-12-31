import { wpComV11RestClient } from '../../connectivity/WpComV11RestClient';
import { JetpackSiteSnapshot, SiteRepository } from '../../sites/repository/SiteRepository';

const SITE_IS_JETPACK = 'SITE_IS_JETPACK';
const BLOCKING = new Set([
  'FORBIDDEN', 'INSTALL_FAILURE', 'INSTALL_RESPONSE_ERROR', 'LOGIN_FAILURE', 'INVALID_CREDENTIALS',
  'ACTIVATION_ON_INSTALL_FAILURE', 'ACTIVATION_RESPONSE_ERROR', 'ACTIVATION_FAILURE'
]);

export interface RemoteInstallSuccessOutcome {
  kind: 'success';
}

export interface RemoteInstallAlreadyJetpackOutcome {
  kind: 'already_jetpack';
}

export interface RemoteInstallManualInstallOutcome {
  kind: 'manual_install';
}

export interface RemoteInstallErrorOutcome {
  kind: 'error';
}

export type RemoteInstallOutcome =
  | RemoteInstallSuccessOutcome
  | RemoteInstallAlreadyJetpackOutcome
  | RemoteInstallManualInstallOutcome
  | RemoteInstallErrorOutcome;

interface JetpackRemoteInstallBody {
  user: string;
  password: string;
}

export interface JetpackTunnelRestBody {
  path: string;
  json: string;
  body: string;
}

interface JetpackPluginInstallJson {
  slug: string;
  status: string;
}

interface JetpackPluginActivateJson {
  status: string;
}

export class JetpackInstallService {
  static async remoteInstall(site: JetpackSiteSnapshot): Promise<RemoteInstallOutcome> {
    if (site.url.length === 0) {
      const errorOutcome: RemoteInstallErrorOutcome = { kind: 'error' };
      return errorOutcome;
    }
    const encoded = encodeURIComponent(site.url);
    const creds: JetpackRemoteInstallBody = { user: site.username, password: site.password };
    const body = JSON.stringify(creds);
    const response = await wpComV11RestClient.postV1(`jetpack-install/${encoded}/`, body);
    let outcome: RemoteInstallOutcome = { kind: 'error' } as RemoteInstallErrorOutcome;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        const payload = JSON.parse(response.body) as Record<string, Object>;
        if (payload['status'] === true) {
          const successOutcome: RemoteInstallSuccessOutcome = { kind: 'success' };
          outcome = successOutcome;
        }
      } catch (_) {
      }
    } else {
      try {
        const err = JSON.parse(response.body) as Record<string, Object>;
        const code = String(err['error'] ?? err['code'] ?? '');
        if (code === SITE_IS_JETPACK) {
          const alreadyOutcome: RemoteInstallAlreadyJetpackOutcome = { kind: 'already_jetpack' };
          outcome = alreadyOutcome;
        } else if (BLOCKING.has(code)) {
          const manualOutcome: RemoteInstallManualInstallOutcome = { kind: 'manual_install' };
          outcome = manualOutcome;
        }
      } catch (_) {
      }
    }
    const refreshed = await SiteRepository.refreshSite(site);
    if (refreshed.isJetpackInstalled && outcome.kind === 'error') {
      const successOutcome: RemoteInstallSuccessOutcome = { kind: 'success' };
      return successOutcome;
    }
    return outcome;
  }

  static async installFullJetpackPlugin(site: JetpackSiteSnapshot): Promise<boolean> {
    if (site.siteId <= 0) {
      return false;
    }
    const installJson: JetpackPluginInstallJson = { slug: 'jetpack', status: 'active' };
    const tunnelBody: JetpackTunnelRestBody = {
      path: 'wp/v2/plugins/&_method=post',
      json: 'true',
      body: JSON.stringify(installJson)
    };
    let response = await wpComV11RestClient.postV11(`jetpack-blogs/${site.siteId}/rest-api/`, tunnelBody);
    if (response.statusCode >= 400) {
      const activateJson: JetpackPluginActivateJson = { status: 'active' };
      const activateBody: JetpackTunnelRestBody = {
        path: 'wp/v2/plugins/jetpack/jetpack&_method=post',
        json: 'true',
        body: JSON.stringify(activateJson)
      };
      response = await wpComV11RestClient.postV11(`jetpack-blogs/${site.siteId}/rest-api/`, activateBody);
    }
    const refreshed = await SiteRepository.refreshSite(site);
    return refreshed.isJetpackInstalled && refreshed.isJetpackConnected;
  }
}