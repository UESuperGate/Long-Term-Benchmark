import { LoginSiteApplicationPasswordPageViewModel } from './viewmodel/LoginSiteApplicationPasswordPageViewModel';

@ComponentV2
export struct LoginSiteApplicationPasswordPage {
  @Event onNavigate: (name: string) => void = () => {};
  @Event onDiscover: (address: string) => void = () => {};
  @Event onCancelDiscovery: () => void = () => {};
  @Event onClearError: () => void = () => {};
  @Param isLoading: boolean = false;
  @Param errorMessage: string = '';
  @Local private vm: LoginSiteApplicationPasswordPageViewModel = new LoginSiteApplicationPasswordPageViewModel();

  private submitAddress(): void {
    if (this.vm.isValid() && !this.isLoading) {
      this.onDiscover(this.vm.cleanedAddress());
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        Row() {
          Button({ type: ButtonType.Normal }) {
            Text('‹').fontSize(36).fontColor($r('app.color.gray_100'))
          }
          .backgroundColor(Color.Transparent).width(48).height(56)
          .onClick(() => this.onNavigate('LoginPrologueRevampedPage'))
          Text($r('app.string.log_in')).fontSize(22).fontColor($r('app.color.gray_100')).layoutWeight(1)
          Button({ type: ButtonType.Normal }) {
            Text('?').fontSize(24).fontColor($r('app.color.gray_70'))
          }
          .backgroundColor(Color.Transparent).width(48).height(56)
          .onClick(() => this.onNavigate('HelpPage'))
        }.width('100%').height(56)
        Scroll() {
          Column() {
            Text($r('app.string.enter_site_address'))
              .fontSize(16).fontColor($r('app.color.gray_100'))
              .width('100%').margin({ top: 16, bottom: 24 })
            Stack({ alignContent: Alignment.TopStart }) {
              TextInput({ text: this.vm.siteAddress })
                .width('100%').height(56)
                .type(InputType.URL)
                .enterKeyType(EnterKeyType.Done)
                .backgroundColor(Color.Transparent)
                .border({ width: 2, color: this.errorMessage ? $r('app.color.red_40') : $r('app.color.blue_50'), radius: 4 })
                .onChange((value: string) => {
                  this.vm.siteAddress = value;
                  this.onClearError();
                })
                .onSubmit(() => this.submitAddress())
              Text($r('app.string.login_site_address'))
                .fontSize(12).fontColor(this.errorMessage ? $r('app.color.red_40') : $r('app.color.blue_50'))
                .backgroundColor($r('app.color.white'))
                .margin({ left: 12 }).translate({ y: -8 }).padding({ left: 4, right: 4 })
                .hitTestBehavior(HitTestMode.None)
            }.width('100%').margin({ top: 8 })
            if (this.errorMessage) {
              Text(this.errorMessage).fontSize(12).fontColor($r('app.color.red_40'))
                .width('100%').padding({ left: 16, top: 4 })
            }
            Blank().layoutWeight(1)
            Button($r('app.string.login_continue'))
              .width('100%').height(40).margin({ top: 16, bottom: 16 })
              .enabled(this.vm.isValid() && !this.isLoading)
              .onClick(() => this.submitAddress())
          }.width('100%').constraintSize({ minHeight: '100%' }).padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).width('100%').align(Alignment.TopStart)
      }.width('100%').height('100%').backgroundColor($r('app.color.white'))
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(40).height(40).color($r('app.color.blue_50'))
          Text($r('app.string.login_checking_site_address')).margin({ top: 16 }).fontSize(16)
          Button($r('app.string.cancel')).margin({ top: 16 }).onClick(() => this.onCancelDiscovery())
        }
        .padding(24).borderRadius(12).backgroundColor($r('app.color.white'))
        .alignItems(HorizontalAlign.Center)
      }
    }.width('100%').height('100%')
  }
}