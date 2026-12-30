import { common } from '@kit.AbilityKit'
import { ElementHeaderFooterPage } from '../components/HeaderFooterPage/HeaderFooterPage'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementVisualList } from '../components/VisualList/VisualList'
import { ElementButtonColumnMolecule } from '../components/ButtonColumnMolecule/ButtonColumnMolecule'
import { ElementButton } from '../components/Button/Button'
import { elementTheme } from '../components/ElementTheme'
import { SignedOutPageViewModel } from './viewmodel/SignedOutPageViewModel'
import { SignedOutData } from './model/SignedOutPage/SignedOutData'

@Builder
export function SignedOutPageBuilder() { SignedOutPage() }

@ComponentV2
export struct SignedOutPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SignedOutPageViewModel = new SignedOutPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private subtitle(): string {
    const appName = this.vm.appName || this.str($r('app.string.app_name'))
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_signed_out_subtitle').id, appName) ?? ''
  }

  @Builder
  private header() {
    ElementIconTitleSubtitleMolecule({ title: this.str($r('app.string.screen_signed_out_title')),
      subTitle: this.subtitle(), iconStyle: $r('app.media.ic_compound_user_profile_solid') })
      .padding({ top: 60, bottom: 12 })
  }
  @Builder
  private content() {
    Column() {
      Column().layoutWeight(3)
      ElementVisualList({ items: [
        { message: $r('app.string.screen_signed_out_reason_1'), iconVector: $r('app.media.ic_compound_lock') },
        { message: $r('app.string.screen_signed_out_reason_2'), iconVector: $r('app.media.ic_compound_devices') },
        { message: $r('app.string.screen_signed_out_reason_3'), iconVector: $r('app.media.ic_compound_block') }
      ] })
      Column().layoutWeight(7)
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
  }
  @Builder
  private signInButton() {
    ElementButton({ text: $r('app.string.action_sign_in_again'), fullWidth: true,
      uiEnabled: !this.vm.signInRequested, showProgress: this.vm.signInRequested,
      uiOnClick: () => this.vm.signInAgain(this.getUIContext().getHostContext() as common.UIAbilityContext) })
  }
  @Builder
  private footer() {
    ElementButtonColumnMolecule({ content: () => { this.signInButton() } })
  }
  build() {
    NavDestination() {
      ElementHeaderFooterPage({ header: () => { this.header() },
        content: () => { this.content() }, footer: () => { this.footer() } })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onBackPressed(() => {
        this.vm.signInAgain(this.getUIContext().getHostContext() as common.UIAbilityContext)
        return true
      })
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const data = ctx.pathInfo.param as SignedOutData
        if (data) this.vm.load(data)
      })
  }
}
