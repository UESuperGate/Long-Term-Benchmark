import { SingleContactSelectionPageViewModel } from './viewmodel/SingleContactSelectionPageViewModel';

@Builder
export function SingleContactSelectionPageBuilder() {
  SingleContactSelectionPage();
}

@ComponentV2
export struct SingleContactSelectionPage {
  @Local private model: SingleContactSelectionPageViewModel = new SingleContactSelectionPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_left_24'))
            .width(24).height(24)
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.NewConversationActivity__new_message'))
            .fontSize(22).margin({ left: 16 })
        }.width('100%').height(64).padding({ left: 16, right: 16 })

        Row() {
          TextInput({ text: this.model.query, placeholder: $r('app.string.RecipientSearchBar__search_name_or_number') })
            .layoutWeight(1)
            .type(this.model.usePhoneKeyboard ? InputType.PhoneNumber : InputType.Normal)
            .onChange((value: string) => this.model.setQuery(value))
          if (this.model.query.length > 0) {
            Image($r('app.media.ic_x_conversation_filter_24')).width(24).height(24)
              .onClick(() => this.model.setQuery(''))
          } else {
            Image(this.model.usePhoneKeyboard ? $r('app.media.ic_keyboard_24') : $r('app.media.ic_number_pad_conversation_filter_24'))
              .width(24).height(24).onClick(() => this.model.toggleKeyboard())
          }
        }.width('100%').height(44).padding({ left: 16, right: 6 })
          .margin({ top: 10, bottom: 10 })
          .backgroundColor($r('app.color.signal_colorSurfaceVariant')).borderRadius(32)

        // TODO(data-layer): load and filter contact and group recipients, then return selected_recipient.
        Column() {
          Text($r('app.string.contact_selection_group_activity__no_contacts')).fontSize(20)
        }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
