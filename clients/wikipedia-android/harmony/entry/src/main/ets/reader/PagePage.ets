import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { mainShell } from '../launch/MainShell'
import { tintFilter } from '../configuration/IconTint'
import { AppButton } from '../configuration/components/AppButton/AppButton'
import { AppTextButton } from '../configuration/components/AppTextButton/AppTextButton'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { ArticleInput, ArticleSection, copyArticleInput } from './model/PagePage/Article'
import { PagePageViewModel } from './viewmodel/PagePageViewModel'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'
import { ThemeChooserDialog } from '../configuration/components/ThemeChooserDialog/ThemeChooserDialog'
import { CategoryDialog } from '../media/components/CategoryDialog/CategoryDialog'
import { ReferenceDialog } from './components/ReferenceDialog/ReferenceDialog'
import { LinkPreviewDialog } from './components/LinkPreviewDialog/LinkPreviewDialog'
import { DonateDialog } from '../support/components/DonateDialog/DonateDialog'
import { SemanticSearchFeedbackDialog } from '../lookup/components/SemanticSearchFeedbackDialog/SemanticSearchFeedbackDialog'
import { EditSectionActivityDialog } from '../contributions/components/EditSectionActivityDialog/EditSectionActivityDialog'
import { PageActivityDialog } from './components/PageActivityDialog/PageActivityDialog'
import { ReadingChallengeInstallWidgetDialog } from '../activity/components/ReadingChallengeInstallWidgetDialog/ReadingChallengeInstallWidgetDialog'
import { CollectionStore } from '../collection/model/CollectionStore'
import { common } from '@kit.AbilityKit'
import { SaveCollectionUiModel } from '../collection/model/SaveArticleSheetDialog/SaveArticleSheetModels'

// TODO(data-layer) Bind the one-time tooltip flag to customizeToolbarTooltip.
let showToolbarHint: boolean = true

interface DonationPopResult { resultCode?: number; confirmed?: boolean }
interface EditPopResult { intentExtraAction?: string }
interface GalleryPopResult { argTitle?: string; resultCode?: number }
interface HistoryPopResult { extraHistoryentry?: Object }

@Builder
export function PagePageBuilder() {
  PagePage()
}

@ComponentV2
export struct PagePage {
  private pathStack: NavPathStack = new NavPathStack()
  private reader: Scroller = new Scroller()
  private pulling: boolean = false
  private offsets: number[] = []
  @Local vm: PagePageViewModel = new PagePageViewModel()
  @Local modal: string = ''
  @Local toc: boolean = false
  @Local current: number = 0
  @Local finding: boolean = false
  @Local dictionary: boolean = false
  @Local hint: boolean = false
  @Local hidden: boolean = false
  @Local landscape: boolean = false
  @Local headerHeight: number = 0
  @Local notice: string = ''

  private openDonationReminder(): void {
    this.pathStack.pushPathByName('DonationReminderPage', undefined, (info: PopInfo) => {
      const result = info.result as DonationPopResult | undefined
      if (result?.resultCode === 100) this.modal = ''
    })
  }
  // OVERLAY: SaveArticleSheetDialog
  @Local saveVisible: boolean = false
  // OVERLAY: ThemeChooserDialog
  @Local themeVisible: boolean = false
  // OVERLAY: CategoryDialog
  @Local categoriesVisible: boolean = false
  // OVERLAY: ReferenceDialog
  @Local referenceVisible: boolean = false
  // OVERLAY: LinkPreviewDialog
  @Local previewVisible: boolean = false
  // OVERLAY: DonateDialog
  @Local donateVisible: boolean = false
  // OVERLAY: SemanticSearchFeedbackDialog
  @Local semanticVisible: boolean = false
  // OVERLAY: EditSectionActivityDialog
  @Local editVisible: boolean = false
  // OVERLAY: PageActivityDialog
  @Local revertVisible: boolean = false
  // OVERLAY: ReadingChallengeInstallWidgetDialog
  @Local widgetVisible: boolean = false

  private hideHint(): void {
    this.hint = false
    showToolbarHint = false
  }

  private home(): void {
    mainShell.select('HomeFragment')
    this.pathStack.clear()
  }

  private open(input: ArticleInput, push: boolean = false): void {
    CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
    this.vm.load(input, push)
    const title = this.vm.title
    if (/^File:/i.test(title)) {
      this.pathStack.replacePathByName('FilePagePage', input)
    } else if (/^(User talk|Talk):/i.test(title)) {
      this.pathStack.replacePathByName('TalkTopicsPage', input)
    } else if (/^Special:Contributions\//i.test(title)) {
      this.pathStack.replacePathByName('UserContribListPage', title.split('/').pop())
    } else if (input.action === 'readingList') {
      this.pathStack.replacePathByName('ReadingListPage', { mode: 'PREVIEW', url: input.url })
    } else if (input.action === 'thankyou' || title.startsWith('Special:')) {
      this.pathStack.replacePathByName('SingleWebViewPage', { url: this.vm.url() })
    } else {
      const lang = input.languageCode ?? input.wikiSite ?? 'en'
      this.vm.saved = CollectionStore.hasArticle(title, lang)
      CollectionStore.recordHistory(title, lang)
      const tabInput = copyArticleInput(input)
      tabInput.title = title
      mainShell.recordTab(tabInput, input.inNewTab === true)
      if (input.showSemanticSearchFeedback) this.semanticVisible = true
      setTimeout(() => {
        this.hint = showToolbarHint && !input.error && !input.action && !input.campaign
      }, 250)
      this.jump(0)
      if (input.campaign) this.modal = 'campaign'
      switch (input.action) {
        case 'home': this.home(); break
        case 'revert': this.revertVisible = true; break
        case 'editWarning': this.editVisible = true; break
        case 'semanticFeedback': this.semanticVisible = true; break
        case 'widget': this.widgetVisible = true; break
        case 'challenge': this.pathStack.pushPathByName('ReadingChallengeOnboardingPage', undefined); break
        case 'createAccount': this.pathStack.pushPathByName('CreateAccountEncouragePage', undefined); break
        case 'diff': this.pathStack.pushPathByName('ArticleEditDetailsPage', input); break
        case 'search': this.search(); break
        case 'suggestions': this.notice = 'suggestions'; break
      }
    }
  }

  private returned(info: PopInfo): void {
    if (typeof info.result === 'string') {
      this.open({ title: info.result }, true)
    } else if (info.result && typeof info.result === 'object') {
        const edit = info.result as EditPopResult
        if (edit.intentExtraAction) {
          this.vm.refresh()
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.edit_saved_successfully') })
          return
        }
        const gallery = info.result as GalleryPopResult
        if (gallery.argTitle) {
          this.open({ title: gallery.argTitle,
            historyEntry: (info.result as HistoryPopResult).extraHistoryentry }, true)
          return
        }
      const input = info.result as ArticleInput
      if (input.action === 'newTab') this.action(9)
      else if (input.action === 'closeAll') this.pathStack.pop()
      else if (input.title || input.displayText || input.pageTitle) this.open(input, true)
      else this.vm.refresh()
      } else if (info.result === true || info.result === 1) {
      this.vm.refresh()
    }
  }

  private search(): void {
    this.pathStack.pushPathByName('SearchPage', { source: 'TOOLBAR', title: this.vm.title } as ArticleInput)
  }

  private back(): boolean {
    if (this.modal) this.modal = ''
    else if (this.toc) this.toc = false
    else if (this.finding) {
      this.finding = false
      this.vm.search('')
    } else if (this.vm.back()) this.jump(0)
    else return false
    return true
  }

  private jump(index: number): void {
    this.hidden = false
    this.toc = false
    this.current = index
    if (!this.offsets.length) return
    this.reader.scrollTo({ xOffset: 0, yOffset: index === 0 ? 0 : (this.offsets[index] ?? 0), animation: false })
  }

  private match(delta: number): void {
    const length = this.vm.hits.length
    if (!length) return
    this.vm.cursor = (this.vm.cursor + delta + length) % length
    this.jump(this.vm.hits[this.vm.cursor])
  }

  private link(url: string): void {
    this.modal = ''
    const title = decodeURIComponent(url.replace(/^.*\/wiki\//, '').replace(/^\.\//, '')).replace(/_/g, ' ')
    this.vm.target = title
    if (this.vm.target.startsWith('#cite')) this.referenceVisible = true
    else if (url.startsWith('#')) this.jump(Math.max(0, this.vm.sections.findIndex((s: ArticleSection) => s.heading === title.slice(1))))
    else if (title.startsWith('Category:')) this.pathStack.pushPathByName('CategoryPage',
      { title: title, wikiSite: this.vm.article.wikiSite || this.vm.article.languageCode || 'en' } as ArticleInput)
    else if (/^(Talk|User talk):/.test(title)) this.pathStack.pushPathByName('TalkTopicsPage', { title: title } as RoutePayload)
    else if (title.startsWith('File:')) this.gallery(title)
    else if (title.startsWith('Special:Diff') || url.includes('diff=')) this.pathStack.pushPathByName('ArticleEditDetailsPage', { url: url } as RoutePayload)
    else if (url.startsWith('geo:')) this.pathStack.pushPathByName('PlacesPage', { coordinates: url } as RoutePayload)
    else if (title.startsWith('http')) this.pathStack.pushPathByName('SingleWebViewPage', { url: url } as RoutePayload)
    else this.previewVisible = true
  }

  private gallery(file: string): void {
    this.pathStack.pushPathByName('GalleryPage', { title: this.vm.title, fileName: file, imageUrl: this.vm.image() } as RoutePayload,
      (info: PopInfo) => this.returned(info))
  }

  private edit(sectionId: number): void {
    this.vm.sectionId = sectionId
    if (this.vm.article.visualEditor && !this.vm.remember) this.modal = 'editor'
    else this.launchEditor()
  }

  private launchEditor(): void {
    this.modal = ''
    if (this.vm.article.visualEditor && this.vm.editorVisual) {
      this.pathStack.pushPathByName('SingleWebViewPage', { url: this.vm.url() + '?veaction=edit' } as RoutePayload)
    } else {
      this.pathStack.pushPathByName('EditSectionPage', { title: this.vm.title, sectionId: this.vm.sectionId,
        sectionAnchor: this.vm.sections[this.vm.sectionId]?.heading } as RoutePayload, (info: PopInfo) => this.returned(info))
    }
  }

  private description(): void {
    if (this.vm.article.anonymousLimit && !mainShell.accountName) this.modal = 'login'
    else this.pathStack.pushPathByName('DescriptionEditPage', { title: this.vm.title, text: this.vm.article.description } as RoutePayload,
      (info: PopInfo) => this.returned(info))
  }

  private action(id: number): void {
    this.hideHint()
    switch (id) {
      case 0:
        this.vm.target = this.vm.title
        this.saveVisible = true
        break
      case 1:
        this.pathStack.pushPathByName('LangLinksPage', this.vm.article, (info: PopInfo) => this.returned(info))
        break
      case 2: this.finding = true; break
      case 3:
        if (this.vm.image() && !this.landscape && this.reader.currentOffset().yOffset < this.headerHeight) {
          this.reader.scrollTo({ xOffset: 0, yOffset: this.headerHeight, animation: { duration: 250 } })
          setTimeout(() => { this.themeVisible = true }, 250)
        } else this.themeVisible = true
        break
      case 4: this.toc = true; break
      case 5: this.modal = 'share'; break
      case 6: this.vm.watched = !this.vm.watched; break
      case 7: this.pathStack.pushPathByName('TalkTopicsPage', this.vm.article); break
      case 8: this.pathStack.pushPathByName('EditHistoryListPage', this.vm.article); break
      case 9:
        this.open({ title: 'Main Page', inNewTab: true }, true)
        break
      case 10: this.home(); break
      case 11: this.categoriesVisible = true; break
      case 12: this.edit(-1); break
      case 13:
        if (this.vm.article.coordinates) this.pathStack.pushPathByName('PlacesPage', this.vm.article)
        else this.getUIContext().getPromptAction().showToast({ message: $r('app.string.action_item_view_on_map_unavailable') })
        break
      case 14: this.vm.next(); this.jump(0); break
      case 15: this.pathStack.pushPathByName('CustomizeToolbarPage', undefined); break
    }
  }

  @Builder
  tool(icon: Resource, label: Resource, action: () => void) {
    Image(icon).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
      .width(48).height(48).padding(12).accessibilityText(label).accessibilityDescription(label).onClick(action)
  }

  @Builder
  menuItem(id: number) {
    Row({ space: 16 }) {
      Image(this.vm.icon(id)).supportSvg2(true)
        .colorFilter(tintFilter(id === 13 && !this.vm.article.coordinates ? wikiTheme.inactive : wikiTheme.primary))
        .width(24).height(24)
      Text(this.vm.label(id)).fontSize(16)
        .fontColor(id === 13 && !this.vm.article.coordinates ? wikiTheme.inactive : wikiTheme.primary)
    }.padding({ left: 16, right: 16 }).height(48).width('100%').onClick(() => this.action(id))
  }

  @Builder
  overflowMenu() {
    Scroll() {
      Column() {
        if (this.vm.forward.length) {
          this.menuItem(14)
        }
        ForEach(this.vm.overflow, (id: number) => {
          if (this.vm.enabled(id, !!mainShell.accountName) || id === 12 || id === 13) {
            this.menuItem(id)
          }
        }, (id: number) => id.toString())
        Divider().color(wikiTheme.border)
        this.menuItem(15)
      }.alignItems(HorizontalAlign.Start).width('100%')
    }.width(280).align(Alignment.TopStart).backgroundColor(wikiTheme.paper)
  }

  @Builder
  tooltip() {
    Row() {
      Text($r('app.string.theme_chooser_menu_item_short_tooltip')).fontColor(wikiTheme.primary)
      this.tool($r('app.media.ic_close_black_24dp'), $r('app.string.dialog_close_description'), () => this.hideHint())
    }.padding({ left: 16 }).backgroundColor(wikiTheme.paper)
  }

  @Builder
  renderToolbar() {
    Row() {
      this.tool($r('app.media.ic_arrow_back_black_24dp'), $r('app.string.page_tabs_back'), () => {
        if (!this.back()) this.pathStack.pop()
      })
      if (this.finding) {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.menu_page_find_in_page') })
          .defaultFocus(true).layoutWeight(1).backgroundColor(Color.Transparent).fontColor(wikiTheme.primary)
          .onChange((value: string) => { this.vm.search(value); this.match(0) })
        if (this.vm.query) {
          Text((this.vm.hits.length ? this.vm.cursor + 1 : 0) + '/' + this.vm.hits.length)
            .fontSize(12).fontColor(wikiTheme.primary)
        }
        Divider().vertical(true).height(38).margin({ left: 16 }).color(wikiTheme.border)
        this.tool($r('app.media.ic_expand_less_white_24dp'), $r('app.string.find_previous'), () => this.match(-1))
        this.tool($r('app.media.ic_expand_more_white_24dp'), $r('app.string.find_next'), () => this.match(1))
      } else {
        Row({ space: 8 }) {
          Image($r('app.media.ic_search_white_24dp')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.placeholder)).width(24).height(24)
          Text($r('app.string.search_hint')).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontColor(wikiTheme.secondary).fontSize(14)
        }.layoutWeight(1).height(36).padding({ left: 12, right: 12 }).margin({ right: 4, left: 8 })
        .borderRadius(20).backgroundColor(wikiTheme.background).onClick(() => this.search())
        Stack() {
          Text(Math.max(1, mainShell.tabCount).toString()).width(21).height(20).textAlign(TextAlign.Center)
            .border({ color: wikiTheme.primary, width: 2, radius: 4 }).fontWeight(FontWeight.Bold)
            .fontColor(wikiTheme.primary).maxFontSize(10).minFontSize(7).maxLines(1)
        }.width(48).height(48).accessibilityText($r('app.string.menu_page_show_tabs')).accessibilityDescription($r('app.string.menu_page_show_tabs'))
        .onClick(() => this.pathStack.pushPathByName('TabPage', { fromPage: true,
          tabs: mainShell.tabs.slice() } as RoutePayload, (info: PopInfo) => this.returned(info)))
        if (mainShell.accountName || this.vm.article.anonymousNotification) {
          NotificationButtonView({ unreadCount: mainShell.unreadCount, action: () => {
            if (mainShell.accountName) this.pathStack.pushPathByName('NotificationPage', undefined)
            else this.pathStack.pushPathByName('TalkTopicsPage', this.vm.article)
          } })
        }
        Image($r('app.media.ic_more_vert_white_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .width(48).height(48).padding(12).accessibilityText($r('app.string.menu_feed_overflow_label')).accessibilityDescription($r('app.string.menu_feed_overflow_label'))
          .bindMenu(this.overflowMenu, { placement: Placement.BottomRight, onAppear: () => this.hideHint() })
          .bindPopup(this.hint, { builder: this.tooltip,
            placement: Placement.Bottom, onStateChange: (state) => { if (!state.isVisible) this.hideHint() } })
      }
    }.width('100%').height(56).backgroundColor(wikiTheme.paper).shadow(ShadowStyle.OUTER_DEFAULT_XS)
  }

  @Builder
  bottomBar() {
    Row() {
      ForEach(this.vm.toolbar, (id: number) => {
        Column({ space: -4 }) {
          Image(this.vm.icon(id)).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).width(24).height(24)
          Text(this.vm.label(id)).textAlign(TextAlign.Center).fontSize(11).fontWeight(FontWeight.Medium)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(wikiTheme.primary)
        }.layoutWeight(1).height(72).padding({ left: 2, right: 2, top: 12 })
        .justifyContent(FlexAlign.Center).enabled(this.vm.enabled(id, !!mainShell.accountName))
        .opacity(this.vm.enabled(id, !!mainShell.accountName) ? 1 : 0.5).onClick(() => this.action(id))
      }, (id: number) => id.toString())
    }.width('100%').backgroundColor(wikiTheme.paper).border({ width: { top: 0.5 }, color: wikiTheme.border })
  }

  @Builder
  editMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.article_header_edit_description') })
        .height(48).onClick(() => this.description())
      MenuItem({ content: $r('app.string.article_header_edit_lead_section') })
        .height(48).onClick(() => this.edit(0))
    }.backgroundColor(wikiTheme.paper)
  }

  @Builder
  section(section: ArticleSection, index: number) {
    Column({ space: 8 }) {
      Row() {
        Text(section.heading).fontSize(index === 0 ? 32 : (section.level === 2 ? 20 : 24))
          .fontFamily('serif').fontColor(wikiTheme.primary).layoutWeight(1)
          .gesture(LongPressGesture().onAction(() => {
            this.vm.define(section.heading)
            this.dictionary = true
          }))
        if (this.vm.title !== 'Main Page' && !this.vm.article.mobileWeb) {
          if (index === 0) {
            Image(this.vm.icon(12)).width(48).height(48).padding(12).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.secondary)).accessibilityText(this.vm.label(12)).accessibilityDescription(this.vm.label(12))
              .bindMenu(this.editMenu)
          } else {
            this.tool(this.vm.icon(12), this.vm.label(12), () => this.edit(index))
          }
        }
      }.width('100%')
      if (index === 0 && this.vm.article.description) {
        Text(this.vm.article.description).fontSize(16).fontColor(wikiTheme.secondary)
      }
      if (section.level !== 2) {
        Divider().color(wikiTheme.border)
      }
      HtmlText({ text: this.vm.highlighted(index), color: wikiTheme.primary, style: { size: 16 },
        lineHeight: 26, highlightStyle: wikiTheme.placeholder, linkInteractionListener: (url: string) => this.link(url),
        onLongClickLink: (url: string) => {
          this.vm.target = url
          this.saveVisible = true
        } })
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 16, left: 16, right: 16, bottom: 8 })
    .onAreaChange((_old, area) => { this.offsets[index] = Number(area.position.y) })
  }

  @Builder
  contents() {
    Row() {
      Blank().height('100%').onClick(() => { this.toc = false })
      Stack({ alignContent: Alignment.TopEnd }) {
        Scroll() {
          Column() {
            ForEach(this.vm.sections, (section: ArticleSection, index: number) => {
              Row({ space: 32 }) {
                Text(section.heading).textAlign(TextAlign.End).layoutWeight(1)
                  .fontSize(index === 0 ? 24 : (section.level === 2 ? 14 : 18))
                  .fontColor(index === this.current ? wikiTheme.progressive : wikiTheme.primary)
                Circle().width(8).height(8).fill(index === this.current ? wikiTheme.progressive : wikiTheme.placeholder)
              }.padding({ top: 16, bottom: 16, left: 32, right: 30 }).width('100%').onClick(() => this.jump(index))
            }, (s: ArticleSection, i: number) => i.toString() + JSON.stringify(s))
            Text($r('app.string.about_article_section')).width('100%').textAlign(TextAlign.End)
              .fontColor(wikiTheme.primary).fontSize(18).padding({ right: 70, top: 16, bottom: 16 })
              .onClick(() => this.jump(this.vm.sections.length))
          }.padding({ top: 64, bottom: 64 }).width('100%')
        }.align(Alignment.TopStart).height('100%')
        Image($r('app.media.ic_unfold_more_black_24dp')).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.progressive)).width(48).height(48).padding(12)
          .backgroundColor(wikiTheme.background).borderRadius(24).shadow(ShadowStyle.OUTER_DEFAULT_MD)
          .margin({ right: 10 }).onClick(() => this.jump(this.current))
      }.width(300).constraintSize({ maxWidth: '100%' }).height('100%').backgroundColor(wikiTheme.paper)
      .shadow(ShadowStyle.OUTER_DEFAULT_MD).transition(TransitionEffect.move(TransitionEdge.END))
      .gesture(SwipeGesture({ direction: SwipeDirection.Horizontal }).onAction((event: GestureEvent) => {
        if (event.angle > -90 && event.angle < 90) this.toc = false
      }))
    }.width('100%').height('100%')
  }

  @Builder
  footer() {
    Column({ space: 12 }) {
      Text($r('app.string.about_article_section')).fontColor(wikiTheme.primary).fontSize(20)
      this.menuItem(8)
      this.menuItem(7)
      this.menuItem(1)
      if (this.vm.article.coordinates) {
        this.menuItem(13)
      }
      if (this.vm.article.issues?.length) {
        Text($r('app.string.page_issues_title')).fontColor(wikiTheme.progressive).onClick(() => { this.modal = 'issues' })
      }
      Text($r('app.string.page_view_in_browser')).fontColor(wikiTheme.progressive)
        .onClick(() => this.pathStack.pushPathByName('SingleWebViewPage', { url: this.vm.url() } as RoutePayload))
      Text($r('app.string.content_license_cc_by_sa')).fontSize(12).fontColor(wikiTheme.progressive)
        .onClick(() => this.pathStack.pushPathByName('SingleWebViewPage', { url: $r('app.string.cc_by_sa_4_url') } as RoutePayload))
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(wikiTheme.background)
    .onAreaChange((_old, area) => { this.offsets[this.vm.sections.length] = Number(area.position.y) })
  }

  @Builder
  reminder() {
    Column({ space: 12 }) {
      Text(this.vm.reminder === 'wrap' ? $r('app.string.donation_reminders_wrap_up_title') :
        $r('app.string.donation_reminders_settings_option_title')).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
      Text(this.vm.reminder === 'wrap' ? $r('app.string.donation_reminders_wrap_up_message') : this.vm.reminder)
        .fontColor(wikiTheme.primary)
      AppButton({ action: () => {
        if (this.vm.reminder === 'wrap') this.modal = 'survey'
        else this.donateVisible = true
        this.vm.reminder = ''
      } }) {
        Text(this.vm.reminder === 'wrap' ? $r('app.string.donation_reminders_wrap_up_share_feedback_button') :
          $r('app.string.donation_reminders_prompt_positive_button')).fontColor(wikiTheme.paper)
      }
      this.textAction($r('app.string.donation_reminders_prompt_negative_button'), () => {
        if (this.vm.reminder !== 'wrap') this.notice = 'modify'
        this.vm.reminder = ''
      })
    }.padding(16).margin(16).borderRadius(12).backgroundColor(wikiTheme.background)
  }

  @Builder
  articleView() {
    Refresh({ refreshing: this.vm.refreshing }) {
      Scroll(this.reader) {
        Column() {
          if (this.vm.image() && !this.landscape && this.headerHeight > 0 && this.vm.title !== 'Main Page') {
            Stack({ alignContent: Alignment.BottomStart }) {
              Image(this.vm.image()).width('100%').height(this.headerHeight).objectFit(ImageFit.Cover)
                .backgroundColor(wikiTheme.background).onClick(() => this.gallery(this.vm.image()))
              if (this.vm.article.imageAction) {
                Row({ space: 8 }) {
                  Image($r('app.media.ic_add_gray_white_24dp')).width(24).height(24)
                  Text(this.vm.article.imageAction === 'tags' ? $r('app.string.suggested_edits_article_cta_image_tags') :
                    $r('app.string.suggested_edits_article_cta_image_caption')).fontColor($r('app.color.white'))
                }.height(48).padding({ left: 12 }).onClick(() => {
                  if (this.vm.article.imageAction === 'tags') {
                    this.pathStack.pushPathByName('SuggestedEditsImageTagEditPage', this.vm.article,
                      (info: PopInfo) => this.returned(info))
                  } else this.description()
                })
              }
            }
          }
          if (this.vm.reminder) {
            this.reminder()
          }
          ForEach(this.vm.sections, (section: ArticleSection, index: number) => {
            this.section(section, index)
          }, (section: ArticleSection, index: number) => index.toString() + JSON.stringify(section) + this.vm.query)
          this.footer()
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').align(Alignment.TopStart).scrollBar(BarState.Off)
      .onDidScroll((_x: number, dy: number) => {
        const y = this.reader.currentOffset().yOffset
        if (!this.finding && !this.hint && dy !== 0) this.hidden = dy > 0 && y > 56
        this.current = this.offsets.reduce((active: number, offset: number, index: number) =>
          offset <= y + 70 ? index : active, 0)
      })
    }.layoutWeight(1).width('100%').onStateChange((status: RefreshStatus) => {
      if (status === RefreshStatus.Drag || status === RefreshStatus.OverDrag) this.pulling = true
      if (status === RefreshStatus.Inactive || status === RefreshStatus.Done) this.pulling = false
    }).onRefreshing(() => {
      if (this.pulling) {
        this.pulling = false
        this.vm.refresh()
      }
    })
  }

  @Builder
  sharedSheet() {
    if (this.saveVisible) {
      SaveArticleSheetDialog({ article: { title: this.vm.title, description: this.vm.article.description,
        thumbUrl: this.vm.image(), isSaved: this.vm.saved },
        collections: CollectionStore.readLists().filter(list => list.id !== 0).map((list): SaveCollectionUiModel => ({
          id: list.id, title: list.listTitle,
          totalPages: CollectionStore.readArticles().filter(article => article.listId === list.id).length,
          containsArticle: CollectionStore.readArticles().some(article => article.listId === list.id &&
            article.apiTitle === this.vm.title && article.lang === (this.vm.article.languageCode ?? this.vm.article.wikiSite ?? 'en')) })),
        existingTitles: CollectionStore.readLists().map(list => list.listTitle),
        listLimitReached: CollectionStore.readLists().length >= 100,
        onToggleSaved: (removeEverywhere: boolean) => {
          const lang = this.vm.article.languageCode ?? this.vm.article.wikiSite ?? 'en'
          if (removeEverywhere) CollectionStore.removeArticleEverywhere(this.vm.title, lang)
          else CollectionStore.toggleDefaultArticle(this.vm.title, lang, this.vm.article.description ?? '', this.vm.image())
          this.vm.saved = CollectionStore.hasArticle(this.vm.title, lang)
        },
        onCollectionToggle: (id: number) => {
          const lang = this.vm.article.languageCode ?? this.vm.article.wikiSite ?? 'en'
          CollectionStore.toggleListArticle(this.vm.title, lang, id)
          this.vm.saved = CollectionStore.hasArticle(this.vm.title, lang)
        },
        onCreateCollection: (title: string, description: string) => {
          CollectionStore.createList(title, description)
        }, onDismiss: () => { this.saveVisible = false } })
    } else if (this.themeVisible) {
      ThemeChooserDialog({ invokeSource: 'PAGE_ACTIVITY', onDismiss: () => { this.themeVisible = false },
        onSettingsChanged: () => this.vm.refresh() })
    } else if (this.categoriesVisible) {
      CategoryDialog({ pageTitle: { wikiSite: this.vm.article.wikiSite ?? 'en', text: this.vm.title,
        displayText: this.vm.title }, categories: this.vm.article.categories ?? [],
        onOpenCategory: (category) => {
          this.categoriesVisible = false
          this.pathStack.pushPathByName('CategoryPage', { title: category.text, wikiSite: category.wikiSite } as RoutePayload)
        }, onDismiss: () => { this.categoriesVisible = false } })
    } else if (this.referenceVisible) {
      ReferenceDialog({ references: this.vm.article.references ?? [], wikiSite: this.vm.article.wikiSite ?? 'en',
        onOpenLink: (url: string) => this.link(url), onDismiss: () => { this.referenceVisible = false } })
    } else if (this.previewVisible) {
      LinkPreviewDialog({ data: { title: this.vm.target, pageUri: this.vm.url(), extractHtml: '' }, state: 'content',
        onDismiss: () => { this.previewVisible = false },
        onOpenPage: (inNewTab: boolean) => {
          this.previewVisible = false
           this.pathStack.pushPathByName('PagePage', { title: this.vm.target, inNewTab: inNewTab } as RoutePayload)
        }, onSaveArticle: () => { this.previewVisible = false; this.saveVisible = true },
        onWatch: () => { this.vm.watched = !this.vm.watched } })
    } else if (this.donateVisible) {
      DonateDialog({ args: { campaignId: this.vm.article.campaign ?? 'appmenu', languageCode: this.vm.article.wikiSite ?? 'en' },
        onDismiss: () => { this.donateVisible = false } })
    } else if (this.semanticVisible) {
      SemanticSearchFeedbackDialog({ languageCode: this.vm.article.wikiSite ?? 'en',
        searchIdSemantic: this.vm.article.semanticSearchId ?? '',
        onDismiss: () => { this.semanticVisible = false } })
    } else if (this.widgetVisible) {
      ReadingChallengeInstallWidgetDialog({ onDismiss: () => { this.widgetVisible = false } })
    } else {
      this.definitions()
    }
  }

  @Builder
  sharedModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
        .onClick(() => { this.editVisible = false; this.revertVisible = false })
      if (this.editVisible) {
        EditSectionActivityDialog({ onConfirmAbandon: () => { this.editVisible = false; this.pathStack.pop() },
          onDismiss: () => { this.editVisible = false } })
      } else if (this.revertVisible) {
        PageActivityDialog({ qNumber: this.vm.article.revertQNumber ?? '',
          onOpenLink: (url: string) => this.link(url), onDismiss: () => { this.revertVisible = false } })
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  definitions() {
    Column() {
      Row() {
        Image($r('app.media.ic_define')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .width(24).height(24).margin({ right: 12 })
        Text(this.vm.definitionTerm).fontSize(20).fontColor(wikiTheme.primary).padding(8)
      }.constraintSize({ minHeight: 64 })
      Divider().strokeWidth(0.5).color(wikiTheme.border)
      if (this.vm.definitionLoading) {
        LoadingProgress().width(36).height(36).alignSelf(ItemAlign.Center).margin({ top: 64 })
      } else if (this.vm.article.definitions?.length) {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.vm.article.definitions ?? [], (html: string) => {
              HtmlText({ text: html, linkInteractionListener: (url: string) => this.vm.define(url.split('/').pop() ?? '') })
            }, (html: string, index: number) => index.toString() + html)
          }.alignItems(HorizontalAlign.Start).width('100%')
        }.align(Alignment.TopStart).layoutWeight(1)
      } else {
        Text($r('app.string.wiktionary_no_definitions_found')).fontColor(wikiTheme.secondary).margin({ top: 16 })
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16 })
  }

  @Builder
  textAction(label: Resource, action: () => void) {
    AppTextButton({ action: action }) {
      Text(label).fontColor(wikiTheme.progressive).fontWeight(FontWeight.Medium)
    }
  }

  @Builder
  editorOption(visual: boolean) {
    Row({ space: 16 }) {
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Text(visual ? $r('app.string.editor_select_dialog_ve_title') : $r('app.string.editor_select_dialog_source_title'))
            .fontSize(16).fontColor(wikiTheme.primary).fontWeight(FontWeight.Medium)
          if (visual) {
            Image($r('app.media.ic_open_in_new_black_24px')).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.secondary)).width(20).height(20)
          }
        }
        Text(visual ? $r('app.string.editor_select_dialog_ve_subtitle') : $r('app.string.editor_select_dialog_source_subtitle'))
          .fontSize(14).fontColor(wikiTheme.secondary)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Radio({ value: visual.toString(), group: 'pageEditor' }).checked(this.vm.editorVisual === visual)
        .onChange((checked: boolean) => { if (checked) this.vm.editorVisual = visual })
    }.width('100%').constraintSize({ minHeight: 88 }).onClick(() => { this.vm.editorVisual = visual })
  }

  @Builder
  surveyOption(index: number, label: Resource) {
    Row() {
      Radio({ value: index.toString(), group: 'pageSurvey' }).checked(this.vm.survey === index)
        .onChange((checked: boolean) => { if (checked) this.vm.survey = index })
      Text(label).fontColor(wikiTheme.primary)
    }.width('100%').onClick(() => { this.vm.survey = index })
  }

  @Builder
  dialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor($r('app.color.black')).opacity(0.32)
        .onClick(() => { this.modal = '' })
      Scroll() {
        Column({ space: 12 }) {
          if (this.modal === 'editor') {
            Text($r('app.string.editor_select_dialog_title')).fontSize(20).fontColor(wikiTheme.primary)
            this.editorOption(true)
            Divider().color(wikiTheme.border)
            this.editorOption(false)
            Row({ space: 8 }) {
              Checkbox().select(this.vm.remember).onChange((value: boolean) => { this.vm.remember = value })
              Text($r('app.string.editor_select_dialog_dont_show_again')).fontSize(14).fontColor(wikiTheme.secondary).layoutWeight(1)
            }
            Row() {
              this.textAction($r('app.string.survey_dialog_cancel'), () => { this.modal = '' })
              AppButton({ action: () => this.launchEditor() }) {
                Text($r('app.string.editor_select_dialog_continue')).fontColor(wikiTheme.paper)
              }
            }.alignSelf(ItemAlign.End)
          } else if (this.modal === 'login') {
            Text($r('app.string.description_edit_anon_limit')).fontColor(wikiTheme.primary)
            Row() {
              this.textAction($r('app.string.description_edit_login_cancel_button_text'), () => { this.modal = '' })
              this.textAction($r('app.string.page_editing_login'), () => {
                this.modal = ''
                this.pathStack.pushPathByName('LoginPage', undefined)
              })
            }.alignSelf(ItemAlign.End)
          } else if (this.modal === 'issues') {
            Text($r('app.string.page_issues_title')).fontSize(20).fontColor(wikiTheme.primary)
            ForEach(this.vm.article.issues ?? [], (issue: string) => {
              Divider().color(wikiTheme.border)
              HtmlText({ text: issue, linkInteractionListener: (url: string) => this.link(url) })
            }, (issue: string, i: number) => i.toString() + issue)
            this.textAction($r('app.string.reading_list_turned_sync_off_dialog_ok'), () => { this.modal = '' })
          } else if (this.modal === 'survey') {
            Text($r('app.string.donation_reminders_wrap_up_survey_title')).fontSize(20).fontColor(wikiTheme.primary)
            Text($r('app.string.donation_reminders_wrap_up_survey_message')).fontColor(wikiTheme.secondary)
            this.surveyOption(0, $r('app.string.donation_reminders_wrap_up_survey_option_keep_it'))
            this.surveyOption(1, $r('app.string.donation_reminders_wrap_up_survey_option_remove_it'))
            this.surveyOption(2, $r('app.string.donation_reminders_wrap_up_survey_option_not_sure'))
            TextInput({ text: this.vm.feedback, placeholder: $r('app.string.donation_reminders_wrap_up_survey_optional_hint') })
              .onChange((text: string) => { this.vm.feedback = text })
            Row() {
              this.textAction($r('app.string.survey_dialog_cancel'), () => { this.modal = '' })
              AppTextButton({ isEnabled: this.vm.survey >= 0, action: () => {
                this.modal = ''
                this.getUIContext().getPromptAction().showToast({ message: $r('app.string.donation_reminders_wrap_up_survey_thank_you_message') })
              } }) {
                Text($r('app.string.survey_dialog_submit')).fontColor(wikiTheme.progressive)
              }
            }.alignSelf(ItemAlign.End)
          } else if (this.modal === 'campaign') {
            Row() {
              Blank()
              this.tool($r('app.media.ic_close_black_24dp'), $r('app.string.dialog_close_description'), () => { this.modal = '' })
            }
            HtmlText({ text: this.vm.article.campaign ?? '', style: { size: 16 }, linkInteractionListener: (url: string) => this.link(url) })
            AppButton({ action: () => { this.modal = ''; this.donateVisible = true } }) {
              Text($r('app.string.nav_item_donate')).fontColor(wikiTheme.paper)
            }
            this.textAction($r('app.string.onboarding_maybe_later'), () => {
              this.modal = ''
               this.openDonationReminder()
            })
            this.textAction($r('app.string.donation_reminders_settings_no_thanks_btn_label'), () => { this.modal = '' })
          } else {
            Text($r('app.string.menu_page_share')).fontSize(20).fontColor(wikiTheme.primary)
            Text(this.vm.url()).copyOption(CopyOptions.LocalDevice).fontColor(wikiTheme.progressive)
            this.textAction($r('app.string.survey_dialog_cancel'), () => { this.modal = '' })
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 24, bottom: 16, left: 16, right: 16 })
      }.align(Alignment.TopStart).constraintSize({ maxWidth: 560, maxHeight: '90%' }).width('90%').backgroundColor(wikiTheme.paper)
      .border({ radius: this.modal === 'campaign' ? 0 : 16, color: $r('app.color.red700'), width: this.modal === 'campaign' ? 2 : 0 })
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          if (!this.hidden || this.finding) {
            this.renderToolbar()
          }
          if (this.vm.error) {
            Column() {
              WikiErrorView({ errorType: this.vm.error, pageTitle: this.vm.title, retryForGenericError: true,
                retryClickListener: () => this.vm.refresh(), backClickListener: () => { this.pathStack.pop() } })
            }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
          } else {
            this.articleView()
          }
          if (this.notice) {
            Row() {
              Text(this.notice === 'modify' ? $r('app.string.donation_reminders_prompt_dismiss_snackbar') :
                $r('app.string.edit_saved_successfully')).fontColor(wikiTheme.paper).layoutWeight(1)
              Text(this.notice === 'modify' ? $r('app.string.donation_reminders_snackbar_modify_button_label') :
                $r('app.string.onboarding_get_started')).fontColor(wikiTheme.paper).fontWeight(FontWeight.Bold)
                .onClick(() => {
                   if (this.notice === 'modify') this.openDonationReminder()
                  else this.pathStack.pushPathByName('SuggestionsPage', undefined)
                  this.notice = ''
                })
            }.width('100%').padding(16).backgroundColor(wikiTheme.primary)
          }
          if (!this.hidden || this.finding) {
            this.bottomBar()
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.vm.refreshing) {
          Progress({ value: 100, total: 100, type: ProgressType.Linear }).width('100%').color(wikiTheme.progressive)
            .style({ strokeWidth: 4, enableScanEffect: true })
        }
        if (this.toc) {
          this.contents()
        }
        if (this.modal) {
          this.dialog()
        }
        if (this.editVisible || this.revertVisible) {
          this.sharedModal()
        }
      }.width('100%').height('100%')
      .onAreaChange((_old, area) => {
        this.landscape = Number(area.width) > Number(area.height)
        this.headerHeight = Number(area.height) < 480 ? 0 : Math.max(0, Number(area.height) * 0.4 - 56)
      })
      .bindSheet(this.dictionary || this.saveVisible || this.themeVisible || this.categoriesVisible ||
        this.referenceVisible || this.previewVisible || this.donateVisible || this.semanticVisible || this.widgetVisible,
        this.sharedSheet(), { height: this.semanticVisible ? SheetSize.LARGE :
          this.dictionary ? 320 : this.categoriesVisible ? 320 : SheetSize.FIT_CONTENT,
          detents: this.semanticVisible ? [SheetSize.LARGE] :
            this.categoriesVisible ? [320, SheetSize.LARGE] : [SheetSize.FIT_CONTENT, SheetSize.LARGE],
        dragBar: this.categoriesVisible || this.referenceVisible || this.donateVisible,
        showClose: false, backgroundColor: wikiTheme.paper, onDisappear: () => {
          this.dictionary = false; this.saveVisible = false; this.themeVisible = false; this.categoriesVisible = false
          this.referenceVisible = false; this.previewVisible = false; this.donateVisible = false
          this.semanticVisible = false; this.widgetVisible = false
        } })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const input = ctx.pathInfo.param as ArticleInput | string | undefined
      if (typeof input === 'string') this.open({ title: input })
      else this.open((input as ArticleInput) ?? {})
    })
    .onBackPressed(() => this.back())
  }
}

