import { EditProfilePageViewModel } from './viewmodel/EditProfilePageViewModel';

@Builder
export function EditProfilePageBuilder() {
  EditProfilePage();
}

@ComponentV2
export struct EditProfilePage {
  @Local private model: EditProfilePageViewModel = new EditProfilePageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder
  profileRow(kind: string, route: string) {
    Row() {
      if (kind === 'name') {
        Text(this.model.profileName || $r('app.string.ManageProfileFragment_profile_name')).layoutWeight(1).fontSize(16);
      } else if (kind === 'about') {
        Text(this.model.about || $r('app.string.ManageProfileFragment_about')).layoutWeight(1).fontSize(16);
      } else if (kind === 'badges') {
        Text($r('app.string.EditProfileScreen__badges')).layoutWeight(1).fontSize(16);
      } else if (kind === 'username') {
        Text(this.model.username || $r('app.string.ManageProfileFragment_username')).layoutWeight(1).fontSize(16);
      } else {
        Text($r('app.string.ManageProfileFragment_link_setting_text')).layoutWeight(1).fontSize(16);
      }
    }
    .justifyContent(FlexAlign.Start).width('100%').constraintSize({ minHeight: 56 }).padding({ left: 24, right: 24 })
    .opacity(this.model.canEdit ? 1 : 0.4)
    .onClick(() => { if (this.model.canEdit) { this.pathStack.pushPathByName(route, null); } });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).onClick(() => this.pathStack.pop());
          Text($r('app.string.EditProfileScreen__profile')).fontSize(20).margin({ left: 24 });
        }.width('100%').height(56).padding({ left: 16, right: 16 });
        Scroll() {
          Column() {
            Image($r('app.media.ic_profile_outline_40')).width(80).height(80).margin({ top: 16 })
              .onClick(() => this.pathStack.pushPathByName('AvatarPreviewPage', null));
            Button($r('app.string.ManageProfileFragment__edit_photo')).margin({ top: 16 })
              .enabled(this.model.canEdit)
              .onClick(() => this.pathStack.pushPathByName('AvatarPickerPage', null));
            Column() {
              this.profileRow('name', 'EditProfileNamePage');
              this.profileRow('about', 'EditAboutPage');
              this.profileRow('badges', 'BadgesOverviewPage');
              Text($r('app.string.CreateProfileActivity_signal_profiles_are_end_to_end_encrypted'))
                .fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%')
                .padding({ left: 24, right: 24, top: 8, bottom: 16 });
              Divider();
              this.profileRow('username', 'UsernameEditPage');
              if (this.model.username.length > 0) {
                this.profileRow('link', 'UsernameLinkSettingsPage');
              }
            }.width('100%').margin({ top: 20 });
          }.width('100%');
        }.layoutWeight(1).align(Alignment.TopStart);
      }.width('100%').height('100%');
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_colorSurface'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; });
  }
}
