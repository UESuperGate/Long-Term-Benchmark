import { RoutePayload } from '../launch/RoutePayload'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { TalkLocalStore } from './model/TalkLocalStore'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { SwipeAction } from '../configuration/components/SwipeAction/SwipeAction'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { mainShell } from '../launch/MainShell'
import { TalkTopicsPageViewModel } from './viewmodel/TalkTopicsPageViewModel'
import { TalkTopicRow } from './model/TalkTopicsPage/TalkTopicRow'
import { WatchlistExpiryDialog } from './components/WatchlistExpiryDialog/WatchlistExpiryDialog'
import { wikipediaLanguages } from '../configuration/viewmodel/WikipediaLanguagesPageViewModel'

interface TalkTitleArgs {
  text?: string
  displayText?: string
  namespace?: string
  uri?: string
  fragment?: string
  thumbUrl?: string
  languageCode?: string
}

interface TalkTopicsArgs {
  pageTitle?: TalkTitleArgs | string
  namespace?: string
  invokeSource?: string
  fragment?: string
  leadImage?: string
  pageUri?: string
}

interface TalkReplyResult {
  newRevisionId?: number
  subject?: string
  body?: string
}

interface LanguagePositionPopResult { activityResultLangPositionData?: number }

@Builder
export function TalkTopicsPageBuilder() {
  TalkTopicsPage()
}

@ComponentV2
export struct TalkTopicsPage {
  private originalPageTitle: TalkTitleArgs | string = ''
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: TalkTopicsPageViewModel = new TalkTopicsPageViewModel()
  @Local showOptions: boolean = false
  @Local showSort: boolean = false
  @Local rowMenuId: string = ''
  @Local dragging: boolean = false
  @Local showSubmitted: boolean = false
  @Local undoRevisionId: number = 0
  @Local undoSubject: string = ''
  @Local undoBody: string = ''
  @Local showWatchExpiry: boolean = false

  @Builder
  private watchSheet() {
    WatchlistExpiryDialog({ pageTitle: { wikiSite: 'en', text: this.vm.title,
      displayText: this.vm.title },
      onWatch: async () => { await this.vm.toggleWatched(); this.showWatchExpiry = false; return '' },
      onMessage: (message: string) => this.getUIContext().getPromptAction().showToast({ message: message }),
      onDismiss: () => { this.showWatchExpiry = false } })
  }

  private openTopic(item: TalkTopicRow, closeAfter: boolean = false): void {
    this.vm.toggleSeen(item, true)
    this.pathStack.pushPathByName('TalkTopicPage', {
      pageTitle: this.vm.title, topicName: item.name, topicId: item.id,
      searchQuery: this.vm.query, invokeSource: this.vm.invokeSource
    } as RoutePayload, () => {
      if (closeAfter) {
        this.pathStack.pop()
      }
    })
  }

  private openRequestedTopic(): void {
    if (this.vm.goToTopic && this.vm.targetFragment) {
      const item = this.vm.visibleRows.find((row: TalkTopicRow) =>
        row.name === this.vm.targetFragment || row.id === this.vm.targetFragment)
      if (item) {
        this.vm.goToTopic = false
        this.openTopic(item, true)
      }
    }
  }

  private openReply(): void {
    this.pathStack.pushPathByName('TalkReplyPage', {
      pageTitle: this.vm.title, invokeSource: 'TALK_TOPICS_ACTIVITY'
    } as RoutePayload, (info: PopInfo) => {
      const result = info.result as TalkReplyResult | undefined
      if (result?.newRevisionId && result.newRevisionId > 0) {
        this.undoRevisionId = result.newRevisionId
        this.undoSubject = result.subject || ''
        this.undoBody = result.body || ''
        this.showSubmitted = true
      }
      this.vm.reload()
    })
  }

  private undoSubmitted(): void {
    this.showSubmitted = false
    // TODO(data-layer) Undo the submitted revision with a CSRF token before reopening the draft.
    this.pathStack.pushPathByName('TalkReplyPage', {
      pageTitle: this.vm.title, invokeSource: 'TALK_TOPICS_ACTIVITY',
      subject: this.undoSubject, body: this.undoBody, undoRevisionId: this.undoRevisionId
    } as RoutePayload, () => this.vm.reload())
  }

  private openPage(): void {
    this.pathStack.pushPathByName('PagePage', { pageTitle: this.vm.title,
      source: 'SOURCE_TALK_TOPIC', inNewTab: true, wikiSite: this.vm.languageCode } as RoutePayload)
  }

  private share(fragment: string = ''): void {
    const url = this.vm.pageUri + (fragment ? '#' + encodeURIComponent(fragment.replace(/ /g, '_')) : '')
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.HYPERLINK, content: url, title: this.vm.title
    })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
      .catch(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }))
  }

  private option(id: string): void {
    this.showOptions = false
    switch (id) {
      case 'language':
        this.pathStack.pushPathByName('WikipediaLanguagesPage', { invokeSource: 'TALK_TOPICS_ACTIVITY' } as RoutePayload, (info: PopInfo) => {
          const result = info.result as LanguagePositionPopResult | undefined
          const position = result?.activityResultLangPositionData
          if (position !== undefined && position >= 0 && position < wikipediaLanguages.codes.length) {
            this.vm.languageCode = wikipediaLanguages.codes[position]
          }
          this.vm.reload()
        })
        break
      case 'page': this.openPage(); break
      case 'history':
        this.pathStack.pushPathByName('EditHistoryListPage', { pageTitle: this.vm.title } as RoutePayload); break
      case 'edit':
        this.pathStack.pushPathByName('EditSectionPage', {
          sectionId: -1, pageTitle: this.vm.title, invokeSource: 'TALK_TOPICS_ACTIVITY'
        } as RoutePayload, () => this.vm.reload()); break
      case 'archive':
        this.pathStack.pushPathByName('ArchivedTalkPagesPage', {
          pageTitle: this.originalPageTitle || this.vm.title, namespace: this.vm.namespace } as RoutePayload); break
      case 'watch':
        if (!this.vm.isWatched && this.vm.hasWatchlistExpiry) this.showWatchExpiry = true
        else this.vm.toggleWatched()
        break
      case 'share':
        this.share()
        break
    }
  }

  @Builder
  private icon(name: Resource, action: () => void) {
    Image(name).width(48).height(48).padding(12).supportSvg2(true)
      .colorFilter(tintFilter(wikiTheme.primary)).onClick(action)
  }

  @Builder
  private renderToolbar() {
    Row() {
      this.icon($r('app.media.ic_arrow_back_black_24dp'), () => {
        if (this.vm.searching) {
          this.vm.searching = false
          this.vm.setQuery('')
        } else {
          this.pathStack.pop()
        }
      })
      if (this.vm.searching) {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.talk_search_topics_hint') })
          .layoutWeight(1).backgroundColor(Color.Transparent).fontColor(wikiTheme.primary)
          .onChange((value: string) => this.vm.setQuery(value))
      } else {
        Text(this.vm.namespace + ': ' + this.vm.title).layoutWeight(1).fontSize(20)
          .fontColor(wikiTheme.primary).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .onClick(() => this.openPage())
        if (this.vm.loggedIn) {
          NotificationButtonView({ unreadCount: this.vm.unreadCount,
            action: () => this.pathStack.pushPathByName('NotificationPage', undefined) })
        }
        if (!this.vm.goToTopic) {
          this.icon($r('app.media.ic_more_vert_white_24dp'), () => this.showOptions = !this.showOptions)
        }
      }
    }.height(56).width('100%').padding({ left: 4, right: 4 })
      .background(wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  @Builder
  private searchHeader() {
    Column() {
      if (this.vm.leadImage && !this.vm.isUserTalk) {
        Image(this.vm.leadImage).width('100%').height(86).objectFit(ImageFit.Cover)
          .margin({ bottom: 16 })
      }
      Row() {
        Image($r('app.media.ic_search_white_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
          .onClick(() => this.vm.searching = true)
        Text($r('app.string.talk_search_topics_hint')).layoutWeight(1).fontSize(14)
          .fontColor(wikiTheme.secondary).onClick(() => this.vm.searching = true)
        Image($r('app.media.ic_baseline_tune_24')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => this.showSort = !this.showSort)
      }.height(48).width('100%').justifyContent(FlexAlign.Start).backgroundColor(wikiTheme.background)
        .borderRadius(22)
      Blank().height(16)
    }.width('100%').padding({ left: 16, right: 16 })
  }

  @Builder
  private topic(item: TalkTopicRow) {
    Column() {
      Row() {
        Text(item.title || $r('app.string.talk_no_subject')).fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor(item.seen ? wikiTheme.inactive : wikiTheme.primary)
          .lineHeight(21).layoutWeight(1).margin({ top: 10 })
          .onClick(() => this.openTopic(item))
        Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => this.rowMenuId = this.rowMenuId === item.id ? '' : item.id)
      }.width('100%')
      if (item.headerTemplate && item.otherContent) {
        Text(item.otherContent).fontSize(14).lineHeight(20).fontColor(wikiTheme.primary)
          .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ bottom: 8 })
        Text($r('app.string.read_more_section')).fontSize(14).fontWeight(FontWeight.Medium)
          .fontColor(wikiTheme.progressive).onClick(() => this.openTopic(item))
      } else {
        if (this.vm.isUserTalk && item.author) {
          Row() {
            Image($r('app.media.ic_user_avatar')).width(16).height(16).supportSvg2(true)
              .colorFilter(tintFilter(item.seen ? wikiTheme.inactive : wikiTheme.progressive))
            Text(item.author).fontSize(14).fontWeight(FontWeight.Bold)
              .fontColor(item.seen ? wikiTheme.inactive : wikiTheme.progressive)
              .margin({ left: 8 })
          }.margin({ top: 8, bottom: 8 })
          Text(item.lastComment).fontSize(14).lineHeight(22).fontColor(item.seen ? wikiTheme.inactive : wikiTheme.primary)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ bottom: 8 })
        }
        Row() {
          if (item.replyCount > 0) {
            Image($r('app.media.ic_reply_24')).width(16).height(16).supportSvg2(true)
              .colorFilter(tintFilter(item.seen ? wikiTheme.inactive : wikiTheme.placeholder))
            Text(item.replyCount.toString()).fontSize(14).fontWeight(FontWeight.Bold)
              .fontColor(item.seen ? wikiTheme.inactive : wikiTheme.placeholder)
              .margin({ left: 8, right: 8 })
          }
          Text(item.lastDate).fontSize(14).fontColor(item.seen ? wikiTheme.inactive : wikiTheme.placeholder)
        }.margin({ top: 6, bottom: 8 })
      }
      if (this.rowMenuId === item.id) {
        Column() {
          if (!item.headerTemplate) {
            Text(item.subscribed ? $r('app.string.talk_list_item_overflow_subscribed') :
              $r('app.string.talk_list_item_overflow_subscribe')).onClick(() => {
                this.vm.toggleSubscribed(item); this.rowMenuId = ''
              })
          }
          Text(item.seen ? $r('app.string.talk_list_item_overflow_mark_as_unread') :
            $r('app.string.talk_list_item_overflow_mark_as_read')).onClick(() => {
              this.vm.toggleSeen(item); this.rowMenuId = ''
            })
          Text($r('app.string.talk_list_item_overflow_share')).onClick(() => {
            this.share(item.name)
            this.rowMenuId = ''
          })
        }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(wikiTheme.background)
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .backgroundColor(wikiTheme.paper).border({ width: { bottom: 1 }, color: wikiTheme.border })
  }

  @Builder
  private list() {
    List() {
      if (!this.vm.searching) {
        ListItem() { this.searchHeader() }
      }
      ForEach(this.vm.visibleRows, (item: TalkTopicRow) => {
        ListItem() { this.topic(item) }
          .swipeAction({ end: () => {
            if (!item.headerTemplate) {
              SwipeAction({ swipeColor: wikiTheme.progressive,
                swipeIcon: item.seen ? $r('app.media.ic_outline_email_24') : $r('app.media.ic_outline_drafts_24'),
                swipeIconTint: $r('app.color.white'), swipeIconAndTextFromTag: true,
                text: item.seen ? $r('app.string.talk_list_item_swipe_mark_as_unread') :
                  $r('app.string.talk_list_item_swipe_mark_as_read'),
                onSwipe: () => this.vm.toggleSeen(item) })
            }
          } })
      }, (item: TalkTopicRow) => item.id + ':' + item.seen + ':' + item.subscribed + ':' +
        item.title + ':' + item.lastComment + ':' + item.lastDate + ':' + item.replyCount)
    }.width('100%').height('100%').padding({ bottom: 100 })
      .onAppear(() => this.openRequestedTopic())
  }

  @Builder
  private empty() {
    Column() {
      Image($r('app.media.talk_page_empty_state_illustration_light'))
        .width('100%').height(180).objectFit(ImageFit.Contain).supportSvg2(true)
      Text($r('app.string.talk_page_empty_title')).fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
        .margin({ left: 32, right: 32, top: 8, bottom: 8 })
      Text($r('app.string.talk_page_empty_content')).fontSize(16).fontColor(wikiTheme.primary)
        .textAlign(TextAlign.Center).margin({ left: 32, right: 32, top: 8, bottom: 8 })
    }.width('100%').justifyContent(FlexAlign.Center).hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  private sortMenu() {
    Column() {
      Text($r('app.string.talk_overflow_sort_by')).fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(wikiTheme.primary).padding({ left: 16, right: 16, top: 13, bottom: 13 })
      this.sortRow($r('app.string.talk_overflow_sort_date_published'), 0)
      this.sortRow($r('app.string.talk_overflow_sort_date_updated'), 4)
      this.sortRow($r('app.string.talk_overflow_sort_topic_name'), 2)
    }.width(220).alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      .borderRadius(8).shadow({ radius: 8, color: wikiTheme.border, offsetX: 0, offsetY: 2 })
  }

  @Builder
  private sortRow(label: ResourceStr, base: number) {
    Row() {
      Text(this.vm.sortMode === base || this.vm.sortMode === base + 1 ? '✓' : ' ')
        .fontSize(16).fontColor(wikiTheme.placeholder).width(40)
      Text(label).fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
      if (this.vm.sortMode === base || this.vm.sortMode === base + 1) {
        Text(this.vm.sortMode === base ? '↓' : '↑').fontSize(16).fontColor(wikiTheme.secondary)
      }
    }.width('100%').padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .onClick(() => {
        this.vm.setSort(this.vm.sortMode === base + 1 ? base : base + 1)
        this.showSort = false
      })
  }

  @Builder
  private options() {
    Column() {
      if (this.vm.isUserTalk) {
        this.optionRow($r('app.string.langlinks_activity_title'), 'language')
        this.optionRow($r('app.string.menu_option_user_page'), 'page')
      } else if (this.vm.invokeSource !== 'ARCHIVED_TALK_ACTIVITY') {
        this.optionRow($r('app.string.button_continue_to_article'), 'page')
      }
      this.optionRow($r('app.string.menu_page_edit_history'), 'history')
      this.optionRow($r('app.string.menu_page_article_share'), 'share')
      if (this.vm.loggedIn) {
        if (this.vm.isWatched) {
          this.optionRow($r('app.string.menu_page_unwatch'), 'watch')
        } else {
          this.optionRow($r('app.string.menu_page_watch'), 'watch')
        }
        this.optionRow($r('app.string.menu_option_edit_source'), 'edit')
      }
      this.optionRow($r('app.string.menu_page_archive'), 'archive')
    }.width(240).alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      .borderRadius(8).shadow({ radius: 8, color: wikiTheme.border, offsetX: 0, offsetY: 2 })
  }

  @Builder
  private optionRow(label: ResourceStr, id: string) {
    Text(label).fontSize(16).fontColor(wikiTheme.primary).width('100%')
      .padding({ left: 16, right: 16, top: 13, bottom: 13 }).onClick(() => this.option(id))
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        Refresh({ refreshing: this.vm.loading }) {
          Stack({ alignContent: Alignment.TopStart }) {
            if (this.vm.loading) {
              LoadingProgress().width('100%').height('100%').color(wikiTheme.progressive)
            } else if (this.vm.error) {
              WikiErrorView({ errorType: 'generic', caught: this.vm.error,
                retryClickListener: () => this.vm.reload(), backClickListener: () => this.pathStack.pop() })
            } else if (this.vm.searching && this.vm.visibleRows.length === 0) {
              Text($r('app.string.search_results_count_zero')).fontSize(16).fontColor(wikiTheme.primary)
                .width('100%').textAlign(TextAlign.Center).margin({ top: 56 })
            } else if (this.vm.visibleRows.length === 0) {
              this.empty()
            } else {
              this.list()
            }
            if (!this.vm.loading && !this.vm.error && !this.vm.searching) {
              Row() {
                Button() {
                  Row({ space: 8 }) {
                    Image($r('app.media.ic_add_gray_white_24dp')).width(24).height(24).supportSvg2(true)
                    Text($r('app.string.talk_new_topic')).fontSize(14).fontColor($r('app.color.white'))
                  }.alignItems(VerticalAlign.Center)
                }.height(56).backgroundColor(wikiTheme.progressive).onClick(() => this.openReply())
              }.width('100%').height('100%').justifyContent(FlexAlign.End).alignItems(VerticalAlign.Bottom)
                .padding(16).hitTestBehavior(HitTestMode.Transparent)
            }
            if (this.showSubmitted) {
              Column() {
                Row() {
                  Text($r('app.string.talk_new_topic_submitted')).layoutWeight(1).fontSize(14)
                    .fontColor($r('app.color.white'))
                  Text($r('app.string.talk_snackbar_undo')).fontSize(14)
                    .fontColor($r('app.color.white')).onClick(() => this.undoSubmitted())
                }.width('100%').justifyContent(FlexAlign.Start).padding(16).backgroundColor(wikiTheme.primary)
              }.width('100%').height('100%').justifyContent(FlexAlign.End)
                .padding({ bottom: 88 }).hitTestBehavior(HitTestMode.Transparent)
            }
            if (this.showOptions) {
              Column() { this.options() }.width('100%').alignItems(HorizontalAlign.End)
                .hitTestBehavior(HitTestMode.Transparent)
            }
            if (this.showSort) {
              Column() { this.sortMenu() }.width('100%').alignItems(HorizontalAlign.End)
                .padding({ top: 48, right: 8 }).hitTestBehavior(HitTestMode.Transparent)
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
              this.dragging = false
              this.vm.reload()
            }
          })
      }.width('100%').height('100%')
      .bindSheet(this.showWatchExpiry, this.watchSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showWatchExpiry = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.setStore(new TalkLocalStore(this.getUIContext().getHostContext() as common.UIAbilityContext))
        const params = (ctx.pathInfo.param as TalkTopicsArgs | undefined) ?? {}
        const titleArg = params.pageTitle
        this.originalPageTitle = titleArg ?? ''
        const title = typeof titleArg === 'string' ? titleArg : titleArg?.displayText || titleArg?.text || ''
        const namespace = params.namespace || (typeof titleArg === 'string' ? '' : titleArg?.namespace) || ''
        const fragment = params.fragment || (typeof titleArg === 'string' ? '' : titleArg?.fragment) || ''
        const leadImage = params.leadImage || (typeof titleArg === 'string' ? '' : titleArg?.thumbUrl) || ''
        const pageUri = params.pageUri || (typeof titleArg === 'string' ? '' : titleArg?.uri) || ''
        this.vm.configure(title, namespace, params.invokeSource || '', fragment, leadImage, pageUri)
        this.vm.loggedIn = mainShell.accountName.length > 0
        this.vm.unreadCount = mainShell.unreadCount
      })
      .onBackPressed(() => {
        if (this.vm.searching) {
          this.vm.searching = false
          this.vm.setQuery('')
          return true
        }
        return false
      })
  }
}
