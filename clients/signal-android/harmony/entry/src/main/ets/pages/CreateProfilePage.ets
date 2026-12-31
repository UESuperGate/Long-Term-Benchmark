import { CreateProfilePageViewModel } from './viewmodel/CreateProfilePageViewModel';

@Builder
export function CreateProfilePageBuilder() {
  CreateProfilePage();
}

@ComponentV2
export struct CreateProfilePage {
  @Local private model: CreateProfilePageViewModel = new CreateProfilePageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            Text($r('app.string.CreateProfileActivity_set_up_your_profile'))
              .fontSize(24).margin({ top: 32 }).width('100%');
            Text($r('app.string.ProfileCreateFragment__profiles_are_visible_to_contacts_and_people_you_message'))
              .fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
              .margin({ top: 11, bottom: 16 });
            // TODO(data-layer): display the selected avatar and avatar background color.
            Image($r('app.media.ic_profile_outline_40'))
              .width(72).height(72).margin({ top: 16 })
              .onClick(() => this.pathStack.pushPathByName('AvatarPickerPage', null));
            Text(`${this.model.givenName} ${this.model.familyName}`.trim()).margin({ top: 8 });
            TextInput({ placeholder: $r('app.string.CreateProfileActivity_first_name_required'), text: this.model.givenName })
              .maxLength(26).margin({ top: 13 })
              .onChange((value: string) => { this.model.givenName = value; });
            TextInput({ placeholder: $r('app.string.CreateProfileActivity_last_name_optional'), text: this.model.familyName })
              .maxLength(26).margin({ top: 13 })
              .onChange((value: string) => { this.model.familyName = value; });
            Column() {
              Text($r('app.string.ProfileCreateFragment__who_can_find_me')).width('100%');
              Text($r('app.string.PhoneNumberPrivacy_everyone')).width('100%')
                .fontColor($r('app.color.signal_colorOnSurfaceVariant'));
            }.alignItems(HorizontalAlign.Start).width('100%').constraintSize({ minHeight: 72 })
              .margin({ top: 23 })
              .onClick(() => this.pathStack.pushPathByName('WhoCanFindMeByPhoneNumberPage', null));
          }.width('100%').padding({ left: 24, right: 24 });
        }.layoutWeight(1).align(Alignment.TopStart);
        Row() {
          // TODO(data-layer): submit profile and navigate only after a successful upload.
          Button($r('app.string.CreateProfileActivity_next')).height(50)
            .enabled(this.model.isValid());
        }.width('100%').justifyContent(FlexAlign.End).padding({ left: 32, right: 24, top: 16, bottom: 10 });
      }.height('100%').width('100%');
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_colorSurface'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; });
  }
}
