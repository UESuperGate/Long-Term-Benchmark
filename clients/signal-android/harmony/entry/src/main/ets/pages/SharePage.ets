import { SharePageViewModel, SharePageParams, SharePageRecipient } from './viewmodel/SharePageViewModel'
import { MediaSendV3NavParams, ShareInterstitialNavParams } from './NavigationParams'

// ShareActivity.kt:83-149,191-297 and MultiselectForwardScreen.kt:50-185.
@Builder
export function SharePageBuilder() { SharePage() }

@ComponentV2
export struct SharePage {
  @Local vm: SharePageViewModel = new SharePageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private confirmSelection(): void {
    const selected: SharePageRecipient[] = this.vm.selectedRecipients()
    if (selected.length === 0 || this.vm.sendPending) { return }
    if (selected.length === 1 && !selected[0].isStory) {
      // ShareActivity.kt:241-272 builds a MainActivity conversation intent and finishes.
      // TODO(data-layer) Forward the resolved share payload and recipient id to MainPage conversation state.
      this.pathStack.clear()
      return
    }
    const names: string[] = selected.map((recipient: SharePageRecipient) => recipient.name)
    if (this.vm.payloadKind === 'text') {
      const interstitialParams: ShareInterstitialNavParams = { draftText: this.vm.draftText, recipients: names }
      this.pathStack.pushPathByName('ShareInterstitialPage', interstitialParams,
        (popInfo: PopInfo) => {
          if (popInfo.result === true) { this.pathStack.pop() }
        })
    } else if (this.vm.payloadKind === 'media') {
      const mediaParams: MediaSendV3NavParams = { mediaUris: this.vm.mediaUris, recipients: names }
      this.pathStack.pushPathByName('MediaSendV3Page', mediaParams,
        (popInfo: PopInfo) => {
          if (popInfo.result === true) { this.pathStack.pop() }
        })
    } else {
      // OVERLAY: SignalProgressDialog and MultiShareDialogsDialog after sending.
      this.vm.beginSend()
    }
  }

  @Builder
  private pageToolbar() {
    Row() {
      Image($r('app.media.symbol_arrow_start_24'))
        .width(24).height(24)
        .onClick(() => this.pathStack.pop())
      Text(this.vm.title.length > 0 ? this.vm.title : $r('app.string.MultiselectForwardFragment__share_with'))
        .fontSize(22)
        .fontColor($r('app.color.signal_colorOnSurface'))
        .margin({ left: 24 })
    }
    .width('100%').height(56)
    .padding({ left: 16, right: 16 })
    .justifyContent(FlexAlign.Start)
  }

  @Builder
  private recipientList() {
    Scroll() {
      Column() {
        ForEach(this.vm.visibleRecipients(), (recipient: SharePageRecipient) => {
          Row() {
            Image($r('app.media.symbol_person_24'))
              .width(40).height(40)
              .borderRadius(20)
              .margin({ right: 16 })
            Column() {
              Text(recipient.name)
                .fontSize(16)
                .fontColor($r('app.color.signal_colorOnSurface'))
              if (recipient.section.length > 0) {
                Text(recipient.section)
                  .fontSize(14)
                  .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            if (this.vm.selectedIds.includes(recipient.id)) {
              Image($r('app.media.symbol_check_24'))
                .width(24).height(24)
                .fillColor($r('app.color.signal_colorPrimary'))
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .onClick(() => this.vm.toggleRecipient(recipient.id))
        }, (recipient: SharePageRecipient) => `${recipient.id}:${recipient.name}:${recipient.section}:${this.vm.selectedIds.includes(recipient.id)}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').layoutWeight(1)
    .align(Alignment.TopStart)
  }

  @Builder
  private bottomBar() {
    if (this.vm.selectedCount() > 0) {
      Column() {
        Divider().strokeWidth(1).color($r('app.color.signal_colorOnSurface_12'))
        Row() {
          Text(this.vm.selectedNames())
            .fontSize(16)
            .fontColor($r('app.color.signal_colorOnSurface'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Button() {
            Image($r('app.media.symbol_send_fill_24')).width(24).height(24)
          }
          .width(48).height(48)
          .backgroundColor($r('app.color.signal_colorPrimary'))
          .enabled(!this.vm.sendPending)
          .onClick(() => this.confirmSelection())
        }
        .height(56)
        .padding({ left: 16, right: 16 })
        .justifyContent(FlexAlign.Start)
      }
      .width('100%')
      .padding({ bottom: 12 })
      .alignItems(HorizontalAlign.Start)
    }
  }

  build() {
    NavDestination() {
      Column() {
        this.pageToolbar()
        TextInput({ text: this.vm.query, placeholder: $r('app.string.RecipientSearchBar__search_name_or_number') })
          .height(48)
          .margin({ left: 16, right: 16, top: 12, bottom: 12 })
          .onChange((value: string) => this.vm.setQuery(value))
        if (this.vm.loadState === 'Loaded') {
          this.recipientList()
          this.bottomBar()
          if (this.vm.showProgress) {
            // ShareActivity.kt:322-329 shows delayed progress while MultiShareSender runs.
            LoadingProgress().width(32).height(32)
          }
        } else if (this.vm.loadState === 'Init') {
          LoadingProgress().width(32).height(32)
        } else {
          Text($r('app.string.ShareActivity__could_not_get_share_data_from_intent'))
            .fontColor($r('app.color.signal_colorOnSurface'))
        }
      }
      .width('100%').height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const param: SharePageParams = (ctx.pathInfo.param ?? {}) as SharePageParams
      this.vm.initialize(param)
      if (this.vm.loadState === 'Loaded' && this.vm.directShareTarget.length > 0) {
        // ShareActivity.kt:139-148 bypasses the selection screen for a direct-share target.
        // TODO(data-layer) Pass resolved share payload into the main conversation.
        this.pathStack.clear()
      }
    })
  }
}
