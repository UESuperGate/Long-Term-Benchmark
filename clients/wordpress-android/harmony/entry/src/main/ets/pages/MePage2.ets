import { MePageViewModel } from './viewmodel/MePageViewModel';

@ComponentV2
export struct MePage2 {
  @Event onNavigate: (name: string) => void = () => {};
  @Local private vm: MePageViewModel = new MePageViewModel();

  aboutToAppear(): void {
    void this.vm.refresh();
  }

  @Builder private row(label: Resource, route: string) {
    Column() {
      Row() { Text(label).layoutWeight(1) }.width('100%').padding(16).onClick(() => this.onNavigate(route))
      Divider()
    }.width('100%')
  }

  build() {
    Scroll() {
      Column() {
        if (this.vm.loggedIn) {
          Column({ space: 4 }) {
            Image($r('app.media.ic_person_outlined')).width(72).height(72).borderRadius(36)
            Text(this.vm.displayName.length > 0 ? this.vm.displayName : this.vm.username).fontWeight(FontWeight.Bold)
            Text(this.vm.username)
          }.width('100%').padding(24)
          this.row($r('app.string.account_settings'), 'AccountSettingsPage')
          if (this.vm.showQr) { this.row($r('app.string.me_btn_scan_login_code'), 'QRCodeAuthPage') }
        }
        this.row($r('app.string.me_btn_app_settings'), 'AppSettingsPage')
        this.row($r('app.string.experimental_features_screen_title'), 'ExperimentalFeaturesPage')
        this.row($r('app.string.me_btn_help_and_support'), 'SupportPage')
        this.row($r('app.string.me_btn_about'), 'UnifiedAboutPage')
        Row() {
          if (this.vm.loggedIn) { Text($r('app.string.me_disconnect_from_wordpress_com')).layoutWeight(1) }
          else { Text($r('app.string.me_connect_to_wordpress_com')).layoutWeight(1) }
        }.width('100%').padding(16).onClick(() => {
          if (this.vm.loggedIn) {
            void this.vm.disconnect();
          } else {
            this.onNavigate('LoginShell');
          }
        })
        Divider()
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart)
  }
}