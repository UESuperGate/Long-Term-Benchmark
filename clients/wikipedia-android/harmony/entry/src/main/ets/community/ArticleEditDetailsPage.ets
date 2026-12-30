import { RoutePayload } from '../launch/RoutePayload'
import { mainShell } from '../launch/MainShell'
import { pasteboard } from '@kit.BasicServicesKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { WikiSite } from '../shared/WikiSite'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { ArticleEditDetailsPageViewModel } from './viewmodel/ArticleEditDetailsPageViewModel'
import { RevisionDiffLine } from './model/ArticleEditDetailsPage/RevisionDiffLine'
import { LinkPreviewDialog } from '../reader/components/LinkPreviewDialog/LinkPreviewDialog'
import { WatchlistExpiryDialog } from './components/WatchlistExpiryDialog/WatchlistExpiryDialog'
import { UserTalkPopupHelperDialog } from './components/UserTalkPopupHelperDialog/UserTalkPopupHelperDialog'

interface ArticleTitleArg {
  text?: string
  displayText?: string
  uri?: string
  wikiSite?: string
}

interface ArticleEditDetailsArgs {
  articleTitle?: ArticleTitleArg | string
  pageTitle?: ArticleTitleArg | string
  pageId?: number
  revisionFrom?: number
  revisionTo?: number
  revisionId?: number
  invokeSource?: string
  loggedIn?: boolean
  currentUser?: string
}

interface EditDetailsPopResult { newRevisionId?: number; templateSaved?: boolean; pageTitle?: string }

@Builder
export function ArticleEditDetailsPageBuilder() {
  ArticleEditDetailsPage()
}

@ComponentV2
export struct ArticleEditDetailsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ArticleEditDetailsPageViewModel = new ArticleEditDetailsPageViewModel()
  @Local showMenu: boolean = false
  @Local showUserMenu: boolean = false
  @Local dialog: string = ''
  @Local undoComment: string = ''
  @Local selectedUser: string = ''
  @Local selectedRevision: number = 0
  @Local talkSuccessMessage: ResourceStr = ''
  @Local talkSuccessTitle: string = ''

  @Builder
  private sharedSheet() {
    if (this.dialog === 'linkPreview') {
      LinkPreviewDialog({ data: { title: this.vm.pageTitle, pageUri: this.vm.pageTitle, extractHtml: '' },
        state: 'content', onDismiss: () => { this.dialog = '' },
        onOpenPage: (newTab: boolean) => {
          this.dialog = ''
          this.pathStack.pushPathByName('PagePage', { title: this.vm.pageTitle, newTab: newTab } as RoutePayload)
        } })
    } else if (this.dialog === 'watchExpiry') {
      WatchlistExpiryDialog({ pageTitle: { wikiSite: 'en', text: this.vm.pageTitle },
        onWatch: async () => { await this.vm.toggleWatch(); this.dialog = ''; return '' },
        onDismiss: () => { this.dialog = '' } })
    }
  }

  @Builder
  private userPopup() {
    UserTalkPopupHelperDialog({ pageTitle: { wikiSite: 'en', text: this.selectedUser },
      revisionId: this.selectedRevision, pageId: this.vm.pageId,
      onSendThanks: async () => {
        this.showUserMenu = false
        await this.vm.thank()
      }, onCancel: () => { this.showUserMenu = false },
      onDismiss: () => { this.showUserMenu = false } })
  }

  private titleText(title: ArticleTitleArg | string | undefined): string {
    if (typeof title === 'string') return title
    return title?.displayText ?? title?.text ?? ''
  }

  private diffUrl(): string {
    const site = this.vm.siteCode.includes('.') ? WikiSite.fromUrl(this.vm.siteCode) :
      new WikiSite(this.vm.siteCode)
    return `${site.apiUrl()}?diff=${this.vm.revisionToId}&oldid=${this.vm.revisionFromId}` +
      `&variant=${encodeURIComponent(site.languageCode)}`
  }

  private copyDiffUrl(): void {
    pasteboard.getSystemPasteboard().setData(
      pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.diffUrl()))
  }

  private shareDiff(): void {
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
      content: this.diffUrl(), title: this.vm.pageTitle
    })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
  }

  private openArticle(): void {
    if (this.vm.pageTitle.startsWith('User talk:') || this.vm.pageTitle.startsWith('Talk:')) {
      this.pathStack.pushPathByName('TalkTopicsPage', { pageTitle: this.vm.pageTitle, invokeSource: 'DIFF_ACTIVITY' } as RoutePayload)
    } else if (this.vm.pageTitle.startsWith('File:')) {
      this.pathStack.pushPathByName('FilePagePage', { pageTitle: this.vm.pageTitle } as RoutePayload)
    } else {
      // OVERLAY: LinkPreviewDialog — attach with the current PageTitle and SOURCE_EDIT_DIFF_DETAILS.
      this.dialog = 'linkPreview'
    }
  }

  private openTalkTemplates(savedMessages: boolean): void {
    this.pathStack.pushPathByName('TalkTemplatesPage', {
      pageTitle: this.vm.pageTitle, fromRevisionId: this.vm.revisionFromId,
      toRevisionId: this.vm.revisionToId, savedMessages: savedMessages
    } as RoutePayload, (popInfo: PopInfo) => {
      const result = popInfo.result as EditDetailsPopResult | undefined
      if (result?.newRevisionId && result.newRevisionId > 0) {
        this.talkSuccessTitle = result.pageTitle ?? this.vm.pageTitle
        this.talkSuccessMessage = result.templateSaved ?
          $r('app.string.talk_warn_submitted_and_saved') : $r('app.string.talk_warn_submitted')
      }
    })
  }

  @Builder
  private topBar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => this.pathStack.pop())
      Text($r('app.string.revision_diff_compare')).fontSize(20).fontWeight(FontWeight.Medium)
        .fontColor(wikiTheme.primary).layoutWeight(1)
      Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => { this.showMenu = !this.showMenu })
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private menuRow(label: ResourceStr, action: () => void) {
    Text(label).fontSize(16).fontColor(wikiTheme.primary).width('100%').height(48)
      .padding({ left: 16, right: 16 }).onClick(() => { this.showMenu = false; action() })
  }

  @Builder
  private optionsMenu() {
    Column() {
      this.menuRow($r('app.string.menu_option_share_edit'), () => this.shareDiff())
      this.menuRow($r('app.string.menu_option_copy_link_to_clipboard'), () => this.copyDiffUrl())
      if (this.vm.fromRecentEdits) {
        this.menuRow($r('app.string.patroller_diff_menu_edit_history_title'), () => {
          this.pathStack.pushPathByName('EditHistoryListPage', { pageTitle: this.vm.pageTitle } as RoutePayload)
        })
        this.menuRow($r('app.string.talk_warn_saved_messages'), () => this.openTalkTemplates(true))
        this.menuRow($r('app.string.patroller_tasks_overflow_report'), () => { this.dialog = 'feedback' })
        this.menuRow($r('app.string.suggested_edits_learn_more'), () => { this.dialog = 'learnMore' })
      }
    }.width(264).alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper).borderRadius(8)
      .shadow({ radius: 12, color: withAlphaOf(wikiTheme.primary, 0.16), offsetX: 0, offsetY: 4 })
      .align(Alignment.TopEnd).margin({ top: 48, right: 8 })
  }

  @Builder
  private revisionColumn(from: boolean) {
    Column({ space: 4 }) {
      Text(from ? $r('app.string.revision_diff_from') : $r('app.string.revision_diff_to'))
        .fontSize(16).fontColor(wikiTheme.primary)
      Text(from ? (this.vm.revisionFromTime || '') : this.vm.revisionToTime)
        .fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(from ? wikiTheme.progressive : $r('app.color.orange500'))
      if (from && !this.vm.revisionFromUser) {
        Text($r('app.string.revision_initial_none')).fontSize(16).fontColor(wikiTheme.placeholder)
      } else {
        Text(from ? this.vm.revisionFromUser : this.vm.revisionToUser)
          .fontSize(14).fontColor(from ? wikiTheme.progressive : $r('app.color.orange500'))
           .onClick(() => {
             this.selectedUser = from ? this.vm.revisionFromUser : this.vm.revisionToUser
             this.selectedRevision = from ? this.vm.revisionFromId : this.vm.revisionToId
             this.showUserMenu = true
           })
      }
      if ((from ? this.vm.revisionFromComment : this.vm.revisionToComment).length > 0) {
        Text(from ? this.vm.revisionFromComment : this.vm.revisionToComment)
          .fontSize(14).fontColor(wikiTheme.primary)
      }
    }.width('50%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 8, top: 8, bottom: 8 })
  }

  @Builder
  private revisionHeader() {
    Column() {
      Row() {
        Text(this.vm.pageTitle).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.progressive)
          .maxLines(3).layoutWeight(1).onClick(() => this.openArticle())
        Image($r('app.media.ic_chevron_forward_white_24dp')).width(48).height(48).padding(8)
          .rotate({ angle: 180 }).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .opacity(this.vm.revisionFromId > 0 ? 1 : 0.5)
          .onClick(() => this.vm.goBackward())
        Image($r('app.media.ic_chevron_forward_white_24dp')).width(48).height(48).padding(8)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .opacity(this.vm.canGoForward ? 1 : 0.5)
          .onClick(() => this.vm.goForward())
      }.width('100%').padding({ left: 16, right: 8, bottom: 12 })
      Divider().color(wikiTheme.border).strokeWidth(0.5)
      Row() {
        this.revisionColumn(true)
        this.revisionColumn(false)
      }.alignItems(VerticalAlign.Top)
      Divider().color(wikiTheme.border).strokeWidth(0.5)
      Row({ space: 8 }) {
        if (this.vm.fromRecentEdits && this.vm.damagingProbability >= 0) {
          Text($r('app.string.edit_damage', `${this.vm.damagingProbability}%`))
            .fontSize(14).fontColor(wikiTheme.secondary).onClick(() => { this.dialog = 'quality' })
        }
        if (this.vm.fromRecentEdits && this.vm.goodFaithProbability >= 0) {
          Text($r('app.string.edit_intent', `${this.vm.goodFaithProbability}%`))
            .fontSize(14).fontColor(wikiTheme.secondary).onClick(() => { this.dialog = 'quality' })
        }
        Text(this.vm.diffSize >= 0 ? `+${this.vm.diffSize}` : `${this.vm.diffSize}`)
          .fontSize(14).fontWeight(FontWeight.Bold)
          .fontColor(this.vm.diffSize > 0 ? $r('app.color.green600') :
            (this.vm.diffSize < 0 ? $r('app.color.red500') : wikiTheme.secondary))
          .height(48)
      }.width('100%').padding({ left: 16, right: 16 })
      Divider().color(wikiTheme.border).strokeWidth(0.5)
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private diffRow(line: RevisionDiffLine) {
    Column() {
      Row() {
        Text(line.lineStart === line.lineEnd ? `${line.lineStart}` : `${line.lineStart}–${line.lineEnd}`)
          .fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).layoutWeight(1)
        if (line.type === 'same') {
          Image($r('app.media.ic_chevron_forward_white_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
            .rotate({ angle: line.expanded ? 90 : 0 })
        }
      }.height(48).padding({ left: 16 }).onClick(() => this.vm.toggleLine(line.id))
      if (line.expanded || line.type !== 'same') {
        Text(line.text).fontSize(14).fontColor(wikiTheme.primary)
          .backgroundColor(line.type === 'added' ? withAlphaOf($r('app.color.green600'), 0.18) :
            (line.type === 'removed' ? withAlphaOf($r('app.color.red500'), 0.18) : wikiTheme.paper))
          .width('100%').padding({ left: 16, right: 16, bottom: 12 })
      }
      Divider().color(wikiTheme.border).strokeWidth(0.5).margin({ left: 16, right: 16 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private action(kind: string, onClick: () => void) {
    Column() {
      if (kind === 'thank') {
        Image(this.vm.thanked ? $r('app.media.ic_heart_24') : $r('app.media.ic_heart_outline_24'))
          .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
        Text($r('app.string.thank_label')).fontSize(12).fontColor(wikiTheme.placeholder).margin({ top: 8 })
      } else if (kind === 'watch') {
        Image(this.vm.isWatched ? $r('app.media.ic_star_24') : $r('app.media.ic_baseline_star_outline_24'))
          .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
        Text(this.vm.isWatched ? $r('app.string.menu_page_unwatch') : $r('app.string.menu_page_watch'))
          .fontSize(12).fontColor(wikiTheme.placeholder).margin({ top: 8 })
      } else if (kind === 'talk') {
        Image($r('app.media.ic_notification_user_talk')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
        Text($r('app.string.talk_title')).fontSize(12).fontColor(wikiTheme.placeholder).margin({ top: 8 })
      } else {
        Image($r('app.media.ic_undo_themed_24dp')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
        Text($r('app.string.edit_undo')).fontSize(12).fontColor(wikiTheme.placeholder).margin({ top: 8 })
      }
    }.height(72).layoutWeight(1).justifyContent(FlexAlign.Center)
      .onClick(onClick)
  }

  @Builder
  private bottomActions() {
    Row() {
      if (this.vm.loggedIn && this.vm.revisionToUser !== this.vm.currentUser) {
        this.action('thank', () => { if (!this.vm.thanked) this.dialog = 'thank' })
      }
      if (this.vm.loggedIn) {
          this.action('watch', () => {
            if (!this.vm.isWatched && this.vm.hasWatchlistExpiry) this.dialog = 'watchExpiry'
            else this.vm.toggleWatch()
          })
      }
      this.action('talk', () => this.openTalkTemplates(false))
      if (this.vm.loggedIn && this.vm.revisionFromId > 0) {
        this.action('undo',
          () => { this.dialog = this.vm.hasRollbackRights && !this.vm.canGoForward ? 'undoMenu' : 'undo' })
      }
    }.width('100%').height(72).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private modal() {
    Column({ space: 12 }) {
      if (this.dialog === 'thank') {
        Image($r('app.media.ic_thank_illustration')).width(180).height(100)
        Text($r('app.string.thank_dialog_title_text')).fontSize(20).fontWeight(FontWeight.Bold)
          .fontColor(wikiTheme.primary)
        Text($r('app.string.thank_dialog_text')).fontSize(16).fontColor(wikiTheme.secondary)
        Row({ space: 16 }) {
          Text($r('app.string.thank_dialog_negative_button_text')).fontColor(wikiTheme.progressive)
            .onClick(() => { this.dialog = '' })
          Text($r('app.string.thank_dialog_positive_button_text')).fontColor(wikiTheme.progressive)
            .onClick(() => { this.vm.thank(); this.dialog = '' })
        }.width('100%').justifyContent(FlexAlign.End)
      } else if (this.dialog === 'undoMenu') {
        Text($r('app.string.edit_undo')).fontSize(16).fontColor(wikiTheme.primary)
          .onClick(() => { this.dialog = 'undo' })
        Text($r('app.string.edit_rollback')).fontSize(16).fontColor(wikiTheme.primary)
          .onClick(() => { this.dialog = 'rollback' })
      } else if (this.dialog === 'undo') {
        Text($r('app.string.edit_undo')).fontSize(20).fontColor(wikiTheme.primary)
        TextInput({ text: this.undoComment }).onChange((value: string) => { this.undoComment = value })
        Row({ space: 16 }) {
          Text($r('app.string.thank_dialog_negative_button_text')).onClick(() => { this.dialog = '' })
          Text($r('app.string.edit_undo')).onClick(() => { this.vm.undo(this.undoComment); this.dialog = '' })
        }.justifyContent(FlexAlign.End).width('100%')
      } else if (this.dialog === 'rollback') {
        Text($r('app.string.revision_rollback_dialog_title')).fontSize(20).fontColor(wikiTheme.primary)
        Row({ space: 16 }) {
          Text($r('app.string.thank_dialog_negative_button_text')).onClick(() => { this.dialog = '' })
          Text($r('app.string.edit_rollback')).onClick(() => { this.vm.rollback(); this.dialog = '' })
        }.justifyContent(FlexAlign.End).width('100%')
      } else {
        Text(this.vm.pageTitle).fontSize(16).fontColor(wikiTheme.primary)
        Text($r('app.string.thank_dialog_negative_button_text')).fontColor(wikiTheme.progressive)
          .onClick(() => { this.dialog = '' })
      }
    }.width('88%').padding(24).backgroundColor(wikiTheme.paper).borderRadius(8)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.topBar()
          if (this.vm.state === 'loading') {
            Progress({ value: 0, total: 100, type: ProgressType.Linear }).width('100%').height(4)
          } else if (this.vm.state === 'error') {
            WikiErrorView({ errorType: 'generic', backClickListener: () => this.pathStack.pop(),
              retryClickListener: () => this.vm.load() })
          } else if (this.vm.state === 'protected') {
            Column({ space: 16 }) {
              Image($r('app.media.ic_baseline_lock_24')).width(64).height(64)
                .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
              Text($r('app.string.revision_diff_protected')).fontSize(16).fontColor(wikiTheme.placeholder)
                .textAlign(TextAlign.Center)
            }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else {
            Scroll() {
              Column() {
                this.revisionHeader()
                ForEach(this.vm.lines, (line: RevisionDiffLine) => this.diffRow(line),
                  (line: RevisionDiffLine) => `${line.id}:${line.lineStart}:${line.lineEnd}:${line.type}:${line.text}:${line.expanded}`)
              }.width('100%').alignItems(HorizontalAlign.Start)
            }.layoutWeight(1).align(Alignment.TopStart)
            this.bottomActions()
            if (this.talkSuccessMessage) {
              Row({ space: 12 }) {
                Text(this.talkSuccessMessage).fontColor(wikiTheme.paper).layoutWeight(1)
                Text($r('app.string.patroller_tasks_patrol_edit_snackbar_view'))
                  .fontColor(wikiTheme.paper).fontWeight(FontWeight.Bold).onClick(() => {
                    this.talkSuccessMessage = ''
                    this.pathStack.pushPathByName('TalkTopicsPage', {
                      pageTitle: this.talkSuccessTitle, invokeSource: 'DIFF_ACTIVITY' } as RoutePayload)
                  })
              }.width('100%').padding(16).backgroundColor(wikiTheme.primary)
            }
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.showMenu) {
          Column().width('100%').height('100%').backgroundColor(Color.Transparent)
            .onClick(() => { this.showMenu = false })
          Row() {
            this.optionsMenu()
          }.width('100%').justifyContent(FlexAlign.End)
        }
        if (this.showUserMenu) {
          Column().width('100%').height('100%').backgroundColor(withAlphaOf(wikiTheme.primary, 0.36))
            .onClick(() => { this.showUserMenu = false })
          this.userPopup()
        }
        if (this.dialog && this.dialog !== 'linkPreview' && this.dialog !== 'watchExpiry') {
          Column() {
            this.modal()
          }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .backgroundColor(withAlphaOf(wikiTheme.primary, 0.36))
        }
      }.width('100%').height('100%')
      .bindSheet(this.dialog === 'linkPreview' || this.dialog === 'watchExpiry', this.sharedSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.dialog = '' }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady(async (ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const arg = ctx.pathInfo.param as ArticleEditDetailsArgs | undefined
        await this.vm.configure(this.titleText(arg?.articleTitle ?? arg?.pageTitle), arg?.pageId ?? -1,
          arg?.revisionFrom ?? -1, arg?.revisionTo ?? arg?.revisionId ?? -1,
          arg?.invokeSource ?? 'DIFF_ACTIVITY', arg?.loggedIn ?? !!mainShell.accountName,
          arg?.currentUser ?? mainShell.accountName,
          typeof arg?.articleTitle === 'string' ? 'en' : arg?.articleTitle?.wikiSite ?? 'en',
          this.getUIContext().getHostContext()!)
      })
  }
}
