import { RoutePayload } from '../launch/RoutePayload'
import { pasteboard } from '@kit.BasicServicesKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { TalkTopicPageViewModel } from './viewmodel/TalkTopicPageViewModel'
import { TalkReplyItem } from './model/TalkTopicPage/TalkReplyItem'
import { UserTalkPopupHelperDialog } from './components/UserTalkPopupHelperDialog/UserTalkPopupHelperDialog'

interface TalkTopicTitleArg {
  text?: string
  displayText?: string
  uri?: string
}

interface TalkTopicArgs {
  pageTitle?: TalkTopicTitleArg | string
  topicName?: string
  topicId?: string
  replyId?: string
  searchQuery?: string
  sectionId?: number
  loggedIn?: boolean
}

interface TalkReplyResult {
  newRevisionId?: number
  subject?: string
  body?: string
  topicId?: string
}

@Builder
export function TalkTopicPageBuilder() {
  TalkTopicPage()
}

@ComponentV2
export struct TalkTopicPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: TalkTopicPageViewModel = new TalkTopicPageViewModel()
  @Local showOptions: boolean = false
  @Local rowMenuId: string = ''
  @Local showLoginDialog: boolean = false
  @Local showUndo: boolean = false
  @Local showUserPopup: boolean = false
  @Local selectedUser: string = ''

  private plain(html: string): string {
    return html.replace(/<[^>]*>/g, '').replace(/&amp;/g, '&').replace(/&nbsp;/g, ' ')
  }

  private highlighted(html: string): string {
    const query = this.vm.query.trim()
    if (!query) return html
    const escaped = query.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
    const match = new RegExp(escaped, 'gi')
    return html.split(/(<[^>]+>)/g).map((part: string) => part.startsWith('<') ? part :
      part.replace(match, '<mark>$&</mark>')).join('')
  }

  private share(url: string, title: string): void {
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.HYPERLINK, content: url, title: title
    })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
      .catch(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }))
  }

  private shareTopic(): void {
    this.share(this.vm.pageUri + '#' + encodeURIComponent(this.plain(this.vm.topicHtml || this.vm.topicName).replace(/ /g, '_')),
      this.plain(this.vm.topicHtml || this.vm.topicName))
  }

  private shareReply(item: TalkReplyItem): void {
    this.share(this.vm.pageUri + '#' + encodeURIComponent(item.id), this.plain(item.html))
  }

  private copyReply(item: TalkReplyItem): void {
    pasteboard.getSystemPasteboard().setData(
      pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.plain(item.html)))
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.text_copied') })
  }

  private openReply(item?: TalkReplyItem): void {
    const topic = item ?? new TalkReplyItem()
    this.pathStack.pushPathByName('TalkReplyPage', {
      pageTitle: this.vm.pageTitle, topicHtml: this.vm.topicHtml, topicId: this.vm.topicId,
      item: topic, invokeSource: 'TALK_TOPIC_ACTIVITY',
      undoSubject: this.vm.undoSubject, undoBody: this.vm.undoBody
    } as RoutePayload, async (popInfo: PopInfo) => {
      const result = popInfo.result as TalkReplyResult | undefined
      if (result?.newRevisionId !== undefined) {
        this.vm.undoRevisionId = result.newRevisionId
        this.vm.undoSubject = result.subject ?? ''
        this.vm.undoBody = result.body ?? ''
        this.vm.undoTopicId = result.topicId ?? ''
        this.showUndo = true
        await this.vm.reload()
      }
    })
  }

  private openLink(url: string): void {
    if (url.toLowerCase().includes('file:')) {
      this.pathStack.pushPathByName('FilePagePage', { pageTitle: url } as RoutePayload)
    } else if (url.includes('diff=')) {
      this.pathStack.pushPathByName('ArticleEditDetailsPage', { pageTitle: this.vm.pageTitle, revisionId: url } as RoutePayload)
    } else {
      this.selectedUser = url
      this.showUserPopup = true
    }
  }

  private editSource(): void {
    this.pathStack.pushPathByName('EditSectionPage', {
      pageTitle: this.vm.pageTitle, sectionId: this.vm.sectionId, invokeSource: 'TALK_TOPIC_ACTIVITY'
    } as RoutePayload, async (popInfo: PopInfo) => {
      if (popInfo.result) await this.vm.reload()
    })
  }

  @Builder
  private icon(resource: Resource, action: () => void) {
    Image(resource).width(48).height(48).padding(12).supportSvg2(true)
      .colorFilter(tintFilter(wikiTheme.primary)).onClick(action)
  }

  @Builder
  private renderToolbar() {
    Row() {
      this.icon($r('app.media.ic_arrow_back_black_24dp'), () => {
        if (this.vm.searching) this.vm.setSearch(false)
        else this.pathStack.pop()
      })
      if (this.vm.searching) {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.talk_search_find_in_talk_topics_hint') })
          .layoutWeight(1).backgroundColor(Color.Transparent).fontColor(wikiTheme.primary)
          .onChange((value: string) => this.vm.setQuery(value))
      } else {
        Text(this.plain(this.vm.topicHtml || this.vm.topicName)).layoutWeight(1).fontSize(20)
          .fontColor(wikiTheme.primary).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.vm.replies.length > 0) {
          this.icon($r('app.media.ic_find_in_page_24px'), () => {
            this.vm.expandAll(true)
            this.vm.setSearch(true)
          })
        }
        this.icon($r('app.media.ic_more_vert_white_24dp'), () => this.showOptions = !this.showOptions)
      }
    }.height(56).width('100%').background(wikiTheme.paper,
      { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  @Builder
  private menuRow(label: Resource, action: () => void) {
    Text(label).fontSize(16).fontColor(wikiTheme.primary).width('100%').height(48)
      .padding({ left: 16, right: 16 }).onClick(() => {
        this.showOptions = false
        this.rowMenuId = ''
        action()
      })
  }

  @Builder
  private topicMenu() {
    Column() {
      if (this.vm.hasNestedReplies()) {
        if (this.vm.isFullyExpanded()) {
          this.menuRow($r('app.string.talk_menu_collapse_threads'), () => this.vm.expandAll(false))
        } else {
          this.menuRow($r('app.string.talk_menu_expand_threads'), () => this.vm.expandAll(true))
        }
      }
      this.menuRow($r('app.string.talk_list_item_overflow_share'), () => this.shareTopic())
      if (this.vm.loggedIn) {
        this.menuRow($r('app.string.menu_option_edit_source'), () => this.editSource())
      }
    }.width(240).alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      .borderRadius(8).shadow({ radius: 8, color: wikiTheme.border, offsetX: 0, offsetY: 2 })
  }

  @Builder
  private header() {
    Column() {
      HtmlText({ text: this.highlighted(this.vm.pageTitle), style: { size: 20, weight: FontWeight.Bold }, lineHeight: 28,
        linkInteractionListener: (url: string) => this.openLink(url) })
      if (this.vm.topicHtml.length > 0 || this.vm.topicName.length > 0) {
        HtmlText({ text: this.highlighted(this.vm.topicHtml || this.vm.topicName), style: { size: 20 }, lineHeight: 28,
          linkInteractionListener: (url: string) => this.openLink(url) })
          .margin({ top: 4 })
      } else {
        Text($r('app.string.talk_no_subject')).fontSize(20).fontColor(wikiTheme.primary).margin({ top: 4 })
      }
      if (this.vm.topicName.length > 2) {
        Row() {
          Image(this.vm.subscribed ? $r('app.media.ic_notifications_active') :
            $r('app.media.ic_notifications_black_24dp')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(this.vm.subscribed ? wikiTheme.secondary : wikiTheme.progressive))
          Text(this.vm.subscribed ? $r('app.string.talk_list_item_overflow_subscribed') :
            $r('app.string.talk_list_item_overflow_subscribe'))
            .fontSize(14).fontColor(this.vm.subscribed ? wikiTheme.secondary : wikiTheme.progressive)
        }.height(48).padding({ left: 12, right: 12 }).margin({ top: 8, bottom: 16 })
          .backgroundColor(wikiTheme.background).onClick(async () => {
            if (this.vm.loggedIn) await this.vm.toggleSubscription()
            else this.showLoginDialog = true
          })
      }
      if (this.vm.otherContent.length > 0) {
        HtmlText({ text: this.highlighted(this.vm.otherContent), style: { size: 14 }, lineHeight: 22.4,
          linkInteractionListener: (url: string) => this.openLink(url) })
          .margin({ top: 16, bottom: 16 })
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16 })
  }

  @Builder
  private reply(item: TalkReplyItem) {
    Column() {
      if (item.level <= 2) Blank().height(0.5).width('100%').backgroundColor(wikiTheme.border)
      Row() {
        Image($r('app.media.ic_user_avatar')).width(24).height(24).padding(3).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.progressive))
        Column() {
          Row() {
            Text(item.author).fontSize(16).fontColor(wikiTheme.progressive).layoutWeight(1)
              .onClick(() => {
                this.selectedUser = item.author
                this.showUserPopup = true
              })
            Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
              .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
              .onClick(() => this.rowMenuId = this.rowMenuId === item.id ? '' : item.id)
          }.width('100%')
          Text(item.timestamp).fontSize(14).fontColor(wikiTheme.secondary).margin({ top: 6 })
          HtmlText({ text: this.highlighted(item.html), linkInteractionListener: (url: string) => this.openLink(url) })
            .margin({ top: 6, right: 16 })
          Row() {
            Image($r('app.media.ic_reply_24')).width(24).height(24).supportSvg2(true)
              .colorFilter(tintFilter(item.isFirstTopLevel ? $r('app.color.white') : wikiTheme.progressive))
            Text($r('app.string.talk_add_reply')).fontSize(14)
              .fontColor(item.isFirstTopLevel ? $r('app.color.white') : wikiTheme.progressive)
          }.height(48).padding({ left: 12, right: 12 }).margin({ top: 6, bottom: 16 })
            .backgroundColor(item.isFirstTopLevel ? wikiTheme.progressive : wikiTheme.background)
            .onClick(() => this.openReply(item))
          if (item.level > 1 && item.replies.length > 0) {
            Row() {
              Image(item.isExpanded ? $r('app.media.ic_arrow_drop_down_black_24dp') :
                $r('app.media.ic_arrow_forward_24')).width(24).height(24).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.progressive))
              Text(item.isExpanded ? $r('app.plural.talk_hide_replies_count', item.replies.length, item.replies.length) :
                $r('app.plural.talk_show_replies_count', item.replies.length, item.replies.length))
                .fontSize(14).fontColor(wikiTheme.progressive).layoutWeight(1).maxLines(1)
            }.height(48).width('100%').onClick(() => this.vm.toggleReply(item.id))
          }
          if (this.rowMenuId === item.id) {
            Column() {
              this.menuRow($r('app.string.talk_list_item_overflow_share'), () => this.shareReply(item))
              this.menuRow($r('app.string.talk_menu_copy_text'), () => this.copyReply(item))
            }.width(220).backgroundColor(wikiTheme.paper).borderRadius(8)
              .shadow({ radius: 8, color: wikiTheme.border, offsetX: 0, offsetY: 2 })
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 4 })
      }.width('100%').alignItems(VerticalAlign.Top).padding({ left: 16, top: 16 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private loginDialog() {
    Column() {
      Text($r('app.string.talk_login_to_subscribe_dialog_title')).fontSize(20)
        .fontColor(wikiTheme.primary).fontWeight(FontWeight.Medium)
      Text($r('app.string.talk_login_to_subscribe_dialog_content')).fontSize(16)
        .fontColor(wikiTheme.primary).margin({ top: 16, bottom: 24 })
      Row() {
        Text($r('app.string.onboarding_maybe_later')).fontColor(wikiTheme.progressive)
          .onClick(() => this.showLoginDialog = false)
        Blank().layoutWeight(1)
        Text($r('app.string.login_join_wikipedia')).fontColor(wikiTheme.progressive)
          .onClick(() => {
            this.showLoginDialog = false
          this.pathStack.pushPathByName('LoginPage', { login_request_source: 'SUBSCRIBE' } as RoutePayload, async (popInfo: PopInfo) => {
        if (popInfo.result === 1 || popInfo.result === true) {
                this.vm.loggedIn = true
                await this.vm.toggleSubscription()
              }
            })
          })
      }.width('100%')
    }.width('88%').padding(24).alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper).borderRadius(8)
  }

  @Builder
  private userPopup() {
    UserTalkPopupHelperDialog({ pageTitle: { wikiSite: 'en', text: this.selectedUser },
      revisionId: 0, pageId: 0, mode: 'menu', onDismiss: () => { this.showUserPopup = false },
      onProfile: () => this.pathStack.pushPathByName('PagePage', {
        pageTitle: `User:${this.selectedUser}`, source: 'SOURCE_TALK_TOPIC' } as RoutePayload),
      onTalk: () => this.pathStack.pushPathByName('TalkTopicsPage', {
        pageTitle: `User talk:${this.selectedUser}`, invokeSource: 'TALK_TOPICS_ACTIVITY' } as RoutePayload),
      onContributions: () => this.pathStack.pushPathByName('UserContribListPage', {
        userName: this.selectedUser } as RoutePayload) })
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.loading) {
            Progress({ value: 0, total: 100, type: ProgressType.Linear }).width('100%').height(4).color(wikiTheme.progressive)
          } else if (this.vm.error) {
            Column() {
              WikiErrorView({ errorType: 'generic', caught: this.vm.error,
                retryClickListener: async () => await this.vm.reload(), backClickListener: () => this.pathStack.pop() })
            }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          } else {
            List() {
              ListItem() { this.header() }
              ForEach(this.vm.visibleReplies, (item: TalkReplyItem) => {
                ListItem() { this.reply(item) }
              }, (item: TalkReplyItem) => item.id + ':' + item.isExpanded.toString() + ':' + item.html)
            }.width('100%').height('100%').edgeEffect(EdgeEffect.Spring)
              .onReachStart(async () => await this.vm.reload())
          }
          if (this.showOptions) {
            Column() { this.topicMenu() }.width('100%').height('100%')
              .alignItems(HorizontalAlign.End).hitTestBehavior(HitTestMode.Transparent)
          }
          if (this.showUndo && this.vm.undoRevisionId >= 0) {
            Column() {
              Blank().layoutWeight(1)
              Row() {
                Text($r('app.string.talk_response_submitted')).fontColor($r('app.color.white')).layoutWeight(1)
                Text($r('app.string.talk_snackbar_undo')).fontColor($r('app.color.white')).onClick(async () => {
                  this.showUndo = false
                  await this.vm.undo()
                  const target = this.vm.visibleReplies.find((item: TalkReplyItem) => item.id === this.vm.undoTopicId)
                  if (target) this.openReply(target)
                })
              }.width('100%').padding(16).backgroundColor(wikiTheme.primary)
            }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
          }
          if (this.showLoginDialog) {
            Column() { this.loginDialog() }.width('100%').height('100%')
              .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
              .backgroundColor(withAlphaOf(wikiTheme.primary, 0.4))
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .bindSheet(this.showUserPopup, this.userPopup(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showUserPopup = false }
      })
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.loadPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext)
        const args = (ctx.pathInfo.param as TalkTopicArgs | undefined) ?? {}
        const title = typeof args.pageTitle === 'string' ? args.pageTitle :
          args.pageTitle?.displayText || args.pageTitle?.text || ''
        const uri = typeof args.pageTitle === 'string' ? '' : args.pageTitle?.uri || ''
        this.vm.configure(title, uri, args.topicName ?? '', args.topicId ?? '', args.searchQuery ?? '',
          args.replyId ?? '', args.sectionId ?? -1, args.loggedIn ?? false)
      })
  }
}
