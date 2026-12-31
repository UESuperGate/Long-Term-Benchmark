import { promptAction } from '@kit.ArkUI';
import { common, Want } from '@kit.AbilityKit';
import { PublicizeActions } from '../PublicizeActions';
import {
  PublicizeActionCompleted,
  PublicizeChooseAccountRequest,
  publicizeEventHub
} from '../PublicizeEvents';
import {
  FACEBOOK_SERVICE_ID,
  GOOGLE_PLUS_SERVICE_ID,
  PublicizeConnectionModel,
  PublicizeServiceModel
} from '../model/PublicizeModels';
import { publicizeStore } from '../data/PublicizeStore';
import { SiteRepository } from '../../sites/repository/SiteRepository';
import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';

export type PublicizeHostScreen = 'list' | 'detail' | 'webview' | 'buttons';

@ObservedV2
export class PublicizeListHostViewModel {
  @Trace screen: PublicizeHostScreen = 'list';
  @Trace title: string = 'Sharing';
  @Trace selectedServiceId: string = '';
  @Trace selectedConnectionId: number = 0;
  @Trace disconnectConfirmVisible: boolean = false;
  @Trace webConnectConfirmVisible: boolean = false;
  @Trace errorDialogVisible: boolean = false;
  @Trace errorMessage: string = '';
  @Trace progressVisible: boolean = false;
  @Trace pendingConnection: PublicizeConnectionModel | undefined = undefined;
  @Trace pendingWebServiceLabel: string = '';

  siteId: number = 0;
  onFinishHost: () => void = () => {};
  onReloadList: () => void = () => {};
  onReloadDetail: () => void = () => {};

  private eventListener = (event: PublicizeActionCompleted | PublicizeChooseAccountRequest): void => {
    if (event instanceof PublicizeChooseAccountRequest) {
      this.progressVisible = false;
      return;
    }
    this.progressVisible = false;
    if (event.action === 'RECONNECT') {
      return;
    }
    if (this.screen === 'webview') {
      this.screen = 'detail';
    }
    if (event.success) {
      this.onReloadList();
      this.onReloadDetail();
    } else {
      this.errorMessage = 'Connection failed';
      this.errorDialogVisible = true;
    }
  };

  subscribe(): void {
    publicizeEventHub.subscribe(this.eventListener);
  }

  unsubscribe(): void {
    publicizeEventHub.unsubscribe(this.eventListener);
  }

  async bootstrap(): Promise<void> {
    const site = SiteRepository.getSelectedSite();
    if (site === undefined || site.siteId <= 0) {
      await promptAction.showToast({ message: $r('app.string.blog_not_found') });
      this.onFinishHost();
      return;
    }
    this.siteId = site.siteId;
  }

  openService(serviceId: string): void {
    this.selectedServiceId = serviceId;
    this.screen = 'detail';
    const svc = publicizeStore.getServiceById(serviceId);
    this.title = svc?.label ?? serviceId;
  }

  openManageButtons(): void {
    this.screen = 'buttons';
    this.title = 'Buttons';
  }

  handleBack(): boolean {
    if (this.screen === 'list') {
      this.onFinishHost();
      return true;
    }
    if (this.screen === 'detail') {
      this.screen = 'list';
      this.title = 'Sharing';
      return true;
    }
    if (this.screen === 'webview' || this.screen === 'buttons') {
      this.screen = this.screen === 'buttons' ? 'list' : 'detail';
      return true;
    }
    return false;
  }

  requestConnect(serviceId: string): void {
    const service = publicizeStore.getServiceById(serviceId);
    if (service === undefined) {
      return;
    }
    if (service.id === FACEBOOK_SERVICE_ID) {
      this.pendingWebServiceLabel = service.label;
      this.webConnectConfirmVisible = true;
      return;
    }
    this.openWebView(service, 0);
  }

  async requestReconnect(serviceId: string, connectionId: number): Promise<void> {
    const userId = await SelectedSiteStore.getCurrentUserId();
    const connections = publicizeStore.getConnectionsForSiteUserService(this.siteId, userId, serviceId);
    let target: PublicizeConnectionModel | undefined = undefined;
    for (let i = 0; i < connections.length; i++) {
      if (connections[i].connectionId === connectionId) {
        target = connections[i];
        break;
      }
    }
    const service = publicizeStore.getServiceById(serviceId);
    if (service === undefined || target === undefined) {
      return;
    }
    if (service.id === FACEBOOK_SERVICE_ID) {
      this.pendingWebServiceLabel = service.label;
      this.webConnectConfirmVisible = true;
      return;
    }
    PublicizeActions.reconnect(target);
    this.openWebView(service, connectionId);
  }

  requestDisconnect(connection: PublicizeConnectionModel): void {
    this.pendingConnection = connection;
    this.disconnectConfirmVisible = true;
  }

  async confirmDisconnect(): Promise<void> {
    if (this.pendingConnection !== undefined) {
      const conn = this.pendingConnection;
      await PublicizeActions.disconnect(conn);
      if (conn.serviceId === GOOGLE_PLUS_SERVICE_ID) {
        this.screen = 'list';
      } else {
        this.onReloadDetail();
      }
    }
    this.disconnectConfirmVisible = false;
    this.pendingConnection = undefined;
  }

  openWebView(service: PublicizeServiceModel, connectionId: number): void {
    this.selectedServiceId = service.id;
    this.selectedConnectionId = connectionId;
    this.screen = 'webview';
    this.title = service.label;
  }

  async openFacebookWeb(uiContext: common.UIAbilityContext): Promise<void> {
    const site = SiteRepository.getSelectedSite();
    if (site === undefined) {
      return;
    }
    const slug = site.url.replace(/^https?:\/\//, '').replace(/\/$/, '');
    const url = `https://wordpress.com/marketing/connections/${slug}`;
    const want: Want = { action: 'ohos.want.action.viewData', entities: ['entity.system.browsable'], uri: url };
    await uiContext.startAbility(want);
    this.webConnectConfirmVisible = false;
  }

  async onWebViewVerified(serviceId: string): Promise<void> {
    this.progressVisible = true;
    const userId = await SelectedSiteStore.getCurrentUserId();
    PublicizeActions.connect(this.siteId, serviceId, userId);
  }
}