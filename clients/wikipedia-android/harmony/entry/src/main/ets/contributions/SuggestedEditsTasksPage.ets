import { LengthMetrics } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'
import { MediaWikiService } from '../shared/MediaWikiService'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { mainShell } from '../launch/MainShell'
import { EditTask } from './model/SuggestedEditsTasksPage/EditTask'
import { SuggestedEditsTasksPageViewModel } from './viewmodel/SuggestedEditsTasksPageViewModel'

@Builder
export function SuggestedEditsTasksPageBuilder() {
  SuggestedEditsTasksPage()
}

@ComponentV2
export struct SuggestedEditsTasksPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: SuggestedEditsTasksPageViewModel = new SuggestedEditsTasksPageViewModel()
  private dragging: boolean = false
  private scroller: Scroller = new Scroller()

  private label(value: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(value) ?? ''
  }

  private actionLabel(buttonText: Resource, taskTitle?: Resource): string {
    const name = this.label(buttonText)
    return taskTitle ? [name, this.label(taskTitle)].join(' ') : name
  }

  private open(url: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: url })
    })
  }

  private messageClick(): void {
    switch (this.vm.state) {
      case 'login':
        this.vm.login(this.pathStack)
        break
      case 'gate':
        this.open('https://en.wikipedia.org/wiki/Help:Introduction_to_editing_with_Wiki_Markup/1')
        break
      case 'blocked':
        this.open(this.label($r('app.string.create_account_ip_block_help_url')))
        break
      case 'paused':
      case 'disabled':
        this.open(this.label($r('app.string.android_app_edit_help_url')))
        break
    }
  }

  private heading(): Resource {
    switch (this.vm.state) {
      case 'login': return $r('app.string.suggested_edits_encourage_account_creation_title')
      case 'blocked': return $r('app.string.suggested_edits_ip_blocked_title')
      case 'paused': return $r('app.string.suggested_edits_paused_title')
      default: return $r('app.string.suggested_edits_disabled_title')
    }
  }

  private illustration(): Resource {
    switch (this.vm.state) {
      case 'login': return $r('app.media.ic_require_login_header')
      case 'paused': return $r('app.media.ic_suggested_edits_paused')
      case 'welcome': return $r('app.media.ic_suggested_edits_onboarding')
      default: return $r('app.media.ic_suggested_edits_disabled')
    }
  }

  private message(): string {
    const name = this.vm.sessionName
    switch (this.vm.state) {
      case 'blocked':
        return this.vm.profile.wikiBlock || this.label($r('app.string.suggested_edits_ip_blocked_message'))
      case 'welcome':
        return this.label($r('app.string.suggested_edits_onboarding_message', name)).replace('\\</b>', '</b>')
      case 'paused':
        return this.label($r('app.string.suggested_edits_paused_message', this.vm.profile.pauseUntil, name))
      case 'gate':
        return this.label($r('app.string.suggested_edits_gate_message', name))
      default:
        return this.label($r('app.string.suggested_edits_disabled_message', name))
    }
  }

  @Builder
  private secondary(label: Resource, icon: Resource | undefined, translation: boolean, action: () => void,
    title?: Resource) {
    // WRAP-WIDTH: App.Button.Secondary uses wrap_content in both card layouts.
    Row({ space: 8 }) {
      if (icon) {
        Image(icon).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(translation && !this.vm.canTranslate ? wikiTheme.placeholder : wikiTheme.progressive))
      }
      Text(label).fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor(translation && !this.vm.canTranslate ? wikiTheme.placeholder : wikiTheme.progressive)
    }.padding({ left: 16, right: 16 }).constraintSize({ minHeight: 40 }).margin({ top: 4, bottom: 4 })
    .borderRadius(20).backgroundColor(wikiTheme.background).onClick(action)
    .accessibilityText(this.actionLabel(label, title))
  }

  @Builder
  private messageCard() {
    WikiCard({ hasBorder: true, action: () => this.messageClick() }) {
      Column() {
        if (this.vm.state !== 'blocked') {
          Image(this.illustration()).width('100%').height(92).objectFit(ImageFit.Contain).margin({ bottom: 16 })
        }
        if (this.vm.state !== 'welcome' && !(this.vm.state === 'blocked' && this.vm.profile.wikiBlock)) {
          Text(this.heading()).fontColor(wikiTheme.primary).fontSize(20).fontWeight(FontWeight.Bold)
            .lineHeight(28).margin({ bottom: 12 }).width('100%')
        }
        if (this.vm.state === 'login') {
          Text($r('app.string.suggested_edits_encourage_account_creation_message')).width('100%')
            .fontSize(16).lineSpacing(LengthMetrics.fp(8)).fontColor(wikiTheme.secondary).margin({ bottom: 6 })
          this.secondary($r('app.string.suggested_edits_encourage_account_creation_login_button'),
            undefined, false, () => this.messageClick())
        } else {
          HtmlText({ text: this.message(), style: { size: 16 }, color: wikiTheme.secondary,
            lineHeight: 27, linkInteractionListener: (url: string) => this.open(url) })
            .margin({ bottom: 6 })
          if (this.vm.state !== 'welcome') {
            this.secondary($r('app.string.suggested_edits_learn_more'), $r('app.media.ic_open_in_new_black_24px'),
              false, () => this.messageClick())
          }
        }
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 16, left: 16, right: 16, bottom: 8 })
    }
  }

  @Builder
  private taskCard(task: EditTask) {
    WikiCard({ hasBorder: true, action: () => this.vm.select(this.pathStack, task.action) }) {
      Row({ space: 20 }) {
        Image(task.icon).width(28).height(28).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
        Column() {
          Row({ space: 4 }) {
            Text(task.title).layoutWeight(1).fontSize(16).fontWeight(FontWeight.Bold).lineHeight(24)
              .fontColor(wikiTheme.primary)
            if (task.fresh) {
              Text($r('app.string.suggested_edits_task_new')).fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(wikiTheme.mode === 1 || wikiTheme.mode === 2 ? $r('app.color.green600') :
                  $r('app.color.green700')).lineHeight(24)
            }
          }.width('100%').alignItems(VerticalAlign.Bottom)
          Text(task.description).fontColor(wikiTheme.secondary).fontSize(14).lineHeight(24)
            .width('100%').margin({ top: 6, bottom: 4 })
          Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(16) } }) {
            this.secondary(task.action === 'PATROL' ? $r('app.string.suggested_edits_edit_patrol_review') :
              $r('app.string.suggested_edits_task_action_text_add'), task.action === 'PATROL' ?
              $r('app.media.ic_check_black_24dp') : $r('app.media.ic_add_gray_white_24dp'),
              false, () => this.vm.select(this.pathStack, task.action), task.title)
            if (task.translate) {
              this.secondary($r('app.string.suggested_edits_task_action_text_translate'),
                $r('app.media.ic_translate_white_24dp'), true,
                () => this.vm.select(this.pathStack, task.translate!), task.title)
            }
          }.width('100%')
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').alignItems(VerticalAlign.Top).padding({ top: 12, bottom: 8, left: 16, right: 16 })
    }
  }

  @Builder
  private learnMore() {
    WikiCard({ hasBorder: true, action: () => this.open(this.label($r('app.string.edit_screen_learn_more_url'))) }) {
      Column() {
        Text($r('app.string.edits_screen_what_is_title')).fontSize(20).fontWeight(FontWeight.Bold)
          .fontColor(wikiTheme.primary).width('100%')
        Text($r('app.string.edits_screen_what_is_body')).fontSize(16).lineSpacing(LengthMetrics.fp(8))
          .fontColor(wikiTheme.secondary).margin({ top: 8, bottom: 6 }).width('100%')
        this.secondary($r('app.string.suggested_edits_learn_more'), $r('app.media.ic_open_in_new_black_24px'),
          false, () => this.open(this.label($r('app.string.edit_screen_learn_more_url'))))
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 16, left: 16, right: 16, bottom: 8 })
    }
    Row({ space: 8 }) {
      if (this.vm.profile.preBeta) {
        Text($r('app.string.tasks_preview_blocked')).fontSize(11).fontColor(wikiTheme.progressive)
          .onClick(() => { this.scroller.scrollEdge(Edge.Top); this.vm.state = 'blocked' })
        Text($r('app.string.tasks_preview_onboarding')).fontSize(11).fontColor(wikiTheme.progressive)
          .onClick(() => this.vm.previewWelcome())
      }
    }.width('100%').padding({ top: 8, bottom: 8 })
  }

  @Builder
  private contents() {
    Scroll(this.scroller) {
      Column() {
        if (this.vm.state === 'error') {
          WikiErrorView({ errorType: this.vm.profile.error, retryClickListener: () => this.vm.refresh(),
            loginClickListener: () => this.vm.login(this.pathStack), backClickListener: () => { this.pathStack.pop() } })
            .padding({ left: 16, right: 16, top: 32, bottom: 32 })
        } else {
          if (this.vm.state !== 'tasks' && this.vm.state !== 'loading') {
            this.messageCard()
          }
          if (this.vm.state === 'tasks' || this.vm.state === 'welcome') {
            ForEach(this.vm.tasks, (task: EditTask) => {
              this.taskCard(task)
            }, (task: EditTask) => task.action + ':' + task.translate + ':' + task.fresh + ':' + this.vm.canTranslate)
            this.learnMore()
          }
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 16, right: 16 })
    }.width('100%').height('100%').align(Alignment.TopStart)
    .visibility(this.vm.state === 'loading' ? Visibility.Hidden : Visibility.Visible)
  }

  @Builder
  private notifications() {
    if (this.vm.sessionName.length > 0) {
      NotificationButtonView({ unreadCount: mainShell.unreadCount,
        action: () => this.pathStack.pushPathByName('NotificationPage', undefined) })
        .accessibilityText($r('app.string.notifications_activity_title'))
    }
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({ title: $r('app.string.suggested_edits_activity_title'),
          onNavigationClick: () => { this.pathStack.pop() }, actions: () => { this.notifications() } })
        Refresh({ refreshing: this.vm.refreshing }) {
          Stack({ alignContent: Alignment.TopStart }) {
            this.contents()
            if (this.vm.state === 'loading') {
              Progress({ value: 100, total: 100, type: ProgressType.Linear }).width('100%')
                .style({ strokeWidth: 4, enableScanEffect: true }).color(wikiTheme.progressive)
            }
          }.width('100%').height('100%')
        }.layoutWeight(1).width('100%')
        .onStateChange((status: RefreshStatus) => {
          if (status === RefreshStatus.Drag || status === RefreshStatus.OverDrag) {
            this.dragging = true
          } else if (status === RefreshStatus.Inactive || status === RefreshStatus.Done) {
            this.dragging = false
          }
        })
        .onRefreshing(() => {
          if (this.dragging) {
            this.vm.refresh(true)
          }
        })
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      MediaWikiService.bindContext(this.getUIContext().getHostContext() as common.UIAbilityContext)
      this.vm.bind(this.getUIContext().getHostContext() as common.UIAbilityContext)
    })
    .onShown(() => this.vm.refresh())
  }
}
