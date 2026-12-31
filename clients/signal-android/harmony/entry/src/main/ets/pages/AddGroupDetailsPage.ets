import { AddGroupDetailsPageViewModel } from './viewmodel/AddGroupDetailsPageViewModel';
import { AvatarPickerNewGroupNavParams, RecipientDisappearingMessagesNavParams } from './NavigationParams';

@Builder
export function AddGroupDetailsPageBuilder() {
  AddGroupDetailsPage()
}

@ComponentV2
export struct AddGroupDetailsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: AddGroupDetailsPageViewModel = new AddGroupDetailsPageViewModel();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
            Text($r('app.string.AddGroupDetailsFragment__name_this_group')).fontSize(20).layoutWeight(1)
          }.height(56).width('100%').padding({ left: 16, right: 16 })

          Scroll() {
            Column() {
              Row({ space: 16 }) {
                // TODO(data-layer): restore selected avatar from the avatar picker.
                Image($r('app.media.ic_camera_outline_24'))
                  .width(64).height(64).padding(20).borderRadius(32)
                  .onClick(() => {
                    const p: AvatarPickerNewGroupNavParams = { isNewGroup: true };
                    this.pathStack.pushPathByName('AvatarPickerPage', p);
                  })
                TextInput({ text: this.model.name, placeholder: $r('app.string.AddGroupDetailsFragment__group_name_required') })
                  .layoutWeight(1).onChange((value: string) => this.model.setName(value))
              }.padding({ left: 24, right: 24, top: 16, bottom: 16 }).width('100%')

              Row() {
                Image($r('app.media.symbol_timer_24')).width(24).height(24)
                Text($r('app.string.PrivacySettingsFragment__disappearing_messages')).layoutWeight(1).margin({ left: 16 })
              }.width('100%').padding(24).justifyContent(FlexAlign.Start)
              .onClick(() => {
                const p: RecipientDisappearingMessagesNavParams = { forCreateGroup: true };
                this.pathStack.pushPathByName('RecipientDisappearingMessagesPage', p);
              })

              Divider()
              Text($r('app.string.AddGroupDetailsFragment__members')).padding({ left: 24, right: 24, top: 16, bottom: 16 })
              // TODO(data-layer): resolve recipient_ids and show selected members.
              Text($r('app.string.AddGroupDetailsFragment__you_can_add_or_invite_friends_after_creating_this_group'))
                .padding({ left: 24, right: 24 })
            }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: 96 })
          }.layoutWeight(1).align(Alignment.TopStart)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)

        // TODO(data-layer): create the group and route to its conversation on success.
        Button($r('app.string.AddGroupDetailsFragment__create'))
          .enabled(this.model.canCreate()).margin({ right: 16, bottom: 16 })
          .onClick(() => { this.model.creating = true; })
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
