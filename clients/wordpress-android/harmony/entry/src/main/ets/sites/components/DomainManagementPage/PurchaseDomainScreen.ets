@ComponentV2
export struct PurchaseDomainScreen {
  @Param state: string = 'initial';
  @Event onNewDomain: () => void = () => {};
  @Event onExistingSite: () => void = () => {};
  @Event onRetry: () => void = () => {};
  @Event onBack: () => void = () => {};

  build() {
    Column({ space: 16 }) {
      Row() {
        Text('‹').fontSize(28).onClick(() => this.onBack());
        Text($r('app.string.log_in')).fontSize(20).layoutWeight(1).margin({ left: 16 });
      }.width('100%').height(56).padding({ left: 16, right: 16 });

      if (this.state === 'error') {
        Text($r('app.string.domain_management_error_subtitle')).fontSize(14);
        Button($r('app.string.retry')).onClick(() => this.onRetry());
      } else {
        Button($r('app.string.login_continue')).onClick(() => this.onNewDomain());
        Button($r('app.string.login_continue')).onClick(() => this.onExistingSite());
      }
    }
    .width('100%')
    .height('100%')
    .padding(16);
  }
}