interface MessageBackupsCheckoutParameters {
  tier?: string;
  currentBackupTier?: string;
}

@Builder
export function MessageBackupsCheckoutPageBuilder() {
  MessageBackupsCheckoutPage()
}

@ComponentV2
export struct MessageBackupsCheckoutPage {
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {}.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as MessageBackupsCheckoutParameters;
      // TODO(data-layer): use the persisted backup tier once backup state is integrated.
      const start = params && params.currentBackupTier ? 'TypeSelectionPage' : 'EducationPage';
      this.pathStack.pushPathByName(start, params);
      void ['VerifyBackupKeyPage', 'ForgotBackupKeyPage', 'ConfirmBackupKeyDisplayPage'];
    })
  }
}
