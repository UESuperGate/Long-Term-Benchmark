import { GiftFlowRecipientListEntry } from './model/GiftFlowRecipientSelectionPage/GiftFlowRecipientListEntry'
import { GiftFlowRecipientSelectionPageViewModel } from './viewmodel/GiftFlowRecipientSelectionPageViewModel'
import { GiftFlowConfirmationNavParams } from './NavigationParams'

// GiftFlowRecipientSelectionFragment.kt:24-93 embeds MultiselectForwardFragment; MultiselectForwardScreen.kt:75-203.
@Builder
export function GiftFlowRecipientSelectionPageBuilder() {
  GiftFlowRecipientSelectionPage()
}

@ComponentV2
export struct GiftFlowRecipientSelectionPage {
  @Local private vm: GiftFlowRecipientSelectionPageViewModel = new GiftFlowRecipientSelectionPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private onRecipientSelected(entry: GiftFlowRecipientListEntry): void {
    if (!entry.recipientId) {
      return
    }
    if (!this.vm.recipientSelectable(entry.recipientId)) {
      // TODO(data-layer) Toast for ContactSearchError.CONTACT_NOT_SELECTABLE, MultiselectForwardFragment.kt:227-238.
      return
    }
    // GiftFlowRecipientSelectionFragment.kt:83-88 — activity GiftFlowViewModel + navigate to confirmation.
    // TODO(data-layer) GiftFlowViewModel.setSelectedContact(RecipientSearchKey).
    const confirmParams: GiftFlowConfirmationNavParams = {
      recipientId: entry.recipientId,
      recipientName: entry.name ?? '',
      recipientIsStory: entry.isStory === true
    }
    this.pathStack.pushPathByName('GiftFlowConfirmationPage', confirmParams)
  }

  @Builder
  private pageToolbar() {
    Row() {
      Image($r('app.media.symbol_arrow_start_24'))
        .width(24)
        .height(24)
        .onClick(() => {
          this.pathStack.pop()
        })
      Text($r('app.string.GiftFlowRecipientSelectionFragment__choose_recipient'))
        .fontSize(22)
        .fontColor($r('app.color.signal_colorOnSurface'))
        .margin({ left: 24 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private searchBar() {
    Column() {
      Row() {
        TextInput({
          text: this.vm.query,
          placeholder: $r('app.string.GiftFlowRecipientSelectionFragment__search')
        })
          .layoutWeight(1)
          .type(this.vm.usePhoneKeyboard ? InputType.PhoneNumber : InputType.Normal)
          .onChange((value: string) => {
            this.vm.setQuery(value)
          })
        if (this.vm.query.length > 0) {
          Image($r('app.media.symbol_x_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.vm.setQuery('')
            })
        } else {
          Image(this.vm.usePhoneKeyboard ? $r('app.media.symbol_keyboard_24') : $r('app.media.symbol_number_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.vm.toggleKeyboard()
            })
        }
      }
      .width('100%')
      .height(48)
      .padding({ left: 16, right: 12 })
      .borderRadius(28)
      .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private sectionHeader(header: Resource) {
    Text(header)
      .width('100%')
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.signal_colorOnSurface'))
      .padding({
        left: 16,
        right: 16,
        top: 16,
        bottom: 12
      })
  }

  @Builder
  private recipientRow(entry: GiftFlowRecipientListEntry) {
    Row() {
      Stack({ alignContent: Alignment.TopStart }) {
        Image($r('app.media.symbol_person_24'))
          .width(40)
          .height(40)
          .borderRadius(20)
        if (entry.isStory === true) {
          Row()
            .width(44)
            .height(44)
            .borderRadius(22)
            .borderWidth(2)
            .borderColor($r('app.color.signal_colorPrimary'))
            .hitTestBehavior(HitTestMode.None)
        }
      }
      .width(40)
      .height(40)
      .margin({ right: 16 })

      Text(entry.name ?? '')
        .fontSize(16)
        .fontColor($r('app.color.signal_colorOnSurface'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .width('100%')
    .constraintSize({ minHeight: 64 })
    .padding({ left: 16, right: 16 })
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.onRecipientSelected(entry)
    })
  }

  @Builder
  private recipientList() {
    Scroll() {
      Column() {
        ForEach(this.vm.listEntries(), (entry: GiftFlowRecipientListEntry) => {
          if (entry.kind === 'header') {
            this.sectionHeader(entry.headerString ?? $r('app.string.ContactsCursorLoader_contacts'))
          } else {
            this.recipientRow(entry)
          }
        }, (entry: GiftFlowRecipientListEntry) => `${entry.key}:${entry.name ?? ''}:${this.vm.query}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .layoutWeight(1)
    .align(Alignment.TopStart)
  }

  build() {
    NavDestination() {
      Column() {
        this.pageToolbar()
        Column() {
          this.searchBar()
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .alignItems(HorizontalAlign.Start)
        this.recipientList()
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}