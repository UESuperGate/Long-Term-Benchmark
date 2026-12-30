import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementPinEntryTextField } from '../components/PinEntryTextField/PinEntryTextField'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { SetupPinPageViewModel, SetupPinParams } from './viewmodel/SetupPinPageViewModel'

@Builder
export function SetupPinPageBuilder() { SetupPinPage() }

@ComponentV2
export struct SetupPinPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SetupPinPageViewModel = new SetupPinPageViewModel()

  aboutToDisappear(): void { this.vm.dispose() }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private subtitle(): string {
    const manager = this.getUIContext().getHostContext()?.resourceManager
    return manager?.getStringSync($r('app.string.screen_app_lock_setup_pin_context').id,
      this.str($r('app.string.app_name'))) ?? ''
  }

  private failureTitle(): string {
    if (this.vm.failure === 'storage') return this.str($r('app.string.dialog_title_error'))
    return this.str(this.vm.failure === 'forbidden' ?
      $r('app.string.screen_app_lock_setup_pin_forbidden_dialog_title') :
      $r('app.string.screen_app_lock_setup_pin_mismatch_dialog_title'))
  }

  private failureContent(): string {
    if (this.vm.failure === 'storage') return this.str($r('app.string.error_unknown'))
    return this.str(this.vm.failure === 'forbidden' ?
      $r('app.string.screen_app_lock_setup_pin_forbidden_dialog_content') :
      $r('app.string.screen_app_lock_setup_pin_mismatch_dialog_content'))
  }

  @Builder
  private backButton() {
    ElementBackButton({ uiOnClick: () => this.pathStack.pop() })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: '', navigationIcon: () => { this.backButton() } })
          Scroll() {
            Column() {
              ElementIconTitleSubtitleMolecule({
                title: this.str(this.vm.isConfirmationStep ?
                  $r('app.string.screen_app_lock_setup_confirm_pin') :
                  $r('app.string.screen_app_lock_setup_choose_pin')),
                subTitle: this.subtitle(), iconStyle: $r('app.media.ic_compound_lock_solid')
              })
              ElementPinEntryTextField({ pinEntry: this.vm.activeEntry(), isSecured: true,
                initialIsFocus: true, onValueChange: (entry: string) => this.vm.change(entry) })
                .margin({ top: 36 }).width('100%')
            }.width('100%').alignItems(HorizontalAlign.Start)
              .padding({ top: 16, bottom: 16, left: 20, right: 20 })
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.vm.failure !== '') {
          ElementErrorDialog({ title: this.failureTitle(), content: this.failureContent(),
            onSubmit: () => this.vm.clearFailure(), onDismiss: () => this.vm.clearFailure() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = (ctx.pathInfo.param as SetupPinParams) ?? {}
        this.vm.load({ createPin: params.createPin, onPinCreated: () => {
          if (params.onPinCreated) params.onPinCreated()
          else this.pathStack.replacePathByName('LockScreenSettingsPage', undefined)
        } })
      })
  }
}
