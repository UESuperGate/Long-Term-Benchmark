import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { PublicizeButtonPrefsPage } from './PublicizeButtonPrefsPage';
import { PublicizeDetailPage } from './PublicizeDetailPage';
import { PublicizeListPage2 } from './PublicizeListPage2';
import { PublicizeWebViewPage } from './PublicizeWebViewPage';
import { PublicizeListHostViewModel } from './viewmodel/PublicizeListHostViewModel';
import { PublicizeListPage2ViewModel } from './viewmodel/PublicizeListPage2ViewModel';
import { publicizeStore } from './data/PublicizeStore';
import { PublicizeActions } from './PublicizeActions';

@Builder
export function PublicizeListPageBuilder() {
  PublicizeListPage()
}

@ComponentV2
export struct PublicizeListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private hostVm: PublicizeListHostViewModel = new PublicizeListHostViewModel();
  @Local private listVm: PublicizeListPage2ViewModel = new PublicizeListPage2ViewModel();

  aboutToAppear(): void {
    this.hostVm.onReloadList = () => { this.listVm.syncRemote(); };
    this.hostVm.onReloadDetail = () => { };
    this.hostVm.onFinishHost = () => { this.pathStack.pop(); };
    this.hostVm.subscribe();
    this.hostVm.bootstrap().then(() => {
      this.listVm.refreshFromLocal();
      this.listVm.syncRemote();
    });
  }

  aboutToDisappear(): void {
    this.hostVm.unsubscribe();
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('<').fontSize(22).padding(12).onClick(() => { this.hostVm.handleBack(); })
          Text(this.hostVm.title).fontSize(18).layoutWeight(1)
        }.width('100%')
        if (this.hostVm.screen === 'list') {
          PublicizeListPage2({
            hostVm: this.listVm,
            onService: (serviceId: string) => { this.hostVm.openService(serviceId); },
            onManage: () => { this.hostVm.openManageButtons(); },
            onNotice: () => {
              if (this.listVm.showTwitterNotice) {
                this.hostVm.openService('twitter');
              }
            },
            onNoticeLink: () => {
              // TODO wiring: open support URL
            }
          })
        } else if (this.hostVm.screen === 'detail') {
          PublicizeDetailPage({
            serviceId: this.hostVm.selectedServiceId,
            siteId: this.hostVm.siteId,
            onConnect: () => { this.hostVm.requestConnect(this.hostVm.selectedServiceId); },
            onReconnect: () => { this.hostVm.requestReconnect(this.hostVm.selectedServiceId, 0); },
            onDisconnect: () => {
              const userConnections = publicizeStore.getConnectionsForSiteUserService(
                this.hostVm.siteId, 0, this.hostVm.selectedServiceId);
              if (userConnections.length > 0) {
                this.hostVm.requestDisconnect(userConnections[0]);
              }
            }
          })
        } else if (this.hostVm.screen === 'buttons') {
          PublicizeButtonPrefsPage({
            siteId: this.hostVm.siteId,
            onClose: () => { this.hostVm.handleBack(); }
          })
        } else if (this.hostVm.screen === 'webview') {
          PublicizeWebViewPage({
            serviceId: this.hostVm.selectedServiceId,
            connectionId: this.hostVm.selectedConnectionId,
            onVerify: (serviceId: string, denied: boolean) => {
              if (denied) {
                promptAction.showToast({ message: 'Denied' });
                this.hostVm.handleBack();
                return;
              }
              this.hostVm.onWebViewVerified(serviceId);
            },
            onClose: () => { this.hostVm.handleBack(); }
          })
        }
        if (this.hostVm.disconnectConfirmVisible) {
          Column() {
            Text($r('app.string.dlg_confirm_publicize_disconnect'))
            Row() {
              Button('Cancel').onClick(() => { this.hostVm.disconnectConfirmVisible = false; })
              Button('OK').onClick(() => { this.hostVm.confirmDisconnect(); })
            }
          }.padding(16).backgroundColor(Color.White)
        }
        if (this.hostVm.webConnectConfirmVisible) {
          Column() {
            Text(this.hostVm.pendingWebServiceLabel)
            Button('Open browser')
              .onClick(() => {
                const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
                if (ctx !== undefined) {
                  this.hostVm.openFacebookWeb(ctx);
                }
              })
            Button('Cancel').onClick(() => { this.hostVm.webConnectConfirmVisible = false; })
          }.padding(16)
        }
        if (this.hostVm.progressVisible) {
          LoadingProgress().width(48).height(48)
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      return this.hostVm.handleBack();
    })
  }
}