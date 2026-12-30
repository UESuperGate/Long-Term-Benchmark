@Component
export struct CapturedLogin {
  onHelp: () => void = (): void => {};
  onSite: (address: string) => void = (_address: string): void => {};
  onOffline: () => void = (): void => {};
  onSignup: () => void = (): void => {};
  onLogin: () => void = (): void => {};
  onBackReady: (handler: () => boolean) => void = (_handler: () => boolean): void => {};

  @State private siteStep: boolean = false;
  @State private siteAddress: string = '';

  aboutToAppear(): void {
    this.onBackReady((): boolean => {
      if (this.siteStep) {
        this.siteStep = false;
        return true;
      }
      return false;
    });
  }

  private cleanedAddress(): string {
    return this.siteAddress.trim().replaceAll('\r', '').replaceAll('\n', '');
  }

  private validAddress(): boolean {
    const address: string = this.cleanedAddress();
    const dot: number = address.indexOf('.');
    return address.length > 3 && dot > 0 && dot < address.length - 1 && address.indexOf(' ') < 0;
  }

  build() {
    if (this.siteStep) {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24'))
            .width(24).height(24)
            .accessibilityText('Back')
            .onClick((): void => { this.siteStep = false; })
          Text('Log In')
            .fontSize(24).fontColor('#000000')
            .margin({ left: 20 })
            .layoutWeight(1)
          Image($r('app.media.ic_help_outline_filled'))
            .width(24).height(24)
            .accessibilityText('Help')
            .onClick((): void => { this.onHelp(); })
        }
        .width('100%').height(56)
        .padding({ left: 16, right: 16 })
        .margin({ top: 24 })

        Column() {
          Text("Enter the address of the WordPress site you'd like to connect.")
            .fontSize(16).fontColor('#000000')
            .width('100%')
          Stack({ alignContent: Alignment.TopStart }) {
            TextInput({ text: this.siteAddress, placeholder: '' })
              .id('login-site-address')
              .width('100%').height(56)
              .fontSize(18)
              .defaultFocus(true)
              .backgroundColor('#FFFFFF')
              .border({ width: 2, color: '#0675C4', radius: 4 })
              .padding({ left: 14, right: 14, top: 10 })
              .onChange((value: string): void => { this.siteAddress = value; })
              .onSubmit((): void => {
                if (this.validAddress()) { this.onSite(this.cleanedAddress()); }
              })
            Text('Site address')
              .fontSize(12).fontColor('#0675C4')
              .backgroundColor('#FFFFFF')
              .padding({ left: 4, right: 4 })
              .margin({ left: 12, top: -8 })
              .hitTestBehavior(HitTestMode.None)
          }
          .width('100%')
          .margin({ top: 24 })
          Blank().layoutWeight(1)
          Button('Continue')
            .id('login-site-continue')
            .width('100%').height(48)
            .fontSize(16)
            .fontColor(this.validAddress() ? '#FFFFFF' : '#ADB0B3')
            .backgroundColor(this.validAddress() ? '#0675C4' : '#E5E5E5')
            .enabled(this.validAddress())
            .borderRadius(24)
            .onClick((): void => { this.onSite(this.cleanedAddress()); })
        }
        .width('100%').layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 16, right: 16, top: 16, bottom: 28 })
      }
      .width('100%').height('100%')
      .backgroundColor('#FFFFFF')
    } else {
      Stack({ alignContent: Alignment.TopEnd }) {
        Image($r('app.media.brush_stroke'))
          .width(160).height(1230)
          .offset({ x: -10, y: -75 })
          .hitTestBehavior(HitTestMode.None)
        Column() {
          Blank().layoutWeight(1)
          Image($r('app.media.ic_wordpress_gridicon'))
            .width(50).height(50)
            .accessibilityText('WordPress icon')
          Text('Write, edit, and publish\nfrom anywhere.')
            .fontSize(22).lineHeight(29)
            .fontFamily('serif')
            .fontColor('#000000')
            .textAlign(TextAlign.Center)
            .margin({ top: 25 })
          Blank().layoutWeight(1)
          Button('Log in or sign up with WordPress.com')
            .id('login-wpcom')
            .width('100%').height(48)
            .fontSize(14).fontColor('#FFFFFF')
            .backgroundColor('#0675C4')
            .borderRadius(4)
            .onClick((): void => { this.onLogin(); })
          Button('Enter your existing site address')
            .id('login-enter-site')
            .accessibilityDescription('Long press to open the workspace')
            .width('100%').height(48)
            .fontSize(14).fontColor('#000000')
            .backgroundColor('#F6F7F7')
            .margin({ top: 8 })
            .onClick((): void => { this.siteStep = true; })
            .gesture(LongPressGesture().onAction((): void => { this.onOffline(); }))
        }
        .width('100%').height('100%')
        .padding({ left: 20, right: 20, top: 60, bottom: 60 })
      }
      .width('100%').height('100%')
      .backgroundColor('#F6F7F7')
    }
  }
}
