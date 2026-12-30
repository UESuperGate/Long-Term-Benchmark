import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor as utd } from '@kit.ArkData'
import { WikiSite } from '../shared/WikiSite'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { mainShell } from '../launch/MainShell'
import { ReadingListItemView } from '../configuration/components/ReadingListItemView/ReadingListItemView'
import { WikiReadingList, ReadingListCallbacks } from '../configuration/components/ReadingListItemView/ReadingListItemViewModels'
import { SwipeAction } from '../configuration/components/SwipeAction/SwipeAction'
import { PageItemView } from '../configuration/components/PageItemView/PageItemView'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { SearchEmptyView } from '../configuration/components/SearchEmptyView/SearchEmptyView'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { ListArticle, ReadingArgs, pageTitle } from './model/ReadingListPage/ReadingState'
import { ReadingListPageViewModel } from './viewmodel/ReadingListPageViewModel'
import { CollectionStore } from './model/CollectionStore'
import { AddToReadingListDialog } from './components/AddToReadingListDialog/AddToReadingListDialog'
import { SaveArticleSheetDialog } from './components/SaveArticleSheetDialog/SaveArticleSheetDialog'
import { SaveCollectionUiModel } from './model/SaveArticleSheetDialog/SaveArticleSheetModels'
import { ReadingListItemActionsDialog } from './components/ReadingListItemActionsDialog/ReadingListItemActionsDialog'
import { ReadingListBehaviorsUtilDialog } from './components/ReadingListBehaviorsUtilDialog/ReadingListBehaviorsUtilDialog'
import { ReadingListBehaviorsUtilDialog2 } from './components/ReadingListBehaviorsUtilDialog2/ReadingListBehaviorsUtilDialog2'

@Builder
export function ReadingListPageBuilder() {
  ReadingListPage()
}

@ComponentV2
export struct ReadingListPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ReadingListPageViewModel = new ReadingListPageViewModel()
  @Local scrollDistance: number = 0
  @Local refreshing: boolean = false
  @Local tooltip: boolean = false
  @Local moveSheet: boolean = false
  // OVERLAY: ReadingListItemActionsDialog
  @Local itemActions: boolean = false
  // OVERLAY: AddToReadingListDialog
  @Local addSheet: boolean = false
  // OVERLAY: SaveArticleSheetDialog
  @Local manageSheet: boolean = false
  // OVERLAY: ReadingListBehaviorsUtilDialog
  @Local confirmDelete: boolean = false
  // OVERLAY: ReadingListBehaviorsUtilDialog2
  @Local confirmDownload: boolean = false
  private scroller: Scroller = new Scroller()

  private str(res: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(res.id)
  }

  private load(args: ReadingArgs): void {
    CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
    const recommended = args.readingListMode === 'RECOMMENDED'
    const preview = args.readingListMode === 'PREVIEW'
    const name = this.str($r('app.string.default_reading_list_name'))
    this.vm.init(args, name, recommended ? this.str($r('app.string.recommended_reading_list_title')) :
      preview ? this.str($r('app.string.reading_lists_preview_header_title')) : name,
      recommended ? this.str($r('app.string.recommended_reading_list_page_description_weekly')) :
      preview ? new Date().toLocaleString() : '')
    if ((recommended && !CollectionStore.getBoolean('recommendedReadingListEnabled', args.recommendedEnabled ?? false)) ||
      args.state === 'missing') {
      this.pathStack.pop()
      return
    }
    if (recommended && !args.onboardingShown && this.vm.status === 'ready') {
      this.vm.notify($r('app.string.recommended_reading_list_page_snackbar', 5,
        this.str($r('app.string.recommended_reading_list_page_snackbar_week')).toLowerCase()), 'customize')
    }
    if (!preview && !recommended && !args.tooltipShown) {
      setTimeout(() => { this.tooltip = true }, 500)
      setTimeout(() => { this.tooltip = false }, 5500)
    }
  }

  private home(): void {
    mainShell.allArticles = false
    mainShell.select('ReadingListsFragment')
    this.pathStack.clear()
  }

  private back(): void {
    if (this.itemActions) this.itemActions = false
    else if (this.addSheet) this.addSheet = false
    else if (this.manageSheet) this.manageSheet = false
    else if (this.confirmDelete) this.confirmDelete = false
    else if (this.confirmDownload) this.confirmDownload = false
    else if (this.vm.dialog) this.vm.dialog = ''
    else if (this.vm.action) this.vm.closeAction()
    else if (this.vm.external) this.home()
    else this.pathStack.pop()
  }

  private openList(list: WikiReadingList): void {
    this.vm.closeAction()
    const args: ReadingArgs = { readingListId: list.id, readingListTitle: list.listTitle, description: list.description,
      lists: this.vm.lists, articles: this.vm.articles }
    this.pathStack.pushPathByName('ReadingListPage', args)
  }

  private preview(): void {
    this.vm.draft = this.vm.list.listTitle + ' ' + new Date().toLocaleString()
    this.vm.selected = this.vm.visible().map(a => a.id)
    this.vm.dialog = 'preview'
  }

  private offline(save: boolean): void {
    if (save && this.vm.needsWifiConfirmation) this.confirmDownload = true
    else this.vm.offline(save)
  }

  private toggleOffline(article: ListArticle): void {
    this.vm.pending = [article]
    if (article.offline && this.vm.containing(article).length > 1) this.vm.dialog = 'remove'
    else this.offline(!article.offline)
  }

  private listAction(list: WikiReadingList, action: string): void {
    this.vm.target = list
    if (action === 'rename') this.vm.edit(list, action)
    else if (action === 'delete') this.confirmDelete = true
    else if (action === 'save' || action === 'remove') {
      this.vm.pending = this.vm.articles.filter(a => a.listId === list.id)
      this.offline(action === 'save')
    } else {
      // TODO(data-layer) Share/export the encoded list through the platform chooser.
      this.vm.command = action
    }
  }

  private callbacks(): ReadingListCallbacks {
    return {
      onClick: l => { if (this.vm.query) this.openList(l) },
      onRename: l => this.listAction(l, 'rename'),
      onDelete: l => this.listAction(l, 'delete'),
      onSaveAllOffline: l => this.listAction(l, 'save'),
      onRemoveAllOffline: l => this.listAction(l, 'remove'),
      onShare: l => this.listAction(l, 'share'),
      onExport: l => this.listAction(l, 'export'),
      onSaveToList: () => this.preview(),
      onNotification: () => {
        if (this.vm.notifications) this.vm.dialog = 'notifications'
        else this.vm.notifications = true
      },
      onCustomize: () => this.pathStack.pushPathByName('RecommendedReadingListSettingsPage', undefined),
      onAbout: () => {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext
        context.startAbility({ action: 'ohos.want.action.viewData', uri: this.str($r('app.string.recommended_reading_list_url')) })
          .catch(() => { this.vm.status = 'error' })
      }
    }
  }

  private multi(action: string): void {
    this.vm.transferAction = action
    this.vm.stage()
    if (!this.vm.pending.length) return
    if (action === 'move') this.moveSheet = true
    else if (action === 'add') this.addSheet = true
    else if (action === 'delete') this.vm.remove()
    else this.offline(action === 'save')
  }

  @Builder
  selectionMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.reading_list_action_menu_remove_from_offline') }).onClick(() => this.multi('remove'))
      MenuItem({ content: $r('app.string.reading_list_action_menu_save_for_offline') }).onClick(() => this.multi('save'))
      MenuItem({ content: $r('app.string.reading_list_action_menu_add_to_another_list') }).onClick(() => this.multi('add'))
      MenuItem({ content: $r('app.string.reading_list_action_menu_move_to_another_list') }).onClick(() => this.multi('move'))
    }
  }

  @Builder
  listMenu() {
    Menu() {
      if (this.vm.list.listTitle !== this.vm.defaultName) {
        MenuItem({ content: $r('app.string.reading_list_menu_rename') }).onClick(() => this.listAction(this.vm.list, 'rename'))
      }
      MenuItem({ content: $r('app.string.reading_list_action_menu_save_all_for_offline') }).onClick(() => this.listAction(this.vm.list, 'save'))
      MenuItem({ content: $r('app.string.reading_list_action_menu_remove_all_from_offline') }).onClick(() => this.listAction(this.vm.list, 'remove'))
      MenuItem({ content: $r('app.string.reading_list_menu_export') }).onClick(() => this.listAction(this.vm.list, 'export'))
      MenuItem({ content: $r('app.string.reading_list_menu_select') }).onClick(() => { this.vm.action = 'select' })
      if (this.vm.list.listTitle !== this.vm.defaultName) {
        MenuItem({ content: $r('app.string.reading_list_menu_delete') }).onClick(() => this.listAction(this.vm.list, 'delete'))
      }
      MenuItem({ content: $r('app.string.reading_list_share_menu_label') }).onClick(() => this.listAction(this.vm.list, 'share'))
    }
  }

  @Builder
  sortMenu() {
    Menu() {
      MenuItem({ content: this.vm.sort === 0 ? $r('app.string.reading_list_sort_by_name_desc') : $r('app.string.reading_list_sort_by_name') })
        .onClick(() => { this.vm.setSort(this.vm.sort === 0 ? 1 : 0) })
      MenuItem({ content: this.vm.sort === 3 ? $r('app.string.reading_list_sort_by_recent_desc') : $r('app.string.reading_list_sort_by_recent') })
        .onClick(() => { this.vm.setSort(this.vm.sort === 3 ? 2 : 3) })
    }
  }

  private pinned(): boolean {
    return this.scrollDistance >= 184 || !!this.vm.action
  }

  @Styles
  icon() {
    .width(48).height(48).padding(12)
  }

  @Builder
  renderToolbar() {
    Row() {
      Image(this.vm.action ? $r('app.media.ic_close_black_24dp') : $r('app.media.ic_arrow_back_black_24dp'))
        .icon().supportSvg2(true).colorFilter(tintFilter(this.pinned() ? wikiTheme.primary : Color.White)).onClick(() => this.back())
      if (this.vm.action === 'search') {
        TextInput({ placeholder: $r('app.string.filter_hint_filter_my_lists_and_articles'), text: this.vm.query })
          .layoutWeight(1).defaultFocus(true).backgroundColor(Color.Transparent).fontColor(wikiTheme.primary)
          .onChange((value: string) => { this.vm.query = value.trim() })
      } else if (this.vm.action === 'select') {
        Text($r('app.plural.multi_items_selected', this.vm.selected.length, this.vm.selected.length)).layoutWeight(1)
          .fontColor(wikiTheme.primary).fontSize(20)
        Image($r('app.media.ic_delete_white_24dp')).icon().supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => this.multi('delete'))
        Image($r('app.media.ic_more_vert_white_24dp')).icon().supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .bindMenu(this.selectionMenu())
      } else {
        Text(this.pinned() ? this.vm.list.listTitle : '').fontSize(24).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontColor(wikiTheme.primary).fontWeight(FontWeight.Bold).layoutWeight(1)
        if (this.vm.mode === 'DEFAULT') {
          Image($r('app.media.outline_search_24')).icon().supportSvg2(true).colorFilter(tintFilter(this.pinned() ? wikiTheme.primary : Color.White))
            .onClick(() => { this.vm.action = 'search'; this.scroller.scrollTo({ xOffset: 0, yOffset: 0 }) })
          Image($r('app.media.ic_sort_white_24dp')).icon().supportSvg2(true).colorFilter(tintFilter(this.pinned() ? wikiTheme.primary : Color.White))
            .bindMenu(this.sortMenu())
          if (this.pinned()) {
            Image($r('app.media.ic_more_vert_white_24dp')).icon().supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
              .bindMenu(this.listMenu())
          }
        }
      }
    }.width('100%').height(56).padding({ left: 4, right: 4 }).backgroundColor(this.pinned() ? wikiTheme.paper : Color.Transparent)
  }

  private stops(): Array<[ResourceColor, number]> {
    const dark = wikiTheme.mode === 1 || wikiTheme.mode === 2
    const stops: Array<[ResourceColor, number]> = []
    for (let i = 0; i < 8; i++) {
      stops.push([withAlphaOf(Color.Black, (dark ? 0.7 : 0.3) * Math.pow(1 - i / 7, 3)), i / 7])
    }
    return stops
  }

  @Builder
  cover() {
    Stack() {
      if (!this.vm.list.pages.length) {
        Image($r('app.media.ic_bookmark_white_24dp')).width(96).height(96).supportSvg2(true).colorFilter(tintFilter($r('app.color.gray500')))
      } else {
        Column({ space: 0.5 }) {
          ForEach([0, 3], (start: number) => {
            Row({ space: 0.5 }) {
              ForEach([0, 1, 2], (n: number) => {
                Image(this.vm.list.pages.filter(a => !!a.thumbUrl)[start + n]?.thumbUrl ?? '')
                  .layoutWeight(1).height('100%').objectFit(ImageFit.Cover).backgroundColor(wikiTheme.background)
              }, (n: number) => String(start + n) + JSON.stringify(this.vm.list.pages.map(a => a.thumbUrl)))
            }.layoutWeight(1).width('100%')
          }, (start: number) => String(start) + JSON.stringify(this.vm.list.pages.map(a => a.thumbUrl)))
        }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
      }
      Column().width('100%').height('100%').linearGradient({ direction: GradientDirection.Bottom, colors: this.stops() })
        .hitTestBehavior(HitTestMode.None)
    }.height(240).width('100%').backgroundColor($r('app.color.gray400'))
  }

  private swipe(article: ListArticle): void {
    this.vm.pending = [article]
    this.vm.remove()
  }

  @Builder
  deleteAction(article: ListArticle) {
    SwipeAction({ onSwipe: () => this.swipe(article) })
  }

  private swipeOptions(a: ListArticle): SwipeActionOptions {
    if (this.vm.mode !== 'DEFAULT' || this.vm.query) return {}
    return { start: { builder: () => { this.deleteAction(a) }, onAction: () => this.swipe(a) },
      end: { builder: () => { this.deleteAction(a) }, onAction: () => this.swipe(a) } }
  }

  private openArticle(a: ListArticle): void {
    if (this.vm.action === 'select') this.vm.toggle(a.id)
    else this.pathStack.pushPathByName('PagePage', { title: a.apiTitle, displayText: a.displayTitle, wikiSite: a.wiki,
      newTab: false, source: this.vm.mode === 'RECOMMENDED' ? 'SOURCE_RECOMMENDED_READING_LIST' : 'SOURCE_READING_LIST' } as RoutePayload)
  }

  private itemAction(kind: string): void {
    this.itemActions = false
    const a = this.vm.pending[0]
    if (!a) return
    if (kind === 'select') {
      this.vm.action = 'select'
      this.vm.toggle(a.id)
    } else if (kind === 'offline') this.toggleOffline(a)
    else if (kind === 'manage') this.manageSheet = true
    else if (kind === 'delete') {
      if (this.vm.query) this.vm.pending = this.vm.articles.filter(p => p.apiTitle === a.apiTitle && p.lang === a.lang)
      this.vm.remove()
    }
  }

  private shareArticle(article: ListArticle): void {
    const title = article.displayTitle.replace(/<[^>]*>/g, '')
    const site = article.wiki.includes('.') ? WikiSite.fromUrl(article.wiki) : new WikiSite(article.lang || 'en')
    const url = site.pageUrl(article.apiTitle)
    const content = `${title}\n${url}${url.includes('?') ? '&' : '?'}wprov=sfla1`
    const data = new systemShare.SharedData({ utd: utd.UniformDataType.PLAIN_TEXT, content: content })
    const controller = new systemShare.ShareController(data)
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    controller.show(context, { anchor: { windowOffset: { x: 0, y: 0 }, size: { width: 0, height: 0 } } })
      .catch(() => this.vm.notify($r('app.string.error_unknown')))
  }

  @Builder
  article(a: ListArticle) {
    PageItemView({
      title: a.displayTitle, description: a.description, imageUrl: a.thumbUrl, selected: this.vm.selected.includes(a.id),
      greyedOut: a.unavailable, read: this.vm.mode === 'RECOMMENDED' && a.read, searchQuery: this.vm.query,
      progress: a.progress === 100 ? 0 : a.progress, circularProgressVisible: a.progress > 0 && a.progress < 100,
      secondaryActionIcon: this.vm.mode !== 'DEFAULT' || (a.offline && a.status === 1) ? undefined :
        a.offline ? $r('app.media.ic_download_in_progress') : $r('app.media.ic_download_circle_gray_24dp'),
      actionHint: $r('app.string.reading_list_article_make_offline'),
      readingLists: this.vm.query ? this.vm.containing(a).filter(l => l.listTitle !== this.vm.defaultName).map(l => l.listTitle) : [],
      action: () => this.openArticle(a),
      onLongClick: () => {
        if (this.vm.mode === 'DEFAULT') {
          this.vm.pending = [a]
          this.itemActions = true
        }
      },
      onActionClick: () => {
        if (a.offline) this.vm.notify($r('app.string.reading_list_article_save_in_progress'))
        else this.toggleOffline(a)
      },
      onListChipClick: name => {
        const list = this.vm.lists.find(l => l.listTitle === name)
        if (list) this.openList(list)
      }
    }).padding({ left: 16, right: 16 }).backgroundColor(wikiTheme.paper)
  }

  @Builder
  bodyList() {
    List({ scroller: this.scroller }) {
      if (this.vm.action !== 'search') {
        ListItem() {
          this.cover()
        }.clip(true)
      }
      if (!this.vm.query) {
        ListItem() {
          ReadingListItemView({ readingList: this.vm.list, description: 'DETAIL', mode: this.vm.mode, thumbnailVisible: false,
            titleTextAppearance: { size: 20, weight: FontWeight.Bold }, callback: this.callbacks(), notifications: this.vm.notifications,
            accountName: mainShell.accountName, saveClickListener: () => this.preview(), showTooltip: this.tooltip,
            dismissTooltip: () => { this.tooltip = false } }).backgroundColor(wikiTheme.paper)
        }
      }
      ForEach(this.vm.matchingLists(), (l: WikiReadingList) => {
        ListItem() {
          ReadingListItemView({ readingList: l, mode: this.vm.mode, searchQuery: this.vm.query, callback: this.callbacks() })
        }
      }, (l: WikiReadingList) => JSON.stringify(l) + this.vm.query)
      ForEach(this.vm.visible(), (a: ListArticle) => {
        ListItem() {
          this.article(a)
        }.swipeAction(this.swipeOptions(a))
      }, (a: ListArticle) => JSON.stringify(a) + this.vm.selected.includes(a.id) + this.vm.query +
        (this.vm.query ? JSON.stringify(this.vm.containing(a).map(l => l.listTitle)) : ''))
    }.width('100%').height('100%').divider({ strokeWidth: 0.5, color: wikiTheme.border })
      .onDidScroll(() => { this.scrollDistance = Math.max(0, this.scroller.currentOffset().yOffset) })
  }

  @Builder
  content() {
    Stack({ alignContent: Alignment.Top }) {
      Refresh({ refreshing: this.refreshing!! }) {
        this.bodyList()
      }.width('100%').height('100%').pullToRefresh(this.vm.mode !== 'RECOMMENDED' && this.scrollDistance === 0)
        .onRefreshing(() => {
          // TODO(data-layer) Logged-in refresh will wait for sync completion.
          this.vm.update()
          this.refreshing = false
        })
      if (!this.vm.query && this.vm.list.pages.length === 0) {
        Text($r('app.string.reading_list_empty')).fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
          .textAlign(TextAlign.Center).width('100%').height('100%')
          .padding({ left: 16, right: 16, top: this.vm.action === 'search' ? 0 : 240 }).hitTestBehavior(HitTestMode.None)
      } else if (this.vm.query && !this.vm.matchingLists().length && !this.vm.visible().length) {
        SearchEmptyView({ emptyTexTitle: $r('app.string.search_reading_list_no_results', this.vm.list.listTitle) }).margin({ top: 48 })
      }
    }.width('100%').height('100%').padding({ top: this.vm.action === 'search' ? 56 : 0 })
  }

  @Builder
  moveTargets() {
    Column() {
      Text($r('app.string.reading_list_move_to')).fontSize(16).fontColor(wikiTheme.primary).height(56).width('100%').padding(16)
      Divider().strokeWidth(0.5).color(wikiTheme.border)
      List({ space: 0 }) {
        ListItem() {
          Row({ space: 16 }) {
            Image($r('app.media.ic_add_gray_white_24dp')).width(56).height(56).padding(10).borderRadius(2)
              .backgroundColor($r('app.color.gray200')).supportSvg2(true).colorFilter(tintFilter($r('app.color.gray500')))
            Text($r('app.string.reading_list_create_new')).fontSize(16).fontColor(wikiTheme.primary)
          }.width('100%').padding(16).onClick(() => {
            this.moveSheet = false
            if (this.vm.lists.length >= 100) this.vm.notify($r('app.string.reading_lists_limit_message'))
            else this.vm.edit(new WikiReadingList(), 'create')
          })
        }
        ForEach(this.vm.lists, (l: WikiReadingList) => {
          ListItem() {
            ReadingListItemView({ readingList: l, callback: { onClick: (dest: WikiReadingList) => {
              this.moveSheet = false
              this.vm.move(dest)
            } } })
          }
        }, (l: WikiReadingList) => JSON.stringify(l))
      }.layoutWeight(1)
    }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
  }

  private valid(): boolean {
    return !!this.vm.draft.trim() && !this.vm.duplicate() && (this.vm.dialog !== 'preview' || this.vm.selected.length > 0)
  }

  @Builder
  editDialog() {
    Column({ space: 8 }) {
      if (this.vm.dialog === 'preview') {
        Text($r('app.string.reading_lists_preview_save_dialog_title')).fontColor(wikiTheme.primary).fontSize(20).fontWeight(FontWeight.Bold)
        Text($r('app.string.reading_lists_preview_save_dialog_text')).fontColor(wikiTheme.secondary).fontSize(16)
      }
      TextInput({ text: this.vm.draft, placeholder: this.vm.dialog === 'preview' ?
        $r('app.string.reading_lists_preview_save_dialog_title_hint') : $r('app.string.reading_list_name_hint') })
        .fontSize(16).fontColor(wikiTheme.primary).cancelButton({ style: CancelButtonStyle.INPUT })
        .onChange((text: string) => { this.vm.draft = text })
      if (this.vm.duplicate()) {
        Text($r('app.string.reading_list_title_exists', this.vm.draft)).fontColor($r('app.color.red700')).fontSize(14)
      }
      if (this.vm.dialog === 'preview') {
        List({ space: 0 }) {
          ForEach(this.vm.visible(), (a: ListArticle) => {
            ListItem() {
              Row({ space: 8 }) {
                Checkbox().select(this.vm.selected.includes(a.id)).width(24).height(24).onClick(() => this.vm.toggle(a.id))
                Column() {
                  Text(a.displayTitle).fontSize(16).fontColor(wikiTheme.primary)
                  if (a.description) {
                    Text(a.description).fontSize(14).fontColor(wikiTheme.secondary).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                Image(a.thumbUrl ?? '').width(56).height(56).objectFit(ImageFit.Cover).backgroundColor(wikiTheme.background)
              }.width('100%').padding({ top: 16, bottom: 16 }).onClick(() => this.vm.toggle(a.id))
            }
          }, (a: ListArticle) => JSON.stringify(a) + this.vm.selected.includes(a.id))
        }.layoutWeight(1).divider({ strokeWidth: 0.5, color: wikiTheme.border })
      } else {
        TextInput({ text: this.vm.description, placeholder: $r('app.string.reading_list_description_hint') })
          .onChange((text: string) => { this.vm.description = text })
      }
      Row({ space: 16 }) {
        Text(this.vm.dialog === 'preview' ? $r('app.string.reading_lists_preview_save_dialog_cancel') : $r('app.string.text_input_dialog_cancel_button_text'))
          .fontColor(wikiTheme.progressive).height(48).onClick(() => { this.vm.dialog = '' })
        Text(this.vm.dialog === 'preview' ? $r('app.string.reading_lists_preview_save_dialog_save') : $r('app.string.text_input_dialog_ok_button_text'))
          .fontColor(this.valid() ? wikiTheme.progressive : wikiTheme.inactive).height(48).enabled(this.valid())
          .onClick(() => {
            if (this.vm.dialog === 'preview') {
              this.vm.stage()
              this.vm.list.listTitle = this.vm.draft
              this.vm.list.pages = this.vm.pending.map(a => pageTitle(a))
              if (this.vm.mode === 'RECOMMENDED') this.vm.list.description = undefined
              this.home()
            } else this.vm.commit()
          })
      }.width('100%').justifyContent(FlexAlign.End)
    }.alignItems(HorizontalAlign.Start).padding(16).width('100%').height(this.vm.dialog === 'preview' ? '90%' : 'auto')
      .backgroundColor(wikiTheme.paper).borderRadius(16)
  }

  private warning(): string {
    const a = this.vm.pending[0]
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(
      $r('app.string.reading_list_confirm_remove_article_from_offline_message').id, a.displayTitle) +
      this.vm.containing(a).map(l => '\n  • ' + l.listTitle).join('')
  }

  @Builder
  modalContent() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor($r('app.color.black_30')).onClick(() => {
        this.vm.dialog = ''; this.confirmDelete = false; this.confirmDownload = false
      })
      Column() {
        if (this.confirmDelete) {
          ReadingListBehaviorsUtilDialog({ listTitle: this.vm.target.listTitle,
            onConfirm: () => { this.vm.pending = this.vm.articles.filter(a => a.listId === this.vm.target.id); this.vm.remove(); this.home() },
            onDismiss: () => { this.confirmDelete = false } })
        } else if (this.confirmDownload) {
          ReadingListBehaviorsUtilDialog2({ onAllowMobileData: () => this.vm.offline(true),
            onDismiss: () => { this.confirmDownload = false } })
        } else if (this.vm.dialog === 'notifications') {
          WikipediaAlertDialog({ title: $r('app.string.recommended_reading_list_settings_notifications_dialog_title'),
            message: $r('app.string.recommended_reading_list_settings_notifications_dialog_message'),
            confirmButtonText: $r('app.string.recommended_reading_list_settings_notifications_dialog_negative_button'),
            dismissButtonText: $r('app.string.recommended_reading_list_settings_notifications_dialog_positive_button'),
            onConfirmButtonClick: () => { this.vm.notifications = true; this.vm.dialog = '' },
            onDismissButtonClick: () => { this.vm.notifications = false; this.vm.dialog = '' } })
        } else if (this.vm.dialog === 'remove') {
          WikipediaAlertDialog({ title: $r('app.string.reading_list_confirm_remove_article_from_offline_title'),
            message: this.warning(), confirmButtonText: $r('app.string.reading_list_confirm_remove_article_from_offline'),
            dismissButtonText: $r('app.string.reading_list_remove_from_offline_cancel_button_text'),
            onConfirmButtonClick: () => { this.vm.offline(false); this.vm.dialog = '' },
            onDismissRequest: () => { this.vm.dialog = '' } })
        } else {
          this.editDialog()
        }
      }.width('100%').padding(24).constraintSize({ maxWidth: 560 })
    }.width('100%').height('100%')
  }

  @Builder
  private overlaySheet() {
    if (this.itemActions && this.vm.pending.length) {
      ReadingListItemActionsDialog({ data: { pageId: this.vm.pending[0].id,
        displayTitle: this.vm.pending[0].displayTitle, readingListName: this.vm.list.listTitle,
        readingListSize: this.vm.list.pages.length,
        customCollectionCount: this.vm.containing(this.vm.pending[0]).length,
        offline: this.vm.pending[0].offline === 1, hasActionMode: !!this.vm.action },
        onDismiss: () => { this.itemActions = false }, onAction: (action) => {
          if (action === 'toggleOffline') this.itemAction('offline')
          else if (action === 'manageCollections') this.itemAction('manage')
          else if (action === 'share') {
            this.itemActions = false
            this.shareArticle(this.vm.pending[0])
          }
          else this.itemAction(action)
        } })
    } else if (this.addSheet) {
      AddToReadingListDialog({ titles: this.vm.pending.map(a => pageTitle(a)), lists: this.vm.lists,
        invokeSource: 'READING_LIST_ACTIVITY', onDismiss: () => { this.addSheet = false },
        onCreateList: (title: string, description: string) => {
          const list = new WikiReadingList(); list.id = Date.now(); list.listTitle = title; list.description = description
          this.vm.lists = [...this.vm.lists, list]; return list
        }, onAdd: (list, titles) => {
          const before = this.vm.articles.filter(item => item.listId === list.id)
          this.vm.transferAction = 'add'
          this.vm.move(list)
          return titles.filter(title => !before.some(item => item.apiTitle === title.text &&
            item.wiki === title.wikiSite)).map(title => title.displayText ?? title.text)
        },
        onMessage: (message, list, canView) => {
          if (list) this.vm.target = list
          this.vm.notify(message, canView ? 'view' : '')
        } })
    } else if (this.manageSheet && this.vm.pending.length) {
      SaveArticleSheetDialog({ article: { title: this.vm.pending[0].displayTitle,
        description: this.vm.pending[0].description, thumbUrl: this.vm.pending[0].thumbUrl, isSaved: true },
        collections: this.vm.lists.map((l: WikiReadingList): SaveCollectionUiModel => ({ id: l.id, title: l.listTitle,
          totalPages: l.pages.length, containsArticle: this.vm.containing(this.vm.pending[0]).some(c => c.id === l.id) })),
        existingTitles: this.vm.lists.map(l => l.listTitle),
        onToggleSaved: () => { this.vm.remove() },
        onCollectionToggle: (id: number) => {
          const list = this.vm.lists.find(l => l.id === id)
          if (list) {
            const article = this.vm.pending[0]
            if (this.vm.containing(article).some(item => item.id === id)) {
              this.vm.articles = this.vm.articles.filter(item => !(item.listId === id && item.apiTitle === article.apiTitle &&
                item.lang === article.lang))
              this.vm.update()
              this.vm.persist()
            } else {
              this.vm.transferAction = 'add'
              this.vm.move(list)
            }
          }
        }, onCreateCollection: (title: string, description: string) => {
          const list = new WikiReadingList(); list.id = Date.now(); list.listTitle = title; list.description = description
          this.vm.lists = [...this.vm.lists, list]; this.vm.transferAction = 'add'; this.vm.move(list)
        }, onDismiss: () => { this.manageSheet = false } })
    } else {
      this.moveTargets()
    }
  }

  @Builder
  snackbar() {
    Row({ space: 8 }) {
      Text(this.vm.message).fontColor(wikiTheme.paper).layoutWeight(1).fontSize(14)
      if (this.vm.command) {
        Text(this.vm.command === 'customize' ? $r('app.string.recommended_reading_list_page_snackbar_action') :
          this.vm.command === 'view' ? $r('app.string.reading_list_added_view_button') : $r('app.string.reading_list_item_delete_undo'))
          .fontColor($r('app.color.blue300')).fontSize(14).onClick(() => {
            this.vm.message = ''
            if (this.vm.command === 'customize') this.pathStack.pushPathByName('RecommendedReadingListSettingsPage', undefined)
            else if (this.vm.command === 'view') this.openList(this.vm.target)
            else this.vm.undo()
          })
      }
    }.padding(16).backgroundColor(wikiTheme.primary).borderRadius(4).margin(8)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Stack({ alignContent: Alignment.Top }) {
          if (this.vm.status === 'loading') {
            Progress({ value: 0, type: ProgressType.Linear }).style({ strokeWidth: 4, enableScanEffect: true }).width('100%')
          } else if (this.vm.status === 'error') {
            WikiErrorView({ backClickListener: () => this.back() }).width('100%').height('100%')
          } else {
            this.content()
          }
          this.renderToolbar()
        }.width('100%').height('100%')
        if (this.vm.message) {
          this.snackbar()
        }
        if (this.vm.dialog || this.confirmDelete || this.confirmDownload) {
          this.modalContent()
        }
      }.width('100%').height('100%')
        .bindSheet(this.moveSheet || this.itemActions || this.addSheet || this.manageSheet, this.overlaySheet(),
          { height: 360, detents: [360, SheetSize.LARGE],
          dragBar: false, showClose: false, backgroundColor: wikiTheme.paper, onDisappear: () => {
            this.moveSheet = false; this.itemActions = false; this.addSheet = false; this.manageSheet = false
          } })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.load((ctx.pathInfo.param as ReadingArgs) ?? {})
      })
      .onBackPressed(() => { this.back(); return true })
  }
}
