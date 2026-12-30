import { withAlphaOf } from './ThemeColor'
import { wikiTheme } from './WikiTheme'
import { tintFilter } from './IconTint'
import { mainShell } from '../launch/MainShell'
import { SettingRow } from './components/SettingsPage/SettingRow'
import { SettingsPrompt } from './model/SettingsPage/SettingsPrompt'
import { SettingsPageViewModel } from './viewmodel/SettingsPageViewModel'
import { WikipediaAlertDialog } from './components/WikipediaAlertDialog/WikipediaAlertDialog'
import { HtmlText } from './components/HtmlText/HtmlText'
import { DonationReminderParams } from '../support/model/DonationReminderPage/DonationReminderParams'

@Builder
export function SettingsPageBuilder() {
  SettingsPage()
}

@ComponentV2
export struct SettingsPage {
  @Local vm: SettingsPageViewModel = new SettingsPageViewModel()

  @Builder
  heading(title: Resource) {
    Text(title).fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
      .padding({ top: 16, left: 16, right: 16, bottom: 8 }).width('100%')
  }

  @Builder
  renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .width(56).height(56).padding(16).accessibilityText($r('app.string.nav_item_back'))
        .accessibilityDescription($r('app.string.nav_item_back')).onClick(() => this.vm.back())
      Text($r('app.string.settings_activity_title')).fontSize(20).fontWeight(FontWeight.Medium)
        .fontColor(wikiTheme.primary).layoutWeight(1).padding({ left: 16 })
      if (this.vm.developer) {
        Image($r('app.media.ic_developer_mode_white_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
          .width(48).height(48).padding(12).accessibilityText($r('app.string.menu_developer_settings'))
        .accessibilityDescription($r('app.string.menu_developer_settings'))
          .onClick(() => this.vm.stack.pushPathByName('DeveloperSettingsPage', undefined))
      }
    }.width('100%').height(56)
  }

  @Builder
  general() {
    this.heading($r('app.string.preferences_general_heading'))
    SettingRow({ title: $r('app.string.preference_title_language'), summary: this.vm.languages,
      action: () => this.vm.languageSettings() })
    SettingRow({ title: $r('app.string.preference_title_customize_home_feed'),
      summary: $r('app.string.preference_summary_customize_home_feed'), action: () => this.vm.feedSettings() })
    if (this.vm.yearAvailable || this.vm.developer) {
      SettingRow({ title: $r('app.string.nav_item_year_in_review'), summary: $r('app.string.year_in_review_setting_subtitle'),
        checked: this.vm.yearEnabled, action: () => this.vm.toggleYear(this.getUIContext()) })
    }
    SettingRow({ title: $r('app.string.preference_title_show_link_previews'),
      summary: $r('app.string.preference_summary_show_link_previews'), checked: this.vm.previews,
      action: () => { this.vm.setOption(this.getUIContext(), 'showLinkPreviews') } })
    SettingRow({ title: $r('app.string.preference_title_collapse_tables'),
      summary: $r('app.string.preference_summary_collapse_tables'), checked: this.vm.collapse,
      action: () => { this.vm.setOption(this.getUIContext(), 'collapseTables') } })
    SettingRow({ title: $r('app.string.preference_title_app_theme'), summary: this.vm.themeName(),
      action: () => this.vm.stack.pushPathByName('ThemeFittingRoomPage', undefined) })
    if (this.vm.editorAvailable) {
      SettingRow({ title: $r('app.string.editor_select_title_settings_screen'),
        summary: this.vm.visual ? $r('app.string.editor_select_dialog_ve_title') : $r('app.string.editor_select_dialog_source_title'),
        action: () => this.vm.stack.pushPathByName('VisualEditorSettingsPage', undefined) })
    }
    if (this.vm.iconAvailable) {
      SettingRow({ title: $r('app.string.settings_app_icon_title'),
        summary: $r('app.string.settings_app_icon_preference_subtitle', 2026), action: () => { this.vm.iconSheet = true } })
    }
    this.heading($r('app.string.recommended_reading_list_settings_section_header'))
    SettingRow({ title: $r('app.string.recommended_reading_list_settings_toggle'),
      summary: this.vm.recommended ? $r('app.string.recommended_reading_list_settings_toggle_enable_message') :
        $r('app.string.recommended_reading_list_settings_toggle_disable_message'),
      action: () => {
        if (this.vm.needsInterests) {
          this.vm.stack.pushPathByName('RecommendedReadingListOnboardingPage', undefined)
        } else {
          this.vm.stack.pushPathByName('RecommendedReadingListSettingsPage', undefined)
        }
      } })
    this.heading($r('app.string.donation_settings_section_header'))
    if (this.vm.reminderAvailable) {
      SettingRow({ title: $r('app.string.donation_reminders_settings_option_title'),
        summary: this.vm.reminders ? $r('app.string.donation_reminders_settings_description_on',
          this.vm.donationAmount, this.vm.articles(this.getUIContext())) : $r('app.string.donation_reminders_settings_description_off'),
        action: () => this.vm.stack.pushPathByName('DonationReminderPage', { fromSettings: true } as DonationReminderParams) })
    }
    SettingRow({ title: $r('app.string.preference_title_delete_local_donation_history'),
      action: () => this.vm.clearHistory(this.getUIContext()) })
  }

  @Builder
  dataOptions() {
    if (this.vm.semanticAvailable) {
      this.heading($r('app.string.preference_heading_semantic_search'))
      Row({ space: 2 }) {
        Image($r('app.media.ic_experiment_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
          .width(16).height(16)
        Text($r('app.string.semantic_search_beta_label')).fontColor(wikiTheme.primary).fontSize(11).fontWeight(FontWeight.Medium)
      }.padding({ top: 4, bottom: 4, left: 8, right: 8 }).border({ radius: 16, width: 1, color: wikiTheme.border })
      .margin({ left: 16, top: 24 })
      SettingRow({ title: $r('app.string.preference_title_semantic_search_within_articles'), beta: true,
        summary: $r('app.string.preference_summary_semantic_search_jump_to_passage'),
        checked: this.vm.semantic, action: () => { this.vm.setOption(this.getUIContext(), 'semanticSearchEnabled') } })
    }
    if (this.vm.syncAvailable) {
      this.heading($r('app.string.preferences_heading_syncing'))
      SettingRow({ title: $r('app.string.preference_title_sync_reading_lists_from_account'),
        summary: mainShell.accountName ? $r('app.string.preference_summary_sync_reading_lists_from_account', mainShell.accountName) :
          $r('app.string.preference_summary_sync_reading_lists'), checked: this.vm.sync, action: () => this.vm.toggleSync(this.getUIContext()) })
      SettingRow({ title: $r('app.string.preference_title_download_reading_list_articles'),
        checked: this.vm.downloads, action: () => { this.vm.setOption(this.getUIContext(), 'downloadReadingListArticles') } })
    }
    this.heading($r('app.string.preferences_heading_data_usage'))
    SettingRow({ title: $r('app.string.preference_title_download_only_over_wifi'),
      checked: this.vm.wifiOnly, action: () => { this.vm.setOption(this.getUIContext(), 'downloadOnlyOverWiFi') } })
    SettingRow({ title: $r('app.string.preference_title_show_images'), summary: $r('app.string.preference_summary_show_images'),
      checked: this.vm.images, action: () => { this.vm.setOption(this.getUIContext(), 'showImages') } })
    SettingRow({ title: $r('app.string.preference_title_prefer_offline_content'),
      summary: $r('app.string.preference_summary_prefer_offline_content'), checked: this.vm.offline,
      action: () => { this.vm.setOption(this.getUIContext(), 'preferOfflineContent') } })
  }

  @Builder
  about() {
    this.heading($r('app.string.about_activity_title'))
    SettingRow({ title: $r('app.string.about_description'), action: () => this.vm.stack.pushPathByName('AboutPage', undefined) })
    SettingRow({ title: $r('app.string.send_feedback'), external: true, action: () => this.vm.feedback(this.getUIContext()) })
    SettingRow({ title: $r('app.string.wikipedia_app_faq'), external: true,
      action: () => this.vm.external(this.getUIContext(), 'https://m.mediawiki.org/wiki/Wikimedia_Apps/Android_FAQ') })
    SettingRow({ title: $r('app.string.privacy_policy_description'), external: true,
      action: () => this.vm.external(this.getUIContext(), $r('app.string.privacy_policy_url')) })
    SettingRow({ title: $r('app.string.terms_of_use_description'), external: true,
      action: () => this.vm.external(this.getUIContext(), $r('app.string.terms_of_use_url')) })
    SettingRow({ title: $r('app.string.legal_safety_contacts_description'), external: true,
      action: () => this.vm.external(this.getUIContext(), $r('app.string.legal_safety_contact_url')) })
  }

  @Builder
  account() {
    this.heading($r('app.string.preferences_account_heading'))
    Column() {
      Row() {
        Image(mainShell.temporary ? $r('app.media.ic_temp_account') : $r('app.media.ic_baseline_person_24'))
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder)).width(24).height(24)
        Text(mainShell.accountName).fontColor(wikiTheme.primary).layoutWeight(1).margin({ left: 12, right: 8 })
        Text(mainShell.temporary ? $r('app.string.temp_account_end_session') : $r('app.string.preference_title_logout'))
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.red700')).height(56)
          .onClick(() => this.vm.logout(this.getUIContext()))
      }.padding({ left: 16, right: 16 }).width('100%')
      if (mainShell.temporary) {
        Text($r('app.plural.temp_account_expiry', this.vm.expiryDays, this.vm.expiryDays))
          .fontColor(wikiTheme.secondary).fontSize(14).width('100%').padding({ left: 16, right: 16, bottom: 16 })
      } else {
        Row({ space: 12 }) {
          Image($r('app.media.ic_person_remove')).supportSvg2(true).colorFilter(tintFilter($r('app.color.red700')))
            .width(24).height(24)
          Text($r('app.string.account_vanish_request_title')).fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.red700')).layoutWeight(1)
        }.width('100%').padding(16).onClick(() => this.vm.vanish(this.getUIContext()))
      }
    }.width('100%').margin({ top: 8 }).borderWidth({ top: 1, bottom: 1 }).borderColor(wikiTheme.border)
  }

  @Builder
  icon(custom: boolean) {
    Stack() {
      Image($r('app.media.launcher_background')).width('100%').height('100%')
      Image(custom ? $r('app.media.launcher_foreground_yir25') : $r('app.media.launcher_foreground'))
        .width('100%').height('100%').objectFit(ImageFit.Cover)
    }.width(64).height(64).borderRadius(32).clip(true).margin(12)
    .borderWidth(this.vm.customIcon === custom ? 2 : 1)
    .borderColor(this.vm.customIcon === custom ? wikiTheme.progressive : wikiTheme.border)
    .onClick(() => this.vm.selectIcon(custom, this.getUIContext()))
  }

  @Builder
  icons() {
    Column() {
      Row().width(32).height(4).borderRadius(2).backgroundColor(wikiTheme.border).margin({ top: 12 })
      Row({ space: 12 }) {
        Text($r('app.string.settings_app_icon_title')).fontWeight(FontWeight.Bold).fontSize(16).fontColor(wikiTheme.primary)
        Text($r('app.string.settings_app_icon_subtitle')).textCase(TextCase.UpperCase).fontColor(wikiTheme.primary)
          .fontSize(12).padding({ top: 6, bottom: 6, left: 8, right: 8 }).border({ width: 1, radius: 6, color: wikiTheme.border })
      }.width('100%').margin({ top: 20 })
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
        this.icon(false)
        this.icon(true)
      }.width('100%').padding({ top: 16, bottom: 16 })
    }.padding({ left: 16, right: 16 }).width('100%')
  }

  @Builder
  confirm(prompt: SettingsPrompt) {
    if (prompt.vanish) {
      Column({ space: 16 }) {
        Image($r('app.media.ic_person_remove')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.red700')))
        Text(prompt.title).fontSize(24).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
        Scroll() {
          HtmlText({ text: this.getUIContext().getHostContext()!.resourceManager.getStringSync(prompt.message.id),
            color: wikiTheme.secondary })
        }.constraintSize({ maxHeight: '50%' }).align(Alignment.TopStart)
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End }) {
          Text(prompt.cancel).fontColor(wikiTheme.progressive).fontSize(14).padding(12)
            .onClick(() => { this.vm.prompt = undefined })
          Text(prompt.confirm).fontColor($r('app.color.red700')).fontSize(14).padding(12)
            .onClick(() => { this.vm.prompt = undefined; prompt.accept() })
        }.width('100%')
      }.padding(24).borderRadius(28).backgroundColor(wikiTheme.paper).constraintSize({ maxWidth: 560 })
    } else {
      WikipediaAlertDialog({ title: prompt.title, message: prompt.message, confirmButtonText: prompt.confirm,
        dismissButtonText: prompt.cancel, onDismissRequest: () => { this.vm.prompt = undefined },
        onConfirmButtonClick: () => { this.vm.prompt = undefined; prompt.accept() } })
    }
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          this.renderToolbar()
          Scroll() {
            Column() {
              this.general()
              this.dataOptions()
              this.about()
              if (mainShell.accountName) {
                this.account()
              }
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        }.width('100%').height('100%')
        if (this.vm.prompt) {
          Row().width('100%').height('100%').backgroundColor(withAlphaOf($r('app.color.black'), 0.4))
            .onClick(() => { this.vm.prompt = undefined })
          Column() {
            // BUILDER-STATIC: each confirmation has immutable content until dismissed.
            this.confirm(this.vm.prompt)
          }.width('100%').padding({ left: 24, right: 24 }).hitTestBehavior(HitTestMode.Transparent)
        }
      }.width('100%').height('100%').bindSheet(this.vm.iconSheet, this.icons(), {
        height: SheetSize.FIT_CONTENT, dragBar: false, showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.vm.iconSheet = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => { this.vm.attach(ctx) })
    .onShown(() => this.vm.resume(this.getUIContext()))
    .onBackPressed(() => {
      this.vm.back()
      return true
    })
  }
}
