import { ElementHeaderFooterPage } from '../components/HeaderFooterPage/HeaderFooterPage'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementLoginModeOverlays } from '../components/LoginModeOverlays/LoginModeOverlays'
import { elementTheme } from '../components/ElementTheme'
import { ConfirmProviderParams } from './model/ConfirmProviderPage/ConfirmProviderState'
import { ConfirmProviderPageViewModel } from './viewmodel/ConfirmProviderPageViewModel'

@Builder
export function ConfirmProviderPageBuilder() { ConfirmProviderPage() }

@ComponentV2
export struct ConfirmProviderPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ConfirmProviderPageViewModel = new ConfirmProviderPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private submit(): void {
    if (!this.vm.canSubmit()) return
    this.vm.changeInput(this.vm.submittedProvider())
    // Provider discovery and the selected authentication mode must succeed before navigation.
    this.vm.errorKind = 'unknown'
  }
  private errorMessage(): Resource {
    if (this.vm.errorKind === 'invalid') return $r('app.string.screen_change_server_error_invalid_homeserver')
    if (this.vm.errorKind === 'unsupported') return $r('app.string.screen_login_error_unsupported_authentication')
    return $r('app.string.error_unknown')
  }

  @Builder
  private header() {
    Column() {
      ElementIconTitleSubtitleMolecule({
        iconStyle: $r('app.media.ic_compound_user_profile_solid'),
        title: this.str(this.vm.isAccountCreation ? $r('app.string.screen_change_server_title_register') :
          $r('app.string.screen_change_server_title_login'))
      })
    }.padding({ top: 60 }).width('100%')
  }
  @Builder
  private clearButton() {
    if (this.vm.input.length > 0) {
      Image($r('app.media.ic_compound_close')).width(24).height(24)
        .accessibilityText($r('app.string.action_clear'))
        .accessibilityDescription($r('app.string.action_clear'))
        .onClick(() => this.vm.changeInput(''))
    }
  }
  @Builder
  private content() {
    Column({ space: 4 }) {
      ElementTextField({ value: this.vm.input,
        label: this.str($r('app.string.screen_change_server_textfield_header')),
        placeholder: this.str($r('app.string.screen_change_server_textfield_placeholder')),
        supportingText: this.str(this.vm.isAccountCreation ?
          $r('app.string.screen_change_server_textfield_footer_register') :
          $r('app.string.screen_change_server_textfield_footer_login')),
        singleLine: true,
        trailingIcon: () => { this.clearButton() },
        onValueChange: (value: string) => this.vm.changeInput(value) })
      if (this.vm.suggestionSuffix()) {
        Text(this.vm.suggestionSuffix()).fontSize(14)
          .fontColor($r('app.color.compound_text_secondary'))
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 40 })
  }
  @Builder
  private footer() {
    Button($r('app.string.action_continue'))
      .width('100%').enabled(this.vm.canSubmit())
      .onClick(() => this.submit())
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementHeaderFooterPage({ isScrollable: true,
          header: () => { this.header() }, content: () => { this.content() }, footer: () => { this.footer() } })
        if (this.vm.loading) {
          ElementProgressDialog({})
        }
        ElementLoginModeOverlays({ dialog: this.vm.showElementPro ? 'ConfirmationDialog' : this.vm.errorKind,
          applicationName: this.str($r('app.string.app_name')), providerTitle: this.vm.input,
          onClearError: () => this.vm.clearError(),
          onLearnMore: () => {},
          onOpenStore: (_id: string) => {} })
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as ConfirmProviderParams)
      })
  }
}
