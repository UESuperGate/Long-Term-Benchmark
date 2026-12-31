import { EditProxyPageViewModel } from './viewmodel/EditProxyPageViewModel';

@Builder
export function EditProxyPageBuilder() { EditProxyPage(); }

@ComponentV2
export struct EditProxyPage {
  @Local private model: EditProxyPageViewModel = new EditProxyPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Image($r('app.media.symbol_arrow_start_24')).width(24).height(24)
              .onClick(() => { this.pathStack.pop(); })
            Text($r('app.string.preferences_use_proxy')).fontSize(20).margin({ left: 16 })
          }.width('100%').height(56).padding({ left: 16, right: 16 })
          Row() {
            Column() {
              Text($r('app.string.preferences_use_proxy'))
              Text($r('app.string.preferences_only_use_a_proxy_if'))
                .fontColor($r('app.color.signal_text_secondary'))
              // UNWIRED: EditProxyFragment.java:100 — open the support article via a platform browser.
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.model.enabled })
              .onChange((checked: boolean) => { this.model.toggle(checked); })
          }.width('100%').padding({ left: 16, right: 16 })
          Text($r('app.string.preferences_proxy_address'))
            .fontColor($r('app.color.signal_accent_primary')).margin({ top: 25, left: 16, right: 16 })
            .opacity(this.model.enabled ? 1 : 0.5)
          TextInput({ text: this.model.host, placeholder: $r('app.string.preferences_enter_proxy_address') })
            .enabled(this.model.enabled).opacity(this.model.enabled ? 1 : 0.5)
            .margin({ left: 16, right: 16 })
            .onChange((value: string) => { this.model.host = value; })
          if (this.model.enabled && this.model.host === this.model.savedHost && this.model.status.length > 0) {
            Text(this.model.status).fontColor($r('app.color.signal_text_secondary'))
              .margin({ top: 4, left: 16, right: 16 })
          }
          Row({ space: 10 }) {
            Image($r('app.media.symbol_share_android_24')).width(24).height(24)
            Text($r('app.string.preferences_share'))
          }.padding({ left: 13, right: 13, top: 10, bottom: 10 })
          .margin({ top: 19, left: 16, right: 16 })
          .opacity(this.model.enabled && this.model.host.length > 0 ? 1 : 0.5)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        Button($r('app.string.preferences_save')).margin({ right: 32, bottom: 32 })
          .enabled(this.model.enabled && !this.model.saving)
          .opacity(this.model.enabled ? 1 : 0.5)
          .onClick(() => { this.model.save(); })
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
