/** Shared screen for the remote and full Jetpack plugin installation flows. */
@ComponentV2
export struct JetpackPluginInstallScreen {
  @Param state: string = 'initial';
  @Param doneDescription: Resource = $r('app.string.jetpack_plugin_install_remote_plugin_done_description');
  @Param doneButton: Resource = $r('app.string.jetpack_plugin_install_remote_plugin_done_button');
  @Event onClose: () => void = () => {};
  @Event onInstall: () => void = () => {};
  @Event onDone: () => void = () => {};
  @Event onRetry: () => void = () => {};
  @Event onSupport: () => void = () => {};

  @Builder private StateBody() {
    Column() {
      Image(this.state === 'error' ? $r('app.media.ic_warning') : $r('app.media.ic_jetpack_logo_green_24dp'))
        .width(64).height(64)
        .accessibilityText(this.state === 'error' ? $r('app.string.jetpack_plugin_install_error_image_content_description') : $r('app.string.jetpack_plugin_install_jp_logo_content_description'))
        .accessibilityDescription(this.state === 'error' ? $r('app.string.jetpack_plugin_install_error_image_content_description') : $r('app.string.jetpack_plugin_install_jp_logo_content_description'))
      if (this.state === 'initial') {
        Text($r('app.string.jetpack_plugin_install_initial_title')).fontSize(22).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).margin({ top: 24 })
        Text($r('app.string.jetpack_plugin_install_initial_description')).textAlign(TextAlign.Center).margin({ top: 16 })
      } else if (this.state === 'installing') {
        Text($r('app.string.jetpack_plugin_install_installing_title')).fontSize(22).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).margin({ top: 24 })
        Text($r('app.string.jetpack_plugin_install_installing_description')).textAlign(TextAlign.Center).margin({ top: 16 })
      } else if (this.state === 'done') {
        Text($r('app.string.jetpack_plugin_install_done_title')).fontSize(22).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).margin({ top: 24 })
        Text(this.doneDescription).textAlign(TextAlign.Center).margin({ top: 16 })
      } else {
        Text($r('app.string.jetpack_plugin_install_error_title')).fontSize(22).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).margin({ top: 24 })
        Text($r('app.string.jetpack_plugin_install_error_description')).textAlign(TextAlign.Center).margin({ top: 16 })
      }
      Blank().layoutWeight(1)
      if (this.state === 'initial') {
        Button($r('app.string.jetpack_plugin_install_initial_button')).width('100%').onClick(() => this.onInstall())
      } else if (this.state === 'installing') {
        LoadingProgress().width(28).height(28)
      } else if (this.state === 'done') {
        Button(this.doneButton).width('100%').onClick(() => this.onDone())
      } else {
        Button($r('app.string.jetpack_plugin_install_error_button_retry')).width('100%').onClick(() => this.onRetry())
        Button($r('app.string.jetpack_plugin_install_error_button_contact_support')).width('100%').margin({ top: 10 }).onClick(() => this.onSupport())
      }
    }.width('100%').constraintSize({ minHeight: '100%' }).padding({ left: 32, right: 32, top: '25%', bottom: 16 })
  }

  build() {
    Column() {
      Row() {
        if (this.state !== 'installing' && this.state !== 'done') {
          Text('×').fontSize(28).onClick(() => this.onClose())
        }
        Text($r('app.string.jetpack')).fontSize(20).margin({ left: 16 })
      }.width('100%').height(56).padding({ left: 16, right: 16 })
      Scroll() { this.StateBody() }.align(Alignment.TopStart).width('100%').layoutWeight(1)
    }.width('100%').height('100%')
  }
}
