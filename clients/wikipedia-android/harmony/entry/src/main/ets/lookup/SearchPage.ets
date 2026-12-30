import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { pasteboard } from '@kit.BasicServicesKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { wikipediaLanguages } from '../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { SwipeAction } from '../configuration/components/SwipeAction/SwipeAction'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { SemanticBadge, SemanticSearchResultsScreen } from '../configuration/components/SemanticSearchResultsScreen/SemanticSearchResultsScreen'
import { WikiSearchResult } from '../configuration/components/SemanticSearchResultsScreen/SemanticSearchResultsScreenModels'
import { SearchPageViewModel } from './viewmodel/SearchPageViewModel'
import { SearchArgs, LanguageSelection, RecentSearch } from './model/SearchPage/SearchTypes'
import { SearchInfo } from './components/SearchPage/SearchInfo'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'
import { CollectionStore } from '../collection/model/CollectionStore'
import { SaveCollectionUiModel } from '../collection/model/SaveArticleSheetDialog/SaveArticleSheetModels'

@Builder
export function SearchPageBuilder() {
  SearchPage()
}

@ComponentV2
export struct SearchPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: SearchPageViewModel = new SearchPageViewModel()
  @Local private confirmClear: boolean = false
  @Local private panel: string = ''
  // OVERLAY: SaveArticleSheetDialog
  @Local private saveVisible: boolean = false
  @Local private saveTitle: string = ''
  @Local private progress: number = 0
  private editor: TextInputController = new TextInputController()

  private ready(ctx: NavDestinationContext): void {
    this.pathStack = ctx.pathStack
    CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
    const args: SearchArgs = (ctx.pathInfo.param as SearchArgs) ?? {}
    args.saved = CollectionStore.readArticles().map(article => article.apiTitle)
    if (!args.languages?.length) args.languages = wikipediaLanguages.codes
    this.vm.init(args)
    if (args.showSnackbarMessage) this.toast(args.showSnackbarMessage)
  }

  private finish(): void {
    if (this.confirmClear) this.confirmClear = false
    else if (this.vm.languagesChanged) this.pathStack.pop(98)
    else this.pathStack.pop()
  }

  private languages(): void {
    this.pathStack.pushPathByName('WikipediaLanguagesPage', { invokeSource: 'SEARCH' } as RoutePayload, (info: PopInfo) => {
      const selection = info.result as LanguageSelection
      this.vm.returned({ languages: wikipediaLanguages.codes, activityResultLangPositionData: selection?.activityResultLangPositionData })
    })
  }

  private toast(message: Resource): void {
    this.getUIContext().getPromptAction().showToast({ message: message })
  }

  private open(item: WikiSearchResult, newTab: boolean = false, menu: boolean = false): void {
    const title = item.pageTitle
    const location = menu ? undefined : item.coordinates?.[0]
    this.vm.remember()
    this.editor.stopEditing()
    const semantic = this.panel === 'semantic'
    this.panel = ''
    this.vm.closeSemantic()
    if (this.vm.args.returnLink && (!this.vm.places || location)) {
      this.pathStack.pop({ extraReturnLinkTitle: title.text, extraLocation: location })
      return
    }
    const match = item.snippet?.match(/<span class=["']searchmatch["']>(.*?)<\/span>/i)
    this.pathStack.pushPathByName('PagePage', { title: title.text, displayText: title.displayText,
      languageCode: this.vm.language(), thumbnail: title.thumbUrl, description: title.description,
      inNewTab: newTab, showSemanticSearchFeedback: semantic && !this.vm.feedbackShown,
      semanticSearchId: semantic ? this.vm.args.semanticSearchId : undefined, highlightText: semantic ? match?.[1] : undefined } as RoutePayload)
  }

  private link(item: WikiSearchResult): string {
    return 'https://' + this.vm.language() + '.wikipedia.org/wiki/' + encodeURIComponent(item.pageTitle.text.replace(/ /g, '_'))
  }

  private share(item: WikiSearchResult): void {
    const data = new systemShare.SharedData({ utd: uniformTypeDescriptor.UniformDataType.HYPERLINK,
      content: this.link(item), title: item.pageTitle.text })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
      .catch(() => this.toast($r('app.string.error_unknown')))
  }

  private copy(item: WikiSearchResult): void {
    pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.link(item)))
      .then(() => this.toast($r('app.string.address_copied'))).catch(() => this.toast($r('app.string.error_unknown')))
  }

  @Builder
  menu(item: WikiSearchResult) {
    Menu() {
      MenuItem({ content: $r('app.string.menu_long_press_open_page') }).onClick(() => this.open(item, false, true))
      MenuItem({ content: $r('app.string.menu_long_press_open_in_new_tab') }).onClick(() => this.open(item, true, true))
      MenuItem({ content: this.vm.args.saved?.includes(item.pageTitle.text) ?
        $r('app.string.link_preview_dialog_saved_button') : $r('app.string.feed_card_add_to_default_list') })
        .onClick(() => {
          this.saveTitle = item.pageTitle.text
          this.saveVisible = true
        })
      MenuItem({ content: $r('app.string.menu_page_share') }).onClick(() => this.share(item))
      MenuItem({ content: $r('app.string.menu_long_press_copy_page') }).onClick(() => this.copy(item))
    }.onAppear(() => this.editor.stopEditing()).backgroundColor(wikiTheme.paper)
  }

  @Builder
  codeBadge(code: string, color: ResourceColor, active: boolean) {
    Text(code.toUpperCase()).width(21).height(20).textAlign(TextAlign.Center).maxLines(2)
      .maxFontSize(10).minFontSize(1).fontWeight(FontWeight.Bold).padding({ left: 2, right: 2 })
      .fontColor(active ? wikiTheme.paper : color).backgroundColor(active ? color : wikiTheme.paper)
      .border({ width: 1.5, color: color, radius: 4 })
  }

  @Builder
  renderToolbar() {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => this.finish())
          TextInput({ controller: this.editor, text: this.vm.query,
            placeholder: this.vm.places ? $r('app.string.places_search_hint') : $r('app.string.search_hint') })
            .height(36).layoutWeight(1).margin({ right: 2 }).padding({ left: 8 }).fontSize(16).fontColor(wikiTheme.primary)
            .placeholderColor(wikiTheme.secondary).backgroundColor(Color.Transparent).defaultFocus(true)
            .enterKeyType(EnterKeyType.Go).onSubmit(() => this.editor.stopEditing())
            .onChange((text: string) => this.vm.search(text))
          if (this.vm.query.length) {
            Image($r('app.media.ic_close_black_24dp')).width(36).height(36).padding(6)
              .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
              .onClick(() => {
                this.vm.remember()
                this.vm.search('')
              })
          }
          if (this.vm.languages.length === 1) {
            Row() { this.codeBadge(this.vm.language(), wikiTheme.placeholder, false) }
              .width(48).height(36).justifyContent(FlexAlign.Center).accessibilityText($r('app.string.preference_title_language'))
          .accessibilityDescription($r('app.string.preference_title_language'))
              .onClick(() => this.languages())
          }
        }.height(56).width('100%').padding({ left: 4, right: 4 })
        if (this.vm.loading) {
          Row().width('35%').height(4).backgroundColor(wikiTheme.progressive).translate({ x: this.progress + '%' })
            .hitTestBehavior(HitTestMode.None).onAppear(() => {
              this.progress = -100
              this.getUIContext().animateTo({ duration: 1000, iterations: -1, curve: Curve.Linear }, () => { this.progress = 286 })
            })
        }
      }.width('100%').clip(true)
      if (this.vm.languages.length > 1) {
        Divider().strokeWidth(0.5).color(wikiTheme.border)
        Row() {
          Scroll() {
            Row() {
              ForEach(this.vm.languages, (code: string, index: number) => {
                Row({ space: 8 }) {
                  this.codeBadge(code, this.vm.index === index ? wikiTheme.progressive : wikiTheme.placeholder, this.vm.index === index)
                  Text(wikipediaLanguages.title(code).toUpperCase()).fontSize(12).fontWeight(FontWeight.Medium)
                    .fontColor(this.vm.index === index ? wikiTheme.progressive : wikiTheme.placeholder)
                }.padding(8).height(48).border({ width: { bottom: 2 }, color: this.vm.index === index ? wikiTheme.progressive : Color.Transparent })
                  .onClick(() => this.vm.select(index))
              }, (code: string, index: number) => code + index)
            }
          }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).layoutWeight(1).align(Alignment.Start)
          Text($r('app.string.more_language_options')).fontSize(14).fontColor(wikiTheme.progressive)
            .height(48).padding(8).onClick(() => this.languages())
        }.height(48).width('100%').padding({ left: 8, right: 8 })
      }
    }.width('100%').backgroundColor(wikiTheme.paper).shadow({ radius: 6, color: $r('app.color.gray300'), offsetY: 2 }).zIndex(1)
  }

  @Builder
  swipe(text: string) {
    SwipeAction({ onSwipe: () => this.vm.remove(text) })
  }

  @Builder
  recent() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (!this.vm.recent.length) {
        Column({ space: 16 }) {
          Image($r('app.media.ic_search_splash')).width(96).height(96)
          Text(this.vm.languages.length === 1 ? $r('app.string.search_empty_message_multilingual_upgrade') : $r('app.string.search_empty_message'))
            .fontSize(16).lineHeight(24).textAlign(TextAlign.Center).fontColor(wikiTheme.primary)
          if (this.vm.languages.length === 1) {
            Button($r('app.string.add_wikipedia_languages_text')).backgroundColor(wikiTheme.background)
              .fontColor(wikiTheme.placeholder).fontSize(14).onClick(() => this.languages())
          }
        }.width('100%').height('100%').padding({ left: 30, right: 30 }).justifyContent(FlexAlign.Center)
      } else {
        Column() {
          Row() {
            Text($r('app.string.search_recent_header')).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
              .padding({ left: 16, right: 16 }).layoutWeight(1)
            Image($r('app.media.ic_delete_white_24dp')).width(48).height(48).padding(12).supportSvg2(true)
              .colorFilter(tintFilter($r('app.color.gray500'))).accessibilityText($r('app.string.menu_clear_all_history'))
          .accessibilityDescription($r('app.string.menu_clear_all_history'))
              .onClick(() => { this.confirmClear = true })
          }.width('100%').height(48)
          List() {
            ForEach(this.vm.recent, (row: RecentSearch) => {
              ListItem() {
                Text(row.text).width('100%').height(48).padding({ left: 16 }).fontSize(16).fontColor(wikiTheme.primary)
                  .backgroundColor(wikiTheme.paper).onClick(() => this.vm.search(row.text))
              }.swipeAction({ start: { builder: this.swipe(row.text), onAction: () => this.vm.remove(row.text) },
                end: { builder: this.swipe(row.text), onAction: () => this.vm.remove(row.text) } })
            }, (row: RecentSearch) => row.text)
          }.layoutWeight(1).width('100%')
        }.width('100%').height('100%').padding({ top: 8, bottom: this.vm.places ? 0 : 48.5 })
      }
      if (!this.vm.places) {
        Column() {
          Divider().strokeWidth(0.5).color(wikiTheme.border)
          Scroll() {
            Row() {
              Text($r('app.string.search_namespaces')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).padding(8)
              ForEach(this.vm.namespaces(), (text: string) => {
                Text(text).fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.progressive)
                  .height(48).padding({ left: 8, right: 8 }).onClick(() => this.vm.search(text))
              }, (text: string) => text)
            }
          }.scrollable(ScrollDirection.Horizontal).width('100%').height(48).align(Alignment.Start).padding({ left: 8, right: 8 })
        }.width('100%').backgroundColor(wikiTheme.paper)
      }
    }.width('100%').layoutWeight(1)
  }

  @Builder
  entryCard() {
    Column({ space: 8 }) {
      Row() {
        SemanticBadge()
        Image($r('app.media.ic_info_outline_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
          .accessibilityText($r('app.string.semantic_search_info_btn_content_description'))
          .accessibilityDescription($r('app.string.semantic_search_info_btn_content_description'))
          .onClick(() => {
            this.editor.stopEditing()
            this.panel = 'info'
          })
        Blank()
        Image($r('app.media.ic_close_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
          .accessibilityText($r('app.string.semantic_search_close_btn_content_description'))
          .accessibilityDescription($r('app.string.semantic_search_close_btn_content_description'))
          .onClick(() => this.vm.disableSemantic())
      }.width('100%')
      Row({ space: 16 }) {
        Column({ space: 4 }) {
          Text(this.vm.query.trim()).fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text($r('app.string.semantic_search_entry_point_card_message')).fontSize(14).fontColor(wikiTheme.secondary)
          if (this.vm.semanticFirst) {
            Text($r('app.string.semantic_search_entry_point_card_text_button')).fontSize(14)
              .fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Image($r('app.media.semantic_search_intro_card_icon')).height(96).aspectRatio(38 / 54)
      }.width('100%').alignItems(VerticalAlign.Top)
    }.padding({ top: 12, left: 16, right: 16 }).width('100%').onClick(() => {
      this.editor.stopEditing()
      this.vm.openSemantic()
      this.panel = 'semantic'
    })
  }

  private parts(title: string): string[] {
    const term = this.vm.query.trim()
    const pos = title.toLowerCase().indexOf(term.toLowerCase())
    return pos < 0 ? [title] : [title.slice(0, pos), title.slice(pos, pos + term.length), title.slice(pos + term.length)]
  }

  @Builder
  result(item: WikiSearchResult) {
    Row({ space: 16 }) {
      Column({ space: 2 }) {
        Text() {
          ForEach(this.parts(item.pageTitle.displayText ?? item.pageTitle.text), (part: string, index: number) => {
            Span(part).fontWeight(index === 1 ? FontWeight.Bold : FontWeight.Normal)
          }, (part: string, index: number) => index + part)
        }.fontSize(16).fontColor(wikiTheme.primary)
        if (item.redirectFrom) {
          Row() {
            Image($r('app.media.ic_subdirectory_arrow_right_black_24dp')).width(16).height(16).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.placeholder))
            Text($r('app.string.search_redirect_from', item.redirectFrom)).fontSize(14).fontColor(wikiTheme.secondary)
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          }.alignItems(VerticalAlign.Top)
        } else if (item.pageTitle.description) {
          Text(item.pageTitle.description).fontSize(14).fontColor(wikiTheme.secondary).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (item.type !== 'PREFIX' && item.type !== 'FULL_TEXT') {
        Image(item.type === 'HISTORY' ? $r('app.media.ic_history_24') :
          item.type === 'TAB_LIST' ? $r('app.media.ic_tab_one_24px') : $r('app.media.ic_bookmark_border_white_24dp'))
          .width(20).height(20).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      }
      if (item.pageTitle.thumbUrl) {
        Image(item.pageTitle.thumbUrl).width(56).height(56).backgroundColor(wikiTheme.border).objectFit(ImageFit.Cover).borderRadius(8)
      }
    }.width('100%').padding(16).onClick(() => this.open(item)).bindContextMenu(this.menu(item), ResponseType.LongPress)
  }

  @Builder
  results() {
    List() {
      if (this.vm.semanticEnabled && !this.vm.error) {
        ListItem() { this.entryCard() }
      }
      if (!this.vm.loading && !this.vm.rows.length && !this.vm.semanticEnabled) {
        ForEach(this.vm.counts, (count: number, index: number) => {
          ListItem() {
            Row() {
              Text(count ? $r('app.plural.search_results_count', count, count) : $r('app.string.search_results_count_zero'))
                .fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.secondary).layoutWeight(1)
              if (this.vm.counts.length > 1) {
                this.codeBadge(this.vm.languages[index], count ? wikiTheme.progressive : wikiTheme.secondary, false)
              }
            }.width('100%').padding(16).enabled(count > 0).onClick(() => this.vm.select(index))
          }
        }, (count: number, index: number) => index + this.vm.languages[index] + count)
      } else {
        ForEach(this.vm.rows, (item: WikiSearchResult) => {
          ListItem() { this.result(item) }
        }, (item: WikiSearchResult, index: number) => index + JSON.stringify(item) + this.vm.query)
      }
    }.width('100%').layoutWeight(1).direction(['ar', 'fa', 'he', 'ur'].includes(this.vm.language()) ? Direction.Rtl : Direction.Ltr)
  }

  private saveItem(): WikiSearchResult | undefined {
    return this.vm.rows.find((row: WikiSearchResult) => row.pageTitle.text === this.saveTitle)
  }

  @Builder
  sheet() {
    if (this.saveVisible) {
      if (this.saveItem()) {
        SaveArticleSheetDialog({ article: { title: this.saveItem()!.pageTitle.displayText ?? this.saveItem()!.pageTitle.text,
          description: this.saveItem()!.pageTitle.description, thumbUrl: this.saveItem()!.pageTitle.thumbUrl,
          isSaved: (this.vm.args.saved ?? []).includes(this.saveItem()!.pageTitle.text) },
          collections: CollectionStore.readLists().filter(list => list.id !== 0).map((list): SaveCollectionUiModel => ({
            id: list.id, title: list.listTitle,
            totalPages: CollectionStore.readArticles().filter(article => article.listId === list.id).length,
            containsArticle: CollectionStore.readArticles().some(article => article.listId === list.id &&
              article.apiTitle === this.saveTitle && article.lang === this.vm.language()) })),
          existingTitles: CollectionStore.readLists().map(list => list.listTitle),
          listLimitReached: CollectionStore.readLists().length >= 100,
          onToggleSaved: (removeEverywhere: boolean) => {
            if (removeEverywhere) CollectionStore.removeArticleEverywhere(this.saveTitle, this.vm.language())
            else CollectionStore.toggleDefaultArticle(this.saveTitle, this.vm.language(),
              this.saveItem()?.pageTitle.description ?? '', this.saveItem()?.pageTitle.thumbUrl ?? '')
            this.vm.args.saved = CollectionStore.readArticles().map(article => article.apiTitle)
            this.saveVisible = false
          }, onCollectionToggle: (id: number) => {
            CollectionStore.toggleListArticle(this.saveTitle, this.vm.language(), id)
            this.vm.args.saved = CollectionStore.readArticles().map(article => article.apiTitle)
          }, onCreateCollection: (title: string, description: string) => {
            CollectionStore.createList(title, description)
          }, onDismiss: () => { this.saveVisible = false } })
      }
    } else if (this.panel === 'info') {
      SearchInfo({ language: this.vm.language(), close: () => { this.panel = '' } })
    } else {
      SemanticSearchResultsScreen({ viewModel: this.vm.semantic, onCloseClick: () => { this.panel = '' },
        onItemClick: (item: WikiSearchResult) => this.open(item), onRetry: () => this.vm.openSemantic(true),
        onFeedbackSubmit: () => {
          // TODO(data-layer) Send rating and message with the search id.
          this.toast($r('app.string.semantic_search_results_feedback_submitted_message'))
        } })
    }
  }

  aboutToDisappear(): void {
    this.vm.dispose()
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          this.renderToolbar()
          if (this.vm.error) {
            Column() {
              WikiErrorView({ errorType: this.vm.error, backClickListener: () => this.finish(),
                retryClickListener: () => this.vm.search(this.vm.query, true) })
            }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
          } else if (this.vm.query.trim().length) {
            this.results()
          } else {
            this.recent()
          }
        }.width('100%').height('100%')
        if (this.vm.snackbar) {
          Row({ space: 8 }) {
            Text($r('app.string.semantic_search_snackbar_message')).layoutWeight(1).fontSize(14).fontColor(wikiTheme.paper)
            Text($r('app.string.semantic_search_snackbar_action_label')).fontWeight(FontWeight.Medium).fontColor(wikiTheme.paper)
              .fontSize(14).onClick(() => {
                this.vm.snackbar = false
                this.pathStack.pushPathByName('SettingsPage', null)
              })
          }.width('100%').padding(16).backgroundColor(wikiTheme.primary)
        }
        if (this.confirmClear) {
          Stack() {
            Row().width('100%').height('100%').backgroundColor($r('app.color.black_30')).onClick(() => { this.confirmClear = false })
            WikipediaAlertDialog({ message: $r('app.string.clear_recent_searches_confirm'),
              confirmButtonText: $r('app.string.clear_recent_searches_confirm_yes'),
              dismissButtonText: $r('app.string.clear_recent_searches_confirm_no'),
              onDismissRequest: () => { this.confirmClear = false },
              onConfirmButtonClick: () => {
                this.vm.remove()
                this.confirmClear = false
              } }).width('88%')
          }.width('100%').height('100%')
        }
      }.width('100%').height('100%')
      .bindSheet(this.panel !== '' || this.saveVisible, this.sheet(), { height: SheetSize.LARGE, showClose: false, dragBar: true,
        backgroundColor: wikiTheme.paper, onDisappear: () => {
          this.vm.closeSemantic()
          this.panel = ''
          this.saveVisible = false
        } })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => this.ready(ctx))
    .onBackPressed(() => {
      this.finish()
      return true
    })
  }
}
