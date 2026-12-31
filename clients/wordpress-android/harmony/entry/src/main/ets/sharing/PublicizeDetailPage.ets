import { PublicizeConnectionModel } from './model/PublicizeModels';
import { PublicizeDetailPageViewModel } from './viewmodel/PublicizeDetailPageViewModel';

@Builder
export function PublicizeDetailPageBuilder() {
  PublicizeDetailPage()
}

@ComponentV2
export struct PublicizeDetailPage {
  @Param serviceId: string = '';
  @Param siteId: number = 0;
  @Param onConnect: () => void = () => {};
  @Param onReconnect: () => void = () => {};
  @Param onDisconnect: () => void = () => {};
  @Local private vm: PublicizeDetailPageViewModel = new PublicizeDetailPageViewModel();

  aboutToAppear(): void {
    this.vm.onConnect = () => { this.onConnect(); };
    this.vm.onReconnect = () => { this.onReconnect(); };
    this.vm.onDisconnect = () => { this.onDisconnect(); };
    this.vm.load(this.serviceId, this.siteId);
  }

  build() {
    Column() {
      if (this.vm.serviceMissing) {
        Text($r('app.string.error_generic')).padding(16)
      } else {
        Text(this.vm.service?.label ?? '').fontSize(20).fontWeight(FontWeight.Bold).padding(16)
        if (this.vm.showUnsupportedNotice) {
          Text($r('app.string.sharing_twitter_deprecation_notice_title'))
            .fontColor(Color.Green)
            .decoration({ type: TextDecorationType.Underline })
            .onClick(() => { this.vm.onLearnMore(); })
            .padding({ left: 16, right: 16 })
        }
        if (this.vm.connections.length > 0) {
          List() {
            // FOREACH-KEY: connection id keys publicize account rows
            ForEach(this.vm.connections, (c: PublicizeConnectionModel) => {
              ListItem() {
                Row() {
                  Text(c.externalName).layoutWeight(1)
                  Button(this.vm.connectionButtonLabel(c))
                    .onClick(() => { this.vm.onConnectionAction(c); })
                }.width('100%').padding(12)
              }
            }, (c: PublicizeConnectionModel) => `${c.connectionId}`)
          }.layoutWeight(1)
        }
        if (this.vm.showConnectArea) {
          Button(this.vm.connections.length > 0 ? 'Connect another account' : 'Connect')
            .margin(16)
            .onClick(() => { this.vm.onPrimaryConnectClick(); })
        }
      }
    }.width('100%').height('100%')
  }
}