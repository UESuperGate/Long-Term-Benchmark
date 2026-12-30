import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { AppButton } from '../configuration/components/AppButton/AppButton'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { DonationReminderParams, DonationReminderResult } from './model/DonationReminderPage/DonationReminderParams'
import { DonationReminderPageViewModel } from './viewmodel/DonationReminderPageViewModel'

@Builder
export function DonationReminderPageBuilder() {
  DonationReminderPage()
}

@ComponentV2
export struct DonationReminderPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: DonationReminderPageViewModel = new DonationReminderPageViewModel()
  @Local menuOpen: boolean = false
  @Local tooltipOpen: boolean = false

  private resolve(value: ResourceStr): string {
    return typeof value === 'string' ? value : this.getUIContext().getHostContext()?.resourceManager.getStringSync(value) ?? ''
  }

  private visit(url: ResourceStr): void {
    (this.getUIContext().getHostContext() as common.UIAbilityContext)?.openLink(this.resolve(url)).catch(() => {})
  }

  private close(): void {
    this.pathStack.pop()
  }

  private finish(confirmed: boolean): void {
    const result: DonationReminderResult = { resultCode: 100, confirmed: confirmed }
    this.pathStack.pop(result)
  }

  private confirm(): void {
    if (!this.vm.validate()) return
    this.vm.save()
    this.finish(true)
  }

  private report(): void {
    const subject = this.resolve($r('app.string.donation_reminders_settings_report_email_subject'))
    const body = this.resolve($r('app.string.donation_reminders_settings_report_email_body'))
    this.visit(`mailto:?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(body)}`)
  }

  @Builder
  private menuItem(icon: Resource, title: ResourceStr, action: () => void) {
    Row({ space: 16 }) {
      Image(icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
      Text(title).fontSize(16).fontColor(wikiTheme.primary)
    }.width('100%').height(48).padding({ left: 16, right: 16 }).onClick(() => {
      this.menuOpen = false
      action()
    })
  }

  @Builder
  private topBar() {
    Column({ space: 8 }) {
      Row({ space: 16 }) {
        Image($r('app.media.ic_arrow_back_black_24dp'))
          .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => this.close())
        Text($r('app.string.donation_reminders_settings_title'))
          .fontSize(20).fontWeight(FontWeight.Bold).lineHeight(20).fontColor(wikiTheme.primary)
          .layoutWeight(1)
        Image($r('app.media.ic_more_vert_white_24dp'))
          .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => { this.menuOpen = !this.menuOpen })
      }.width('100%')
      Row({ space: 16 }) {
        Blank().width(24)
        Row({ space: 4 }) {
          Image($r('app.media.ic_experiment_24dp')).width(16).height(16).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.inactive))
          Text($r('app.string.donation_reminders_beta_label'))
            .fontSize(11).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        }.padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .border({ width: 1, color: wikiTheme.border, radius: 16 })
          .backgroundColor(wikiTheme.paper)
      }.width('100%')
    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 8 })
      .background(wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  @Builder
  private header() {
    Text($r('app.string.donation_reminders_settings_thank_you_message'))
      .fontSize(14).fontColor(wikiTheme.primary).width('100%')
    Text($r('app.string.donation_reminders_settings_donation_info'))
      .fontSize(12).fontColor(wikiTheme.placeholder).margin({ top: 16 }).width('100%')
    Divider().color(wikiTheme.border).strokeWidth(1).margin({ top: 24 })
  }

  @Builder
  private settingsSwitch() {
    Row() {
      Text($r('app.string.donation_reminders_settings_option_title'))
        .fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.vm.isDonationReminderEnabled })
        .selectedColor(wikiTheme.progressive)
        .switchPointColor(this.vm.isDonationReminderEnabled ? wikiTheme.paper : wikiTheme.secondary)
        .switchStyle({ unselectedColor: wikiTheme.paper })
        .onChange((value: boolean) => this.vm.toggle(value))
    }.width('100%').constraintSize({ minHeight: 56 })
      .padding({ left: 16, right: 16 }).backgroundColor(wikiTheme.background).borderRadius(16)
      .margin({ top: 24 }).onClick(() => this.vm.toggle(!this.vm.isDonationReminderEnabled))
  }

  @Builder
  private frequencySection() {
    Row({ space: 8 }) {
      Image($r('app.media.newsstand_24dp')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.inactive))
      Text($r('app.string.donation_reminders_settings_article_frequency_label'))
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
      Image($r('app.media.ic_info_outline_black_24dp')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.primary)).onClick(() => { this.tooltipOpen = !this.tooltipOpen })
    }.width('100%')
    if (this.tooltipOpen) {
      Text($r('app.string.donation_reminders_settings_tooltip_info_label'))
        .fontSize(14).fontColor(wikiTheme.paper).backgroundColor(wikiTheme.primary)
        .padding({ left: 16, right: 16, top: 8, bottom: 8 }).margin({ top: 8 })
    }
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start, alignItems: ItemAlign.Center }) {
      ForEach(this.vm.frequencyPresets, (value: number) => {
        Button(String(value), { type: ButtonType.Capsule })
          .fontSize(16).fontColor(this.vm.selectedFrequency === value ? wikiTheme.paper : wikiTheme.primary)
          .backgroundColor(this.vm.selectedFrequency === value ? wikiTheme.progressive : wikiTheme.background)
          .onClick(() => this.vm.selectFrequency(value))
          .margin({ right: 16, bottom: 8 })
      }, (value: number) => String(value))
      Text($r('app.string.donation_reminders_settings_article_number_selection_label'))
        .fontSize(16).fontColor(wikiTheme.primary).margin({ bottom: 8 })
    }.width('100%').margin({ top: 8 })
  }

  @Builder
  private amountSection() {
    Row({ space: 8 }) {
      Image($r('app.media.credit_card_heart_24')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.inactive))
      Text($r('app.string.donation_reminders_settings_amount_label'))
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
    }.width('100%')
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
      ForEach(this.vm.amountPresets, (value: number) => {
        Button(this.vm.currencySymbol + String(value), { type: ButtonType.Capsule })
          .fontSize(16).fontColor(!this.vm.amountIsCustom && this.vm.selectedAmount === value ? wikiTheme.paper : wikiTheme.primary)
          .backgroundColor(!this.vm.amountIsCustom && this.vm.selectedAmount === value ? wikiTheme.progressive : wikiTheme.background)
          .onClick(() => this.vm.selectAmount(value)).margin({ right: 16, bottom: 8 })
      }, (value: number) => String(value))
    }.width('100%').margin({ top: 8 })
    Row() {
      Text(this.vm.currencySymbol).fontSize(16).fontColor(wikiTheme.secondary).margin({ left: 12, right: 8 })
      TextInput({ text: this.vm.amountIsCustom ? this.vm.customAmountText : '',
        placeholder: $r('app.string.donation_reminders_settings_custom_amount_label') })
        .type(InputType.NUMBER_DECIMAL).fontSize(16).fontColor(wikiTheme.primary)
        .backgroundColor(Color.Transparent).layoutWeight(1)
        .onFocus(() => { if (this.vm.customAmountText.length === 0) this.vm.selectCustomField() })
        .onChange((text: string) => this.vm.setCustomAmount(text))
      if (this.vm.customError.length > 0) {
        Image($r('app.media.baseline_info_24')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.red700'))).margin({ right: 12 })
      }
    }.width('100%').height(56).border({ width: 1, color: this.vm.customError.length > 0 ? $r('app.color.red700') : wikiTheme.secondary, radius: 4 })
      .margin({ top: 8 })
    if (this.vm.customError === 'min') {
      Text($r('app.string.donate_gpay_minimum_amount', this.vm.currencySymbol + String(this.vm.minimumAmount)))
        .fontSize(12).fontColor($r('app.color.red700')).margin({ top: 4 })
    } else if (this.vm.customError === 'max') {
      Text($r('app.string.donate_gpay_maximum_amount', this.vm.currencySymbol + String(this.vm.maximumAmount)))
        .fontSize(12).fontColor($r('app.color.red700')).margin({ top: 4 })
    }
  }

  @Builder
  private bottomBar() {
    Column({ space: 8 }) {
      if (!this.vm.isFromSettings) {
        AppButton({ action: () => this.confirm() }) {
          Text($r('app.string.donation_reminders_settings_confirm_btn_label'))
            .fontColor(wikiTheme.paper)
        }
        Text($r('app.string.donation_reminders_settings_no_thanks_btn_label'))
          .fontSize(14).fontColor(wikiTheme.progressive).height(40)
          .onClick(() => this.finish(false))
      } else if (this.vm.isDonationReminderEnabled) {
        AppButton({ action: () => this.confirm() }) {
          Text($r('app.string.donation_reminders_settings_update_reminder_button'))
            .fontColor(wikiTheme.paper)
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Center)
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .background(wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.BOTTOM] })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.topBar()
          if (this.vm.isLoading) {
            Progress({ value: 30, total: 100, type: ProgressType.Linear })
              .color(wikiTheme.progressive).backgroundColor(wikiTheme.border)
              .width('100%').margin({ top: 16 })
          } else if (this.vm.error.length > 0) {
            Column() {
              WikiErrorView({ errorType: 'generic', caught: this.vm.error, retryForGenericError: true,
                backClickListener: () => this.close(), retryClickListener: () => this.vm.load() })
                .width('100%')
            }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else {
            Scroll() {
              Column() {
                this.header()
                if (this.vm.isFromSettings) this.settingsSwitch()
                if (this.vm.isDonationReminderEnabled || !this.vm.isFromSettings) {
                  Column() {
                    this.frequencySection()
                    this.amountSection()
                  }.width('100%').margin({ top: 24 }).alignItems(HorizontalAlign.Start)
                }
              }.width('100%').padding(16)
            }.width('100%').layoutWeight(1).align(Alignment.TopStart)
            this.bottomBar()
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.menuOpen) {
          Row() {
            Blank().layoutWeight(1)
            Column() {
              this.menuItem($r('app.media.ic_info_outline_black_24dp'),
                $r('app.string.donation_reminders_settings_learn_more_button'),
                () => this.visit($r('app.string.donation_reminders_experiment_url')))
              this.menuItem($r('app.media.ic_report_flag'),
                $r('app.string.donation_reminders_settings_report_button'), () => this.report())
            }.backgroundColor(wikiTheme.paper).shadow({ radius: 8 })
          }.width('100%').margin({ top: 60 }).padding({ right: 16 })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.configure((ctx.pathInfo.param as DonationReminderParams) ?? {})
      })
  }
}
