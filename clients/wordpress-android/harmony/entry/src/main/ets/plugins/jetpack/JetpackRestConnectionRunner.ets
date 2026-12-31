import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpHttpMethod, WpHttpRequestOptions } from '../../connectivity/model/WpNetworkTypes';
import { WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import { WpComAuthProvider } from '../../connectivity/WpComAuthProvider';
import { wpComV11RestClient } from '../../connectivity/WpComV11RestClient';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { JetpackSiteSnapshot, SiteRepository } from '../../sites/repository/SiteRepository';
import { JetpackTunnelRestBody } from './JetpackInstallService';

const STEP_TIMEOUT_MS = 45000;

export type RestStepResult = 'completed' | 'failed' | 'retry_login';

interface JetpackConnectionRegisterBody {
  from: string;
  plugin_slug: string;
}

interface WpPluginStatusBody {
  status: string;
}

interface WpPluginInstallBody {
  slug: string;
  status: string;
}

interface JetpackStatsModuleBody {
  active: boolean;
}

export class JetpackRestConnectionRunner {
  private site: JetpackSiteSnapshot;

  constructor(site: JetpackSiteSnapshot) {
    this.site = site;
  }

  private async withTimeout<T>(work: Promise<T>): Promise<T> {
    return await Promise.race([
      work,
      new Promise<T>((_, reject) => setTimeout(() => reject(new Error('timeout')), STEP_TIMEOUT_MS))
    ]);
  }

  async runLoginStep(): Promise<RestStepResult> {
    if (AccountSessionStore.isSignedIn() && (this.site.isUsingWpComRestApi || this.site.isWpCom)) {
      await new Promise<void>((resolve) => setTimeout(resolve, 1000));
      return 'completed';
    }
    if (!AccountSessionStore.isSignedIn()) {
      return 'retry_login';
    }
    return 'completed';
  }

  async runInstallStep(): Promise<RestStepResult> {
    try {
      const ok = await this.withTimeout(JetpackInstallServiceInstall(this.site));
      return ok ? 'completed' : 'failed';
    } catch (_) {
      return 'failed';
    }
  }

  async runConnectSiteStep(): Promise<RestStepResult> {
    const transport = WpHttpTransport.getShared();
    const root = WpApiRootResolver.resolveApiRootUrl(this.site);
    const auth = WpComAuthProvider.resolveSelfHostedBasicAuth(this.site.apiRestUsername, this.site.apiRestPassword);
    try {
      const getConnection: WpHttpRequestOptions = {
        method: WpHttpMethod.GET,
        url: `${root}/jetpack/v4/connection`,
        auth
      };
      const active = await this.withTimeout(transport.execute(getConnection));
      if (active.statusCode >= 200 && active.statusCode < 300) {
        const body = JSON.parse(active.body) as Record<string, Object>;
        if (body['isActive'] === true) {
          return 'completed';
        }
      }
      const registerPayload: JetpackConnectionRegisterBody = { from: 'jetpack-android-app', plugin_slug: 'jetpack' };
      const registerReq: WpHttpRequestOptions = {
        method: WpHttpMethod.POST,
        url: `${root}/jetpack/v4/connection/register`,
        body: registerPayload,
        auth
      };
      const register = await transport.execute(registerReq);
      if (register.statusCode === 401) {
        await AccountSessionStore.clearAccessToken();
        return 'retry_login';
      }
      return register.statusCode >= 200 && register.statusCode < 300 ? 'completed' : 'failed';
    } catch (_) {
      return 'failed';
    }
  }

  async runConnectUserStep(): Promise<RestStepResult> {
    if (!AccountSessionStore.isSignedIn()) {
      return 'failed';
    }
    return 'completed';
  }

  async runFinalizeStep(): Promise<RestStepResult> {
    if (this.site.siteId <= 0) {
      return 'failed';
    }
    try {
      const statsJson: JetpackStatsModuleBody = { active: true };
      const tunnelBody: JetpackTunnelRestBody = {
        path: '/jetpack/v4/module/stats/active/&_method=post',
        json: 'true',
        body: JSON.stringify(statsJson)
      };
      await this.withTimeout(wpComV11RestClient.postV11(`jetpack-blogs/${this.site.siteId}/rest-api/`, tunnelBody));
      const refreshed = await SiteRepository.refreshSite(this.site);
      return refreshed.hasStatsModule ? 'completed' : 'failed';
    } catch (_) {
      return 'failed';
    }
  }
}

async function JetpackInstallServiceInstall(site: JetpackSiteSnapshot): Promise<boolean> {
  const transport = WpHttpTransport.getShared();
  const root = WpApiRootResolver.resolveApiRootUrl(site);
  const auth = WpComAuthProvider.resolveSelfHostedBasicAuth(site.apiRestUsername, site.apiRestPassword);
  const listReq: WpHttpRequestOptions = {
    method: WpHttpMethod.GET,
    url: `${root}/wp/v2/plugins?context=edit&search=jetpack`,
    auth
  };
  const list = await transport.execute(listReq);
  if (list.statusCode === 401) {
    await AccountSessionStore.clearAccessToken();
    return false;
  }
  if (list.statusCode >= 200 && list.statusCode < 300) {
    try {
      const rows = JSON.parse(list.body) as Object[];
      for (let i = 0; i < rows.length; i++) {
        const row = rows[i] as Record<string, Object>;
        const status = String(row['status'] ?? '');
        if (status === 'active' || status === 'network-active') {
          return true;
        }
        if (status === 'inactive') {
          const slug = String(row['plugin'] ?? 'jetpack/jetpack');
          const activateBody: WpPluginStatusBody = { status: 'active' };
          const activateReq: WpHttpRequestOptions = {
            method: WpHttpMethod.POST,
            url: `${root}/wp/v2/plugins/${encodeURIComponent(slug)}`,
            body: activateBody,
            auth
          };
          const activate = await transport.execute(activateReq);
          return activate.statusCode >= 200 && activate.statusCode < 300;
        }
      }
    } catch (_) {
    }
  }
  const installBody: WpPluginInstallBody = { slug: 'jetpack', status: 'active' };
  const installReq: WpHttpRequestOptions = {
    method: WpHttpMethod.POST,
    url: `${root}/wp/v2/plugins`,
    body: installBody,
    auth
  };
  const install = await transport.execute(installReq);
  return install.statusCode >= 200 && install.statusCode < 300;
}