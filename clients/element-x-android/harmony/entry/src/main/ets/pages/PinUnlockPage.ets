import { common } from '@kit.AbilityKit'
import { KeyCode } from '@kit.InputKit'
import { ElementButton } from '../components/Button/Button'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementPinEntryTextField } from '../components/PinEntryTextField/PinEntryTextField'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { PinUnlockPageViewModel, PinUnlockService } from './viewmodel/PinUnlockPageViewModel'

interface UnlockParams {
  isInAppUnlock?: boolean
  forDeviceUnlock?: boolean
  unlockService?: PinUnlockService
}

@Builder
export function PinUnlockPageBuilder() {
  PinUnlockPage()
}

@ComponentV2
export struct PinUnlockPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: PinUnlockPageViewModel = new PinUnlockPageViewModel()
  @Local compact: boolean = false
  @Local keySize: number = 80

  @Monitor('vm.unlocked')
  onUnlock(): void {
    if (this.vm.unlocked) this.pathStack.pop()
  }

  aboutToDisappear(): void {
    this.vm.dispose()
  }

  private back(): boolean {
    if (this.vm.biometricError) {
      this.vm.biometricError = ''
    } else if (this.vm.prompt) {
      if (this.vm.cancellable()) this.vm.prompt = false
    } else if (!this.vm.loading) {
      if (this.vm.canNavigateBack) {
        this.pathStack.pop()
      } else {
        const ability = this.getUIContext().getHostContext() as common.UIAbilityContext
        ability.moveAbilityToBackground().catch(() => {})
      }
    }
    return true
  }

  private stringOf(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private subtitle(): string {
    if (this.vm.unlocked || this.vm.remaining < 0) return ''
    const res = this.vm.wrong ? $r('app.plural.screen_app_lock_subtitle_wrong_pin') :
      $r('app.plural.screen_app_lock_subtitle')
    const content = this.getUIContext().getHostContext()?.resourceManager.getPluralStringValueSync(res.id, this.vm.remaining)
    return (content ?? '').replace('%1$d', this.vm.remaining.toString())
  }

  @Builder
  header() {
    Column() {
      Image($r('app.media.ic_compound_lock_solid')).supportSvg2(true)
        .colorFilter(tintFilter(this.vm.inApp ? $r('app.color.compound_icon_secondary') : $r('app.color.compound_icon_primary')))
        .width(this.vm.inApp ? 64 : 32).height(this.vm.inApp ? 64 : 32).padding(this.vm.inApp ? 16 : 0)
        .borderRadius(this.vm.inApp ? 14 : 0)
        .backgroundColor(this.vm.inApp ? $r('app.color.compound_bg_subtle_secondary') : Color.Transparent)
      Text($r('app.string.common_enter_your_pin')).fontSize(22).lineHeight(27).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.compound_text_primary')).textAlign(TextAlign.Center).width('100%').margin({ top: 16 })
      Text(this.subtitle()).fontSize(14).lineHeight(20).letterSpacing(0.25).textAlign(TextAlign.Center)
        .fontColor(this.vm.wrong ? $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_secondary'))
        .width('100%').margin({ top: 8 })
      if (!this.vm.inApp && this.vm.ready) {
        Row({ space: 8 }) {
          ForEach(this.vm.entry().digits, (digit: Object, index: number) => {
            Circle().width(14).height(14).fill(index < this.vm.value.length ?
              $r('app.color.compound_icon_primary') : $r('app.color.compound_bg_subtle_primary'))
          }, (digit: Object, index: number) => index.toString() + ':' + (index < this.vm.value.length))
        }.margin({ top: 24 })
      }
    }.width('100%').padding({ top: 60 })
  }

  @Builder
  footer() {
    Row() {
      if (this.vm.biometric) {
        ElementButton({ text: $r('app.string.screen_app_lock_use_biometric_android'), variant: 'Text',
          uiOnClick: () => this.vm.authenticate(this.stringOf($r('app.string.common_error'))) }).flexShrink(1)
      }
      ElementButton({ text: $r('app.string.screen_app_lock_forgot_pin'), variant: 'Text',
        uiOnClick: () => { this.vm.prompt = true } }).flexShrink(1)
    }.width('100%').justifyContent(FlexAlign.SpaceAround).padding({ top: 24 })
  }

  @Builder
  keypadRow(keys: string[]) {
    Row({ space: 16 }) {
      ForEach(keys, (key: string) => {
        if (key === '') {
          Row().width(this.keySize).height(this.keySize)
        } else {
          Button({ type: ButtonType.Circle }) {
            if (key === 'back') {
              Image($r('app.media.ic_compound_backspace_solid')).width(28).height(28).supportSvg2(true)
                .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
            } else {
              Text(key).fontSize((this.keySize / 2).toString() + 'vp').fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.compound_text_primary'))
            }
          }.width(this.keySize).height(this.keySize).padding(0)
          .backgroundColor($r('app.color.compound_bg_subtle_primary'))
      .accessibilityText(key === 'back' ? 'Delete' : key)
          .onClick(() => this.vm.press(key))
        }
      }, (key: string) => key + ':' + this.keySize)
    }.width('100%').justifyContent(FlexAlign.Center)
  }

  private handleKey(event: KeyEvent): boolean {
    if (event.type !== KeyType.Up) return false
    if (event.keyCode === KeyCode.KEYCODE_DEL) {
      this.vm.press('back')
    } else if (event.keyCode >= KeyCode.KEYCODE_0 && event.keyCode <= KeyCode.KEYCODE_9) {
      this.vm.press((event.keyCode - KeyCode.KEYCODE_0).toString())
    } else if (event.keyCode >= KeyCode.KEYCODE_NUMPAD_0 && event.keyCode <= KeyCode.KEYCODE_NUMPAD_9) {
      this.vm.press((event.keyCode - KeyCode.KEYCODE_NUMPAD_0).toString())
    } else {
      return false
    }
    return true
  }

  @Builder
  inputArea() {
    Stack({ alignContent: this.compact ? Alignment.Center : Alignment.Top }) {
      if (this.vm.inApp) {
        if (this.vm.ready) {
          ElementPinEntryTextField({ pinEntry: this.vm.entry(), isSecured: true,
            onValueChange: (value: string) => this.vm.change(value) })
        }
      } else {
        Column({ space: 16 }) {
          this.keypadRow(['1', '2', '3'])
          this.keypadRow(['4', '5', '6'])
          this.keypadRow(['7', '8', '9'])
          this.keypadRow(['', '0', 'back'])
        }.width('100%').focusable(true).defaultFocus(true)
        .onKeyEvent((event: KeyEvent) => this.handleKey(event))
      }
    }.width('100%').height('100%')
    .onAreaChange((_old: Area, area: Area) => {
      this.keySize = Math.max(16, Math.min(80, (Number(area.width) - 32) / 3, (Number(area.height) - 48) / 4))
    })
  }

  @Builder
  dialogs() {
    if (this.vm.prompt) {
      if (this.vm.cancellable()) {
        ElementConfirmationDialog({ title: this.stringOf($r('app.string.screen_app_lock_signout_alert_title')),
          content: this.stringOf($r('app.string.screen_app_lock_signout_alert_message')),
          onSubmitClick: () => this.vm.signOut(), onDismiss: () => { this.vm.prompt = false } })
      } else {
        ElementErrorDialog({ title: this.stringOf($r('app.string.screen_app_lock_signout_alert_title')),
          content: this.stringOf($r('app.string.screen_app_lock_signout_alert_message')),
          canDismiss: false, onSubmit: () => this.vm.signOut() })
      }
    }
    if (this.vm.loading) {
      ElementProgressDialog({ text: this.stringOf($r('app.string.screen_signout_in_progress_dialog_content')) })
    }
    if (this.vm.biometricError.length > 0) {
      ElementErrorDialog({ content: this.vm.biometricError, onSubmit: () => { this.vm.biometricError = '' },
        onDismiss: () => { this.vm.biometricError = '' } })
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.compact) {
          Row() {
            Column() {
              this.header()
              Row().height(24)
              this.footer()
            }.layoutWeight(1)
            Column() {
              this.inputArea()
            }.layoutWeight(1).height('100%')
          }.width('100%').height('100%').alignItems(VerticalAlign.Top).padding(20)
        } else {
          Column() {
            this.header()
            Column() {
              this.inputArea()
            }.layoutWeight(1).width('100%').padding({ top: 40 })
            this.footer()
          }.width('100%').height('100%').padding(20)
        }
        if (this.vm.canNavigateBack) {
          ElementBackButton({ uiOnClick: () => { this.back() } }).margin(8)
        }
        this.dialogs()
      }.width('100%').height('100%')
      .onAreaChange((_old: Area, area: Area) => { this.compact = Number(area.height) < 600 })
    }
    .hideTitleBar(true).backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as UnlockParams
      this.vm.inApp = params?.isInAppUnlock ?? false
      this.vm.canNavigateBack = params?.forDeviceUnlock ?? false
      void this.vm.initialize(params?.unlockService)
    })
    .onShown(() => this.vm.authenticate(this.stringOf($r('app.string.common_error'))))
    .onBackPressed(() => this.back())
  }
}
