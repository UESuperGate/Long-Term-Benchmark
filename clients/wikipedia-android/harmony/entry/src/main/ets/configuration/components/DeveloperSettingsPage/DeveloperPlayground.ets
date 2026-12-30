import { DeveloperSettingsPageViewModel } from '../../viewmodel/DeveloperSettingsPageViewModel'
import { AppButton } from '../AppButton/AppButton'
import { wikiTheme } from '../../WikiTheme'
import { mainShell } from '../../../launch/MainShell'

@ComponentV2
export struct DeveloperPlayground {
  @Param @Require vm: DeveloperSettingsPageViewModel
  @Event close: () => void = () => {}
  @Event launch: (page: string) => void = () => {}

  @Builder
  label(value: ResourceStr, size: number = 14, strong: boolean = false) {
    Text(value).fontSize(size).fontWeight(strong ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(strong || size === 12 ? wikiTheme.primary : wikiTheme.secondary)
  }

  private available(group: string): boolean {
    return group === 'data' || (this.vm.test && (group === 'config' || this.vm.published))
  }

  @Builder
  option(group: string, index: number, title: ResourceStr, info: ResourceStr) {
    Row({ space: 12 }) {
      Radio({ value: String(index), group: group }).checked(group === 'data' ? this.vm.data === index : group === 'date' ? this.vm.period === index : this.vm.published === (index === 0)).hitTestBehavior(HitTestMode.None)
        .radioStyle({ checkedBackgroundColor: wikiTheme.progressive })
      Column() {
        Text(title).fontColor(wikiTheme.primary).fontSize(16)
        this.label(info)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.padding({ top: 8, bottom: 8 }).width('100%').enabled(this.available(group)).opacity(this.available(group) ? 1 : 0.4)
    .onClick(() => {
      if (group === 'data') {
        this.vm.data = index
        this.vm.slide = ''
      } else if (group === 'date') {
        this.vm.period = index
      } else {
        this.vm.published = index === 0
      }
    })
  }

  @Builder
  slideMenu() {
    Scroll() {
      Column() {
        Text('All ' + this.vm.slides().length + ' slides').padding(12).fontColor(wikiTheme.primary)
          .onClick(() => this.vm.slide = '')
        ForEach(this.vm.slides(), (id: string, i: number) => {
          Text((i + 1) + '. ' + id).padding(12).fontColor(wikiTheme.primary).onClick(() => this.vm.slide = id)
        }, (id: string, i: number) => id + i)
      }.alignItems(HorizontalAlign.Start)
    }.align(Alignment.TopStart).constraintSize({ maxHeight: '60%' })
  }

  @Builder
  dataCard() {
    Column({ space: 8 }) {
      this.label($r('app.string.dev_panel_year_in_review_data_63'), 16, true)
      this.label($r('app.string.dev_panel_the_data_used_by_the_activity_tab__64'))
      if (mainShell.accountName) {
        Text((mainShell.temporary ? 'Logged in with the temporary account ' : 'Logged in as ') + mainShell.accountName + '.')
          .fontColor($r('app.color.green600')).fontSize(14)
      } else {
        Text($r('app.string.dev_panel_you_re_not_logged_in_personalized__65'))
          .fontColor($r('app.color.red700')).fontSize(14)
      }
      this.option('data', 0, $r('app.string.dev_panel_real_data_66'), $r('app.string.dev_panel_turns_off_the_playground_data_the__67'))
      this.option('data', 1, $r('app.string.dev_panel_collective_68'), $r('app.string.dev_panel_fixed_test_data_for_a_light_reader_69'))
      this.option('data', 2, $r('app.string.dev_panel_personalized_70'), $r('app.string.dev_panel_fixed_test_data_for_the_data_rich__71'))
      if (this.vm.data === 0) {
        // TODO(data-layer) Substitute reading and editing history when available.
        this.label($r('app.string.dev_panel_entry_card_and_announcement_low_da_72'))
      }
      this.label($r('app.string.edit_preview'), 14, true)
      this.label($r('app.string.dev_panel_fixed_slides_with_sample_data_for__74'))
      this.option('data', 3, $r('app.string.dev_panel_all_slides_75'), $r('app.string.dev_panel_every_personalized_slide_with_the__76'))
      this.option('data', 4, $r('app.string.dev_panel_all_empty_states_77'), $r('app.string.dev_panel_every_empty_state_slide_with_the_c_78'))
      if (this.vm.data >= 3) {
        Button(this.vm.slide ? 'Slide: ' + (this.vm.slides().indexOf(this.vm.slide) + 1) + '. ' + this.vm.slide :
          'Slides: all ' + this.vm.slides().length).backgroundColor(Color.Transparent).fontColor(wikiTheme.progressive)
          .border({ width: 1, color: wikiTheme.border }).width('100%').bindMenu(this.slideMenu())
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(wikiTheme.background).borderRadius(12)
  }

  @Builder
  entryCard() {
    Column({ space: 8 }) {
      this.label($r('app.string.dev_panel_entry_point_checks_79'), 16, true)
      this.label($r('app.string.dev_panel_controls_whether_the_year_in_revie_80'))
      Text(!this.vm.test ? 'Entry point: ' + (this.vm.reasons().length ? 'hidden' : 'shown') + ' (real checks)' :
        this.vm.reasons().length ? 'Entry point: hidden, because ' + this.vm.reasons().join(', and ') : 'Entry point: shown')
        .fontSize(14).fontWeight(FontWeight.Bold)
        .fontColor(this.vm.reasons().length ? $r('app.color.red700') : $r('app.color.green600'))
      Row({ space: 12 }) {
        Column() {
          Text($r('app.string.dev_panel_use_test_values_81')).fontSize(16).fontColor(wikiTheme.primary)
          Text(this.vm.test ? $r('app.string.dev_panel_the_remote_config_date_and_country_82') :
            $r('app.string.dev_panel_off_the_real_remote_config_country_83'))
            .fontSize(14).fontColor(wikiTheme.primary)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.test }).selectedColor(wikiTheme.progressive)
          .hitTestBehavior(HitTestMode.None)
      }.padding({ top: 8, bottom: 8 }).onClick(() => this.vm.test = !this.vm.test)
      this.label($r('app.string.dev_panel_remote_config_for_2026_84'), 14, true)
      this.option('config', 0, $r('app.string.dev_panel_published_85'), $r('app.string.dev_panel_active_from_2026_12_01_to_2027_02__86'))
      this.option('config', 1, $r('app.string.dev_panel_not_published_87'), $r('app.string.dev_panel_the_entry_point_is_hidden_and_the__88'))
      Text(this.vm.test && !this.vm.published ? $r('app.string.dev_panel_date_not_checked_remote_config_isn_89') : $r('app.string.suggested_edits_image_preview_dialog_date')).fontSize(14).fontColor(wikiTheme.primary)
      this.option('date', 0, $r('app.string.dev_panel_before_start_91'), $r('app.string.dev_panel_2026_11_30_the_day_before_the_acti_92'))
      this.option('date', 1, $r('app.string.dev_panel_active_93'), $r('app.string.dev_panel_2026_12_15_inside_the_active_windo_94'))
      this.option('date', 2, $r('app.string.dev_panel_after_end_95'), $r('app.string.dev_panel_2027_02_01_the_day_the_active_wind_96'))
      Text(this.vm.test && !this.vm.published ? $r('app.string.dev_panel_country_not_checked_remote_config__97') : $r('app.string.dev_panel_country_98')).fontSize(14).fontColor(wikiTheme.primary)
      TextInput({ text: this.vm.countryInput, placeholder: $r('app.string.dev_panel_country_code_99') }).maxLength(2).inputFilter('[a-zA-Z]')
        .fontColor(wikiTheme.primary).enabled(this.vm.test && this.vm.published)
        .border({ width: 1, color: this.vm.countryInput.length === 2 ? wikiTheme.border : $r('app.color.red700') })
        .borderRadius(4).onChange((value: string) => {
          this.vm.countryInput = value.toUpperCase()
          if (value.length === 2) this.vm.country = this.vm.countryInput
        })
      Text('Hidden in (from the latest live remote config): ' + this.vm.hidden.join(', ')).fontSize(14).fontColor(wikiTheme.primary)
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(wikiTheme.background).borderRadius(12)
  }

  @Builder
  renderOutline(title: ResourceStr, page: string) {
    Button(title).fontSize(14).fontColor(wikiTheme.progressive).backgroundColor(Color.Transparent)
      .border({ width: 1, color: wikiTheme.border }).layoutWeight(1).onClick(() => this.launch(page))
  }

  @Builder
  launchText() {
    Text($r('app.string.dev_panel_launch_year_in_review_100')).fontColor(wikiTheme.paper).textAlign(TextAlign.Center).width('100%')
  }

  @Builder
  footer() {
    Column({ space: 8 }) {
      Text($r('app.string.dev_panel_the_announcement_opens_even_when_t_101'))
        .fontColor(wikiTheme.secondary).fontSize(12)
      Row({ space: 8 }) {
        this.renderOutline($r('app.string.dev_panel_announcement_102'), 'YearInReviewOnboardingPage')
        this.renderOutline($r('app.string.dev_ui_category13'), 'MainPage')
      }.width('100%')
      AppButton({ content: () => { this.launchText() }, action: () => this.launch('YearInReviewPage') })
    }.width('100%').padding(16)
  }

  @Builder
  flag(index: number, title: ResourceStr) {
    Row({ space: 8 }) {
      Column() {
        this.label(title, 12)
        if (index === 1) {
          Text($r('app.string.dev_panel_updates_every_1_min_instead_of_mid_103')).fontColor(wikiTheme.secondary).fontSize(12)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.vm.flags[index] }).selectedColor(wikiTheme.progressive)
        .onChange((value: boolean) => this.vm.flags[index] = value)
    }.padding(16).width('100%').backgroundColor(wikiTheme.background).borderRadius(12)
  }

  @Builder
  chip(title: ResourceStr, days: number) {
    Button(title, { type: ButtonType.Normal }).fontColor(wikiTheme.primary).fontSize(14)
      .border({ width: 1, color: wikiTheme.border }).borderRadius(8).backgroundColor(Color.Transparent)
      .margin({ right: 8, top: 8 }).height(32).onClick(() => {
        this.vm.edits[0] = days < 0 ? '' : this.vm.dateAgo(days)
        this.vm.dates[0] = this.vm.edits[0]
      })
  }

  @Builder
  dateEditor(index: number, title: ResourceStr) {
    Column({ space: 8 }) {
      this.label(title, 12)
      Row({ space: 8 }) {
        TextInput({ text: this.vm.edits[index], placeholder: $r('app.string.dev_panel_yyyy_mm_dd_104') }).layoutWeight(1)
          .border({ width: 1, color: wikiTheme.secondary }).borderRadius(4).height(56).fontColor(wikiTheme.primary)
          .onChange((v: string) => this.vm.edits[index] = v)
        Button($r('app.string.talk_templates_edit_message_dialog_save')).backgroundColor(wikiTheme.progressive).fontColor(wikiTheme.paper)
          .enabled(this.vm.valid(index)).opacity(this.vm.valid(index) ? 1 : 0.4)
          .onClick(() => this.vm.dates[index] = this.vm.edits[index])
      }
      if (index === 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          this.chip($r('app.string.activity_tab_timeline_today'), 0)
          this.chip($r('app.string.activity_tab_timeline_yesterday'), 1)
          this.chip($r('app.string.dev_panel_3_days_ago_107'), 3)
          this.chip($r('app.string.dev_panel_clear_108'), -1)
        }
      }
    }.alignItems(HorizontalAlign.Start).padding(16).width('100%').backgroundColor(wikiTheme.background).borderRadius(12)
  }

  @Builder
  challenge() {
    Text('Current State: ' + this.vm.state()).fontSize(22).fontColor(wikiTheme.primary)
    Column({ space: 8 }) {
      this.label($r('app.string.dev_panel_readingchallengestreak_109'), 12)
      Row({ space: 8 }) {
        Button('−').width(48).height(48).fontColor(wikiTheme.primary).backgroundColor(Color.Transparent)
          .onClick(() => this.vm.streak = Math.max(0, this.vm.streak - 1))
        Text(String(this.vm.streak)).fontSize(28).fontColor(wikiTheme.primary)
        Button('+').width(48).height(48).fontColor(wikiTheme.primary).backgroundColor(Color.Transparent)
          .onClick(() => this.vm.streak++)
      }
    }.alignItems(HorizontalAlign.Start).padding(16).backgroundColor(wikiTheme.background).borderRadius(12)
    this.flag(0, $r('app.string.dev_panel_readingchallengeenrolled_110'))
    if (this.vm.state() === 'EnrolledNotStarted' || this.vm.state().startsWith('StreakOngoing')) {
      this.flag(1, $r('app.string.dev_panel_readingchallengewidgetfastcycle_111'))
    }
    this.flag(2, $r('app.string.dev_panel_readingchallengeonboardingshown_112'))
    this.flag(3, $r('app.string.dev_panel_readingchallengeinstallpromptshown_113'))
    this.dateEditor(0, $r('app.string.dev_panel_readingchallengelastreaddate_114'))
    this.dateEditor(1, $r('app.string.dev_panel_readingchallengestartdate_115'))
    this.dateEditor(2, $r('app.string.dev_panel_readingchallengeenddate_116'))
    Button($r('app.string.dev_panel_reset_all_117')).fontColor(wikiTheme.primary).width('100%').backgroundColor(Color.Transparent)
      .border({ width: 1, color: wikiTheme.border }).onClick(() => this.vm.reset())
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12).fillColor(wikiTheme.primary)
          .accessibilityText($r('app.string.nav_item_back')).accessibilityDescription($r('app.string.nav_item_back')).onClick(() => this.close())
        Text(this.vm.selected.key === 'yir_playground' ? $r('app.string.dev_ui_yir_playground') : $r('app.string.dev_panel_reading_challenge_playground_118'))
          .fontColor(wikiTheme.primary).fontSize(18).fontWeight(FontWeight.Bold).layoutWeight(1)
      }.width('100%').padding({ left: 16, right: 16 })
      Scroll() {
        Column({ space: 16 }) {
          if (this.vm.selected.key === 'yir_playground') {
            this.dataCard()
            this.entryCard()
          } else {
            this.challenge()
          }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
      }.align(Alignment.TopStart).layoutWeight(1).width('100%').padding(this.vm.selected.key === 'yir_playground' ? 0 : 16)
      if (this.vm.selected.key === 'yir_playground') {
        this.footer()
      }
    }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
  }
}
