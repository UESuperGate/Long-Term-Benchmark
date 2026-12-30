import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { ElementButton } from '../components/Button/Button'
import { tintFilter } from '../components/IconTint'
import { elementTheme } from '../components/ElementTheme'
import { NotificationTroubleshootPageViewModel } from './viewmodel/NotificationTroubleshootPageViewModel'
import { TroubleshootTest, NotificationTroubleshootParams } from './model/NotificationTroubleshootPage/TroubleshootTest'

@Builder
export function NotificationTroubleshootPageBuilder() { NotificationTroubleshootPage() }

@ComponentV2
export struct NotificationTroubleshootPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: NotificationTroubleshootPageViewModel = new NotificationTroubleshootPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  aboutToAppear(): void {
    if (this.vm.hasFailedTests()) this.vm.retryFailedTests()
  }

  @Builder
  private testStatus(test: TroubleshootTest) {
    if (test.status === 'inProgress') {
      LoadingProgress().width(20).height(20)
        .color($r('app.color.compound_icon_accent_tertiary'))
    } else if (test.status === 'waitingForUser') {
      Image($r('app.media.ic_compound_info')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_accent_tertiary')))
    } else if (test.status === 'success') {
      Image($r('app.media.ic_compound_check')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_accent_tertiary')))
    } else if (test.status === 'failure') {
      Image(test.isCritical === false ? $r('app.media.ic_compound_warning') :
        $r('app.media.ic_compound_error_solid')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_critical_primary')))
    }
  }

  @Builder
  private testRow(test: TroubleshootTest) {
    if (test.status !== 'idle' || test.visible !== false) {
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text(test.name).fontSize(16).fontColor($r('app.color.compound_text_primary'))
          Text(test.description).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        this.testStatus(test)
      }.width('100%').constraintSize({ minHeight: 56 })
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      if (test.status === 'failure' && test.hasQuickFix) {
        Row() {
          ElementButton({ text: test.quickFixButtonString ||
            this.str($r('app.string.troubleshoot_notifications_screen_quick_fix_action')),
            uiOnClick: () => this.vm.quickFix(test.id) })
        }.width('100%').justifyContent(FlexAlign.End).padding({ left: 16, right: 16, bottom: 8 })
      }
    }
  }

  @Builder
  private content() {
    Column() {
      if (this.vm.error) Text(this.vm.error).fontSize(14)
        .fontColor($r('app.color.compound_text_critical_primary')).padding(16)
      if (this.vm.mainState !== 'uninitialized') {
        ForEach(this.vm.tests, (test: TroubleshootTest) => { this.testRow(test) },
          (test: TroubleshootTest) => [test.id, test.status, test.name, test.description,
            String(test.visible), String(test.hasQuickFix), test.quickFixButtonString ?? '',
            String(test.isCritical)].join(':'))
      }
      if (this.vm.mainState === 'uninitialized') {
        Text($r('app.string.troubleshoot_notifications_screen_notice'))
          .fontSize(16).fontColor($r('app.color.compound_text_primary'))
          .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        Row() {
          ElementButton({ text: $r('app.string.troubleshoot_notifications_screen_action'),
            fullWidth: true, uiOnClick: () => this.vm.startTests() })
        }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
      } else if (this.vm.mainState === 'failure') {
        Text($r('app.string.troubleshoot_notifications_screen_failure'))
          .fontSize(16).fontColor($r('app.color.compound_text_primary'))
          .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        Row() {
          ElementButton({ text: $r('app.string.troubleshoot_notifications_screen_action_again'),
            fullWidth: true, uiOnClick: () => this.vm.startTests() })
        }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
      } else if (this.vm.mainState === 'confirming') {
        Text($r('app.string.troubleshoot_notifications_screen_waiting'))
          .fontSize(16).fontColor($r('app.color.compound_text_primary'))
          .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
      } else if (this.vm.mainState === 'success') {
        Text($r('app.string.troubleshoot_notifications_screen_success'))
          .fontSize(16).fontColor($r('app.color.compound_text_primary'))
          .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      ElementPreferencePage({ title: this.str($r('app.string.troubleshoot_notifications_screen_title')),
        onBackClick: () => this.pathStack.pop(), content: () => { this.content() } })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as NotificationTroubleshootParams
        if (params) this.vm.load(params)
        this.vm.initialize()
        if (this.vm.hasFailedTests()) this.vm.retryFailedTests()
      })
  }
}
