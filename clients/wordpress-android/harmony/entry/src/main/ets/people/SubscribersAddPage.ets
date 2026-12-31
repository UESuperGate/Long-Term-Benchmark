import { SubscribersAddPageViewModel } from './viewmodel/SubscribersAddPageViewModel'
import { SelectedSiteStore } from '../persistence/SelectedSiteStore'
import { SubscribersApi } from './data/SubscribersApi'

@Builder
export function SubscribersAddPageBuilder() { SubscribersAddPage() }

// The host owns the app bar, request and the progress lifecycle.
@ComponentV2
export struct SubscribersAddContent {
  @Param showProgress: boolean = false
  @Event onSubmit: (emails: string[]) => void = () => {}
  @Event onCancel: () => void = () => {}
  @Local private vm: SubscribersAddPageViewModel = new SubscribersAddPageViewModel()

  private submit(): void {
    if (this.vm.isValid()) this.onSubmit(this.vm.emails())
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text($r('app.string.subscribers_add_email_hint')).fontSize(14)
        TextArea({ text: this.vm.entry, placeholder: $r('app.string.subscribers_add_email_hint') })
          .width('100%')
          .backgroundColor($r('sys.color.background_primary'))
          .border({ width: 1, color: $r('sys.color.font_secondary') })
          .onChange((text: string) => { this.vm.entry = text })
          .onSubmit(() => { this.submit() })
        Text($r('app.string.subscribers_add_disclosure')).fontSize(14)
        if (this.showProgress) {
          Row() { LoadingProgress().width(48).height(48) }
            .width('100%').justifyContent(FlexAlign.Center)
        } else {
          Row({ space: 16 }) {
            Button($r('app.string.cancel'))
              .layoutWeight(1)
              .type(ButtonType.Capsule)
              .onClick(() => { this.onCancel() })
            Button($r('app.string.send'))
              .layoutWeight(1)
              .enabled(this.vm.isValid())
              .onClick(() => { this.submit() })
          }.width('100%')
        }
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart)
  }
}

@ComponentV2
export struct SubscribersAddPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private requestUnavailable: boolean = false
  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => this.pathStack.pop())
          Text($r('app.string.subscribers_add_subscribers')).fontSize(20).layoutWeight(1)
        }.width('100%')
        if (this.requestUnavailable) {
          Text($r('app.string.subscribers_add_failed'))
        }
        SubscribersAddContent({
          onCancel: () => this.pathStack.pop(),
          onSubmit: async (emails: string[]) => {
            const siteId = await SelectedSiteStore.getRemoteSiteId();
            const uploadId = await SubscribersApi.addSubscribers(siteId, emails);
            if (uploadId === 0) {
              this.requestUnavailable = true;
            } else {
              this.pathStack.pop();
            }
          }
        })
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('sys.color.background_primary'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
