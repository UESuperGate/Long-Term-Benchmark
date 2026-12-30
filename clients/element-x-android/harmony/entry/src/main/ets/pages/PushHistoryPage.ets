import { RouteArgs } from './model/RouteArgs'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { PushHistoryPageViewModel } from './viewmodel/PushHistoryPageViewModel'
import { PushHistoryRecord, PushHistoryParams } from './model/PushHistoryPage/PushHistoryModels'

@Builder
export function PushHistoryPageBuilder() { PushHistoryPage() }

@ComponentV2
export struct PushHistoryPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: PushHistoryPageViewModel = new PushHistoryPageViewModel()
  @Local showMenu: boolean = false

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private openItem(item: PushHistoryRecord): void {
    if (this.vm.select(item) === 'navigate') {
      this.pathStack.pushPathByName('MessagesPage', { roomId: item.roomId, eventId: item.eventId } as RouteArgs)
    }
  }

  @Builder
  private backButton() {
    ElementBackButton({ uiOnClick: () => this.pathStack.pop() })
  }

  @Builder
  private menuButton() {
    Image($r('app.media.ic_compound_overflow_vertical')).width(48).height(48).padding(12).supportSvg2(true)
      .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      .accessibilityText($r('app.string.a11y_user_menu'))
      .accessibilityDescription($r('app.string.a11y_user_menu'))
      .onClick(() => { this.showMenu = !this.showMenu })
  }

  @Builder
  private menu() {
    Column() {
      Row({ space: 16 }) {
        Text($r('app.string.push_history_show_only_errors'))
          .fontSize(16).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
        if (this.vm.showOnlyErrors) {
          Image($r('app.media.ic_compound_check_circle_solid')).width(16).height(16).supportSvg2(true)
            .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
        }
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .onClick(() => { this.showMenu = false; this.vm.toggleErrors() })
      Text($r('app.string.action_reset')).fontSize(16)
        .fontColor($r('app.color.compound_text_primary'))
        .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .onClick(() => { this.showMenu = false; this.vm.requestReset() })
    }.alignItems(HorizontalAlign.Start).borderRadius(8)
      .backgroundColor($r('app.color.compound_bg_canvas_default'))
  }

  @Builder
  private counter() {
    Row() {
      Text($r('app.string.push_history_total_received')).fontSize(16)
        .fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
      Text(this.vm.pushCounter.toString()).fontSize(16)
        .fontColor($r('app.color.compound_text_secondary'))
    }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16 })
  }

  @Builder
  private historyItem(item: PushHistoryRecord) {
    Column() {
      Divider().width('100%')
      Row() {
        Column() {
          Text(item.formattedDate).fontSize(16).fontColor($r('app.color.compound_text_primary'))
          Text(item.providerInfo).fontSize(16).fontColor($r('app.color.compound_text_primary'))
          Text(item.sessionId ?? this.str($r('app.string.push_history_no_session_id')))
            .fontSize(14).fontColor($r('app.color.compound_text_primary'))
            .margin({ left: 8, top: 8 })
          Text(item.roomId ?? this.str($r('app.string.push_history_no_room_id')))
            .fontSize(14).fontColor($r('app.color.compound_text_primary')).margin({ left: 8 })
          Text(item.eventId ?? this.str($r('app.string.push_history_no_event_id')))
            .fontSize(14).fontColor($r('app.color.compound_text_primary')).margin({ left: 8 })
          if (item.comment) {
            Text(item.comment).fontSize(14)
              .fontColor(item.hasBeenResolved ? $r('app.color.compound_text_secondary') :
                $r('app.color.compound_text_critical_primary'))
              .margin({ top: 8 })
          }
        }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ right: 8 })
        Image(item.hasBeenResolved ? $r('app.media.ic_compound_check_circle_solid') :
          $r('app.media.ic_compound_error')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(item.hasBeenResolved ?
            $r('app.color.compound_icon_success_primary') : $r('app.color.compound_icon_critical_primary')))
      }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
    }.width('100%').alignItems(HorizontalAlign.Start)
      .onClick(() => this.openItem(item))
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str($r('app.string.screen_push_history_title')),
            navigationIcon: () => { this.backButton() }, actions: () => { this.menuButton() } })
          this.counter()
          List() {
            ForEach(this.vm.visibleItems(), (item: PushHistoryRecord) => {
              ListItem() { this.historyItem(item) }
            }, (item: PushHistoryRecord) => item.pushDate.toString() + ':' + item.formattedDate + ':' +
              item.providerInfo + ':' + (item.sessionId ?? '') + ':' + (item.roomId ?? '') + ':' +
              (item.eventId ?? '') + ':' + item.hasBeenResolved + ':' + (item.comment ?? ''))
          }.width('100%').layoutWeight(1)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.showMenu) {
          Row().width('100%').height('100%').backgroundColor(Color.Transparent)
            .onClick(() => { this.showMenu = false })
          Row() {
            Blank().layoutWeight(1).hitTestBehavior(HitTestMode.None)
            this.menu()
          }.width('100%').padding({ top: 56, right: 8 })
            .hitTestBehavior(HitTestMode.Transparent)
        }
        if (this.vm.resetState === 'confirming') {
          ElementConfirmationDialog({ title: this.str($r('app.string.dialog_title_confirmation')),
            content: '', submitText: this.str($r('app.string.action_reset')),
            cancelText: this.str($r('app.string.action_cancel')),
            onSubmitClick: () => this.vm.confirmReset(), onDismiss: () => this.vm.clearDialog() })
        }
        if (this.vm.resetState === 'loading') LoadingProgress().width(36).height(36)
        if (this.vm.accountMismatch) {
          ElementErrorDialog({ content: this.str($r('app.string.push_history_switch_account_error')),
            onSubmit: () => this.vm.clearDialog(), onDismiss: () => this.vm.clearDialog() })
        }
        if (this.vm.error) {
          ElementErrorDialog({ content: this.vm.error,
            onSubmit: () => this.vm.clearDialog(), onDismiss: () => this.vm.clearDialog() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as PushHistoryParams)
        this.vm.refresh()
      })
  }
}
