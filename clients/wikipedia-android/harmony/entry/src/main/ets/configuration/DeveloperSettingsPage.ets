import { RoutePayload } from '../launch/RoutePayload'
import { ComponentContent } from '@kit.ArkUI'
import promptAction from '@ohos.promptAction'
import { DeveloperSettingsPageViewModel } from './viewmodel/DeveloperSettingsPageViewModel'
import { DevItem } from './model/DeveloperSettingsPage/DevItem'
import { wikiTheme } from './WikiTheme'
import { mainShell } from '../launch/MainShell'
import { DeveloperPlayground } from './components/DeveloperSettingsPage/DeveloperPlayground'
import { common } from '@kit.AbilityKit'

interface DevDialogArgs {
  vm: DeveloperSettingsPageViewModel
  finish: (save: boolean) => void
}

@Builder
function devDialog(args: DevDialogArgs) {
  DeveloperDialog({ vm: args.vm, finish: args.finish })
}

@ComponentV2
struct DeveloperDialog {
  @Param @Require vm: DeveloperSettingsPageViewModel
  @Event finish: (save: boolean) => void = () => {}

  @Local hour: string = ''
  @Local minute: string = ''
  @Local pm: boolean = false

  aboutToAppear(): void {
    this.hour = String(this.vm.time.getHours() % 12 || 12).padStart(2, '0')
    this.minute = String(this.vm.time.getMinutes()).padStart(2, '0')
    this.pm = this.vm.time.getHours() >= 12
  }

  @Builder
  clockField(isHour: boolean) {
    Column({ space: 4 }) {
      TextInput({ text: isHour ? this.hour : this.minute }).type(InputType.Number).maxLength(2)
        .defaultFocus(isHour).height(72).fontSize(36).textAlign(TextAlign.Center)
        .fontColor(wikiTheme.primary).backgroundColor(wikiTheme.paper)
        .border({ width: 1, color: wikiTheme.border, radius: 8 })
        .onChange((v: string) => {
          if (isHour) {
            this.hour = v
          } else {
            this.minute = v
          }
        })
      Text(isHour ? $r('app.string.dev_clock_hour') : $r('app.string.dev_clock_minute')).fontSize(12)
        .fontColor(wikiTheme.secondary)
    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
  }

  @Builder
  period(pm: boolean) {
    Text(pm ? $r('app.string.dev_clock_pm') : $r('app.string.dev_clock_am')).height(36).width(48)
      .fontSize(14).textAlign(TextAlign.Center).fontColor(wikiTheme.primary)
      .backgroundColor(this.pm === pm ? wikiTheme.inactive : wikiTheme.paper)
      .onClick(() => this.pm = pm)
  }

  @Builder
  action(label: ResourceStr, save: boolean) {
    Button(label).backgroundColor(save && this.vm.selected.key.endsWith('trigger_time') ?
      wikiTheme.progressive : Color.Transparent)
      .fontColor(save && this.vm.selected.key.endsWith('trigger_time') ? wikiTheme.paper : wikiTheme.progressive)
      .fontSize(14).onClick(() => {
        if (save && this.vm.selected.key.endsWith('trigger_time')) {
          if (!this.minute || Number(this.hour) < 1 || Number(this.hour) > 12 || Number(this.minute) > 59) return
          this.vm.time.setHours(Number(this.hour) % 12 + (this.pm ? 12 : 0), Number(this.minute), 0, 0)
        }
        this.finish(save)
      })
  }

  build() {
    Column({ space: 16 }) {
      if (this.vm.error) {
        Text(this.vm.error).fontColor(wikiTheme.primary)
      } else if (this.vm.selected.key.endsWith('trigger_time')) {
        Row({ space: 8 }) {
          this.clockField(true)
          Text(':').fontSize(36).height(72).fontColor(wikiTheme.primary)
          this.clockField(false)
          Column() {
            this.period(false)
            this.period(true)
          }.clip(true).border({ width: 1, color: wikiTheme.border, radius: 8 })
        }.alignItems(VerticalAlign.Top).width('100%')
      } else if (this.vm.selected.key.startsWith('missing_description_test')) {
        Text(this.vm.article).fontColor(wikiTheme.primary).fontSize(24)
        Text(this.vm.extract).fontColor(wikiTheme.secondary).fontSize(14)
      } else {
        Text(this.vm.selected.title).fontSize(24).fontColor(wikiTheme.primary)
        if (this.vm.selected.kind === 'List') {
          ForEach(this.vm.choices(), (choice: string) => {
            Row({ space: 12 }) {
              Radio({ group: 'devChoice', value: choice }).checked(this.vm.draft === choice)
                .hitTestBehavior(HitTestMode.None)
              Text(choice).fontColor(wikiTheme.primary)
            }.width('100%').height(48).onClick(() => {
              this.vm.draft = choice
              this.finish(true)
            })
          }, (choice: string) => choice)
        } else {
          if (this.vm.selected.hint !== '') {
            Text(this.vm.selected.hint).fontSize(14).fontColor(wikiTheme.secondary)
          }
          TextInput({ text: this.vm.draft }).defaultFocus(true).borderRadius(0)
            .backgroundColor(Color.Transparent).fontColor(wikiTheme.primary)
            .border({ width: { bottom: 1 }, color: wikiTheme.progressive })
            .onChange((v: string) => this.vm.draft = v)
        }
      }
      Row({ space: 8 }) {
        if (this.vm.error) {
          this.action($r('app.string.text_input_dialog_ok_button_text'), false)
        } else if (this.vm.selected.key.endsWith('trigger_time')) {
          this.action($r('app.string.dev_panel_cancel_remove_54'), false)
          this.action($r('app.string.talk_templates_edit_message_dialog_save'), true)
        } else {
          this.action($r('app.string.text_input_dialog_cancel_button_text'), false)
          if (this.vm.selected.kind !== 'List') {
            if (this.vm.selected.key.startsWith('missing_description_test')) {
              this.action($r('app.string.dev_panel_go_57'), true)
            } else {
              this.action($r('app.string.text_input_dialog_ok_button_text'), true)
            }
          }
        }
      }.justifyContent(FlexAlign.End).width('100%')
    }.alignItems(HorizontalAlign.Start).padding(24).width('100%')
  }
}

@Builder
export function DeveloperSettingsPageBuilder() {
  DeveloperSettingsPage()
}

@ComponentV2
export struct DeveloperSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  private scroller: Scroller = new Scroller()
  @Local vm: DeveloperSettingsPageViewModel = new DeveloperSettingsPageViewModel()
  @Local searching: boolean = false
  @Local sheet: boolean = false

  private resolve(value: ResourceStr): string {
    return typeof value === 'string' ? value : this.getUIContext().getHostContext()?.resourceManager.getStringSync(value) ?? ''
  }

  private toast(value: ResourceStr): void {
    this.getUIContext().getPromptAction().showToast({ message: value })
  }

  private dialog(): void {
    const prompt = this.getUIContext().getPromptAction()
    const vm = this.vm
    const key = vm.selected.key
    const args: DevDialogArgs = {
      vm: vm,
      finish: (save: boolean) => {
        if (!vm.error) {
          if (key.endsWith('trigger_time')) {
            vm.time.setSeconds(0, 0)
            vm.save(save ? vm.time.toLocaleString() + (vm.time.getTime() < Date.now() ? ' (passed)' : '') : '')
            if (save) this.toast(this.resolve($r('app.string.dev_panel_scheduled_for_58')) + ' ' + vm.time.toString())
          } else if (save && key.startsWith('missing_description_test')) {
            this.pathStack.pushPathByName('PagePage', { title: vm.article, newTab: true } as RoutePayload)
          } else if (save) {
            vm.save(vm.draft)
            if (vm.error) return
            if (key === 'add_history_entries' && Number(vm.draft)) {
              this.toast('Added ' + Math.min(50, Math.max(1, Math.trunc(Number(vm.draft)))) + ' history entries.')
            }
          }
        }
        prompt.closeCustomDialog(content)
      }
    }
    const content = new ComponentContent<DevDialogArgs>(this.getUIContext(), wrapBuilder(devDialog), args)
    prompt.openCustomDialog(content, { width: '90%', backgroundColor: wikiTheme.paper,
      cornerRadius: 28, backgroundBlurStyle: BlurStyle.NONE, onDidDisappear: () => content.dispose()
    } as promptAction.BaseDialogOptions)
  }

  private activate(row: DevItem): void {
    if (row.kind === 'Switch') {
      this.vm.toggle(row)
      return
    }
    this.vm.prepare(row)
    switch (row.key) {
      case 'yir_playground':
      case 'reading_challenge_widgets':
        this.vm.slide = ''
        this.vm.edits = this.vm.dates.slice()
        this.sheet = true
        break
      case 'clear_all_talk_topics':
      case 'clear_last_location_and_zoom_level':
        this.toast($r('app.string.dev_panel_reset_complete__59'))
        break
      case 'announcement_shown_dialogs':
        this.vm.announcementCount = 0
        break
      case 'otd_notification_state':
        this.toast($r('app.string.dev_panel_notification_state_reset__60'))
        break
      case 'donation_reminders_dev_reset':
      case 'donation_reminders_dev_reset_seen_date':
        this.toast(row.key.endsWith('date') ? $r('app.string.dev_panel_promptlastseen_has_been_reset_61') : $r('app.string.dev_panel_donationreminderconfig_has_been_re_62'))
        this.pathStack.pop()
        break
      case 'crash_key':
        throw new Error('User tested crash functionality.')
      case 'otd_show_notification':
      case 'suggested_edits_reactivation_notification_stage_one':
      case 'suggested_edits_reactivation_notification_stage_two':
        // TODO(data-layer) Trigger diagnostic events or notifications after backend integration.
        row.changed = true
        break
      default:
        this.dialog()
    }
  }

  private back(): void {
    if (this.searching) {
      this.searching = false
      this.vm.query = ''
    } else {
      this.pathStack.pop()
    }
  }

  @Builder
  playground() {
    DeveloperPlayground({ vm: this.vm, close: () => this.sheet = false, launch: (page: string) => {
      this.sheet = false
      if (page === 'MainPage') {
        mainShell.select('ActivityTabFragment')
        this.pathStack.clear()
      } else {
        this.pathStack.pushPathByName(page, { data: this.vm.data, previewPageId: this.vm.slide } as RoutePayload,
          () => { this.sheet = true })
      }
    } })
  }

  @Builder
  sortMenu() {
    Row({ space: 12 }) {
      Text($r('app.string.preferences_developer_sort_newest_first')).fontColor(wikiTheme.primary)
      Checkbox().select(this.vm.newest).selectedColor(wikiTheme.progressive).hitTestBehavior(HitTestMode.None)
    }.padding(16).onClick(() => {
      this.vm.toggleNewest()
      this.scroller.scrollToIndex(0)
    })
  }

  @Builder
  renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12).fillColor(wikiTheme.primary)
        .accessibilityText($r('app.string.nav_item_back')).accessibilityDescription($r('app.string.nav_item_back')).onClick(() => this.back())
      if (this.searching) {
        TextInput({ placeholder: $r('app.string.preferences_developer_search_hint'), text: this.vm.query })
          .defaultFocus(true).layoutWeight(1).backgroundColor(Color.Transparent).fontColor(wikiTheme.primary)
          .cancelButton({ style: CancelButtonStyle.INPUT }).onChange((value: string) => this.vm.query = value)
      } else {
        Text($r('app.string.developer_settings_activity_title')).fontColor(wikiTheme.primary).fontSize(20)
          .layoutWeight(1).padding({ left: 16 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Image($r('app.media.ic_search_white_24dp')).width(48).height(48).padding(12).fillColor(wikiTheme.primary)
          .accessibilityText($r('app.string.preferences_developer_search_heading')).accessibilityDescription($r('app.string.preferences_developer_search_heading')).onClick(() => this.searching = true)
        Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12).fillColor(wikiTheme.primary)
          .bindMenu(this.sortMenu(), { backgroundColor: wikiTheme.paper })
      }
    }.height(56).width('100%').padding({ left: 4, right: 4 })
  }

  @Builder
  preference(row: DevItem) {
    Row({ space: 16 }) {
      Column() {
        Text(row.title).fontColor(wikiTheme.primary).fontSize(16).padding({ bottom: row.kind === 'Switch' ? 4 : 0 })
        if (this.vm.summary(row) !== '') {
          Text(this.vm.summary(row)).fontColor(wikiTheme.secondary).fontSize(14)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (row.kind === 'Switch') {
        Toggle({ type: ToggleType.Switch, isOn: row.checked }).selectedColor(wikiTheme.progressive)
          .hitTestBehavior(HitTestMode.None)
      }
    }.constraintSize({ minHeight: 56 }).width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => this.activate(row))
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        List({ scroller: this.scroller }) {
          ForEach(this.vm.visible((value: ResourceStr) => this.resolve(value)), (row: DevItem) => {
            ListItem() {
              if (row.kind === 'Heading') {
                Text(row.title).width('100%').fontColor(wikiTheme.progressive).fontSize(14).fontWeight(FontWeight.Medium)
                  .padding({ left: 16, right: 16, top: 24, bottom: 8 })
              } else {
                this.preference(row)
              }
            }
          }, (row: DevItem) => row.key + ':' + row.checked + ':' + row.changed + ':' + row.value)
        }.layoutWeight(1).width('100%')
      }.height('100%').width('100%')
      .bindSheet(this.sheet, this.playground(), { height: '100%', dragBar: false, showClose: false, onDisappear: () => this.sheet = false,
        backgroundColor: wikiTheme.paper })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
    })
    .onBackPressed(() => {
      if (!this.searching) return false
      this.back()
      return true
    })
  }
}
