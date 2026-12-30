import { webview } from '@kit.ArkWeb'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { CallParams } from './model/ElementCallPage/CallData'
import { ElementCallPageViewModel } from './viewmodel/ElementCallPageViewModel'

@Builder
export function ElementCallPageBuilder() {
  ElementCallPage()
}

@ComponentV2
export struct ElementCallPage {
  private pathStack: NavPathStack = new NavPathStack()
  private controller: webview.WebviewController = new webview.WebviewController()
  @Local vm: ElementCallPageViewModel = new ElementCallPageViewModel()

  private text(resource: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(resource.id) ?? ''
  }

  private async closeCall(): Promise<void> {
    if (await this.vm.hangUp()) this.pathStack.pop()
  }

  private back(): boolean {
    if (this.vm.webViewError !== undefined || this.vm.urlError !== undefined) {
      this.closeCall()
    } else if (this.vm.bluetoothDisabled) {
      this.vm.dismissAudioError()
    } else if (this.vm.widgetUrl) {
      this.controller.runJavaScript(
        "['keydown','keyup'].forEach(type => (document.activeElement || document).dispatchEvent(new KeyboardEvent(type, { key:'Escape', code:'Escape', bubbles:true })))"
      ).catch(() => {})
    }
    return true
  }

  private message(): string {
    if (this.vm.webViewError !== undefined) {
      return this.text($r('app.string.error_unknown')) +
        (this.vm.webViewError ? '\n\n' + this.vm.webViewError : '')
    }
    return this.vm.urlError ?? this.text($r('app.string.call_invalid_audio_device_bluetooth_devices_disabled'))
  }

  @Builder
  error(audioOnly: boolean) {
    ElementErrorDialog({
      content: this.message(),
      submitText: this.text($r('app.string.action_ok')),
      onSubmit: () => audioOnly ? this.vm.dismissAudioError() : this.closeCall(),
      onDismiss: () => audioOnly ? this.vm.dismissAudioError() : this.closeCall()
    })
  }

  build() {
    NavDestination() {
      WithTheme({ colorMode: ThemeColorMode.DARK }) {
        Stack() {
          if (this.vm.webViewError !== undefined) {
            this.error(false)
          } else {
            if (this.vm.widgetUrl) {
              Web({ src: this.vm.widgetUrl, controller: this.controller })
                .width('100%').height('100%')
                .javaScriptAccess(true)
                .domStorageAccess(true)
                .mediaPlayGestureAccess(false)
                .onPageEnd(() => this.vm.pageLoaded())
                .onErrorReceive((event) => {
                  if (event?.request.isMainFrame()) {
                    this.vm.fail(event.error.getErrorInfo())
                  }
                })
            }
            if (this.vm.hangupError) {
              ElementErrorDialog({ content: this.vm.hangupError,
                onSubmit: () => { this.vm.hangupError = '' },
                onDismiss: () => { this.vm.hangupError = '' } })
            }
            if (this.vm.urlError !== undefined) {
              this.error(false)
            } else if (!this.vm.widgetUrl) {
              ElementProgressDialog({ text: this.text($r('app.string.common_please_wait')) })
            } else if (this.vm.bluetoothDisabled) {
              this.error(true)
            }
          }
        }.width('100%').height('100%')
        .backgroundColor($r('app.color.compound_bg_canvas_default'))
      }
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.compound_bg_canvas_default'))
    .onReady(async (ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      if (!await this.vm.start(ctx.pathInfo.param as CallParams)) this.pathStack.pop()
    })
    .onBackPressed(() => this.back())
    .onDisAppear(() => this.vm.stop())
  }
}
