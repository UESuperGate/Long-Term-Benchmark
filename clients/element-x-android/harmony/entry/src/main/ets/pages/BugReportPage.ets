import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { ElementPreferenceDivider } from '../components/PreferenceDivider/PreferenceDivider'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementButton } from '../components/Button/Button'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { BugReportPageViewModel } from './viewmodel/BugReportPageViewModel'
import { BugReportData } from './model/BugReportPage/BugReportData'

@Builder
export function BugReportPageBuilder() { BugReportPage() }

@ComponentV2
export struct BugReportPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: BugReportPageViewModel = new BugReportPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  @Builder
  private issuePrefix() {
    Text('#').fontSize(17).fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.compound_text_secondary'))
  }
  @Builder
  private content() {
    Column() {
      Column().height(16)
      ElementTextField({ value: this.vm.description,
        placeholder: this.str($r('app.string.screen_bug_report_editor_placeholder')),
        supportingText: this.str($r('app.string.screen_bug_report_editor_description')),
        minLines: 3, uiEnabled: this.vm.formEnabled(),
        validity: this.vm.sending === 'error' && this.vm.errorMessage === 'descriptionTooShort' ? 'Error' : 'None',
        onValueChange: (value: string) => { this.vm.description = value } })
        .margin({ left: 16, right: 16 })
      Column().height(16)
      ElementPreferenceDivider()
      Text($r('app.string.screen_bug_report_view_logs')).fontSize(16)
        .fontColor($r('app.color.compound_text_primary'))
        .padding({ left: 16, right: 16, top: 16, bottom: 16 }).width('100%')
        .opacity(this.vm.formEnabled() ? 1 : 0.4).onClick(() => {
          if (this.vm.formEnabled()) this.vm.openLogs()
        })
      ElementPreferenceDivider()
      BugReportSwitchRow({ label: $r('app.string.screen_bug_report_include_logs'),
        detail: $r('app.string.screen_bug_report_logs_description'), checked: this.vm.sendLogs,
        uiEnabled: this.vm.formEnabled(), onChange: (value: boolean) => { this.vm.sendLogs = value } })
      BugReportSwitchRow({ label: $r('app.string.screen_bug_report_contact_me_title'),
        detail: $r('app.string.screen_bug_report_contact_me'), checked: this.vm.canContact,
        uiEnabled: this.vm.formEnabled(), onChange: (value: boolean) => { this.vm.canContact = value } })
      if (this.vm.screenshotUri) {
        BugReportSwitchRow({ label: $r('app.string.screen_bug_report_include_screenshot'),
          checked: this.vm.sendScreenshot, uiEnabled: this.vm.formEnabled(),
          onChange: (value: boolean) => { this.vm.sendScreenshot = value } })
        if (this.vm.sendScreenshot) {
          Row() {
            Image(this.vm.screenshotUri).width('50%').objectFit(ImageFit.Contain)
              .accessibilityText($r('app.string.screen_bug_report_a11y_screenshot'))
              .accessibilityDescription($r('app.string.screen_bug_report_a11y_screenshot'))
          }.width('100%').justifyContent(FlexAlign.Center)
        }
      }
      BugReportSwitchRow({ label: $r('app.string.screen_bug_report_send_notification_settings_title'),
        detail: $r('app.string.screen_bug_report_send_notification_settings_description'),
        checked: this.vm.sendPushRules, uiEnabled: this.vm.formEnabled(),
        onChange: (value: boolean) => { this.vm.sendPushRules = value } })
      ElementTextField({ value: this.vm.ghIssueNumber,
        label: this.str($r('app.string.screen_bug_report_github_issue_label')),
        placeholder: '1234',
        supportingText: this.str($r('app.string.screen_bug_report_github_issue_description')),
        singleLine: true, uiEnabled: this.vm.formEnabled(),
        leadingIcon: () => { this.issuePrefix() },
        onValueChange: (value: string) => this.vm.setIssue(value) })
        .margin({ left: 16, right: 16 })
      Row() {
        ElementButton({ text: $r('app.string.action_send'), fullWidth: true,
          uiEnabled: this.vm.formEnabled(), showProgress: this.vm.sending === 'loading',
          uiOnClick: async () => { await this.vm.submit(); if (this.vm.completed) this.pathStack.pop() } })
      }.width('100%').padding({ left: 16, right: 16, top: 24, bottom: 16 })
      if (this.vm.sending === 'loading') {
        Text(this.vm.sendingProgress.toString() + '%').fontSize(14)
          .fontColor($r('app.color.compound_text_secondary')).padding({ left: 16, bottom: 16 })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementPreferencePage({ title: this.str($r('app.string.common_report_a_problem')),
          onBackClick: () => this.pathStack.pop(), content: () => { this.content() } })
        if (this.vm.sending === 'error') {
          ElementErrorDialog({ content: this.vm.errorMessage === 'descriptionTooShort' ?
            this.str($r('app.string.screen_bug_report_error_description_too_short')) :
            this.vm.errorMessage || this.str($r('app.string.error_unknown')),
            onDismiss: () => this.vm.clearError() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const data = ctx.pathInfo.param as BugReportData
        if (data) this.vm.load(data)
      })
  }
}

@ComponentV2
struct BugReportSwitchRow {
  @Param label: ResourceStr = ''
  @Param detail: ResourceStr = ''
  @Param checked: boolean = false
  @Param uiEnabled: boolean = true
  @Event onChange: (value: boolean) => void = () => {}
  build() {
    Row() {
      Column({ space: 4 }) {
        Text(this.label).fontSize(16).fontColor($r('app.color.compound_text_primary'))
        if (this.detail) Text(this.detail).fontSize(14)
          .fontColor($r('app.color.compound_text_secondary'))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: this.checked })
        .enabled(this.uiEnabled).onChange((value: boolean) => {
          if (value === this.checked) return
          this.onChange(value)
        })
    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }
}
