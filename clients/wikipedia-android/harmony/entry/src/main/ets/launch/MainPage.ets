import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { pasteboard } from '@kit.BasicServicesKit'
import { common } from '@kit.AbilityKit'
import { mainShell } from './MainShell'
import { MainPageViewModel } from './viewmodel/MainPageViewModel'
import { FeedStory, HomeDialog, HomeParams } from './model/MainPage/HomeModels'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { AppButton } from '../configuration/components/AppButton/AppButton'
import { AppTextButton } from '../configuration/components/AppTextButton/AppTextButton'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { MessageCard } from '../configuration/components/MessageCard/MessageCard'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { PageItemView } from '../configuration/components/PageItemView/PageItemView'
import { SearchEmptyView } from '../configuration/components/SearchEmptyView/SearchEmptyView'
import { SwipeAction } from '../configuration/components/SwipeAction/SwipeAction'
import { SectionHeader } from '../configuration/components/SectionHeader/SectionHeader'
import { WikiGamesModule } from '../configuration/components/WikiGamesModule/WikiGamesModule'
import { DidYouKnowModule } from '../configuration/components/DidYouKnowModule/DidYouKnowModule'
import { FadeInAsyncImage } from '../configuration/components/FadeInAsyncImage/FadeInAsyncImage'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { InfoActionScreen } from '../configuration/components/InfoActionScreen/InfoActionScreen'
import { PageIndicator } from '../configuration/components/PageIndicator/PageIndicator'
import { KtDialog } from '../configuration/components/KtDialog/KtDialog'
import { AddToReadingListDialog } from '../collection/components/AddToReadingListDialog/AddToReadingListDialog'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'
import { ReadingListItemActionsDialog } from '../collection/components/ReadingListItemActionsDialog/ReadingListItemActionsDialog'
import { ReadingListBehaviorsUtilDialog } from '../collection/components/ReadingListBehaviorsUtilDialog/ReadingListBehaviorsUtilDialog'
import { ReadingListBehaviorsUtilDialog2 } from '../collection/components/ReadingListBehaviorsUtilDialog2/ReadingListBehaviorsUtilDialog2'
import { DonateDialog } from '../support/components/DonateDialog/DonateDialog'
import { WikiReadingList } from '../configuration/components/ReadingListItemView/ReadingListItemViewModels'
import { ReadingChallengeInstallWidgetDialog } from '../activity/components/ReadingChallengeInstallWidgetDialog/ReadingChallengeInstallWidgetDialog'
import { TopReadArgs, TopReadSummary } from '../discovery/model/TopReadArticlesPage/TopReadModels'
import { NewsArgs } from '../discovery/model/NewsPage/NewsModels'
import { SaveCollectionUiModel } from '../collection/model/SaveArticleSheetDialog/SaveArticleSheetModels'
import { WikiPageTitle } from '../configuration/components/ArticleCard/ArticleCardModels'
import { CollectionStore } from '../collection/model/CollectionStore'

@ComponentV2
export struct MainPage {
  @Param tab: number = 0
  @Event onNavigate: (name: string) => void = () => {}
  @Local vm: MainPageViewModel = new MainPageViewModel()
  @Local filtering: boolean = false
  @Local current: number = 0
  private pulling: boolean = false
  private unsubscribeCollections?: () => void
  private titles: Resource[] = [$r('app.string.view_featured_article_card_title'), $r('app.string.view_top_read_card_title'),
    $r('app.string.view_card_news_title'), $r('app.string.on_this_day_card_title'), $r('app.string.view_featured_image_card_title')]
  private subtitles: Resource[] = [$r('app.string.explore_feed_featured_article_subtitle'), $r('app.string.view_top_read_card_description'),
    $r('app.string.explore_feed_in_the_news_subtitle'), $r('app.string.explore_feed_on_this_day_subtitle'), $r('app.string.explore_feed_potd_subtitle')]

  aboutToAppear(): void {
    this.vm.navigation = this.queryNavigationInfo()?.pathStack
    CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
    this.vm.loadModules(this.getUIContext().getHostContext() as common.UIAbilityContext)
    this.vm.refreshLocal()
    this.unsubscribeCollections?.()
    this.unsubscribeCollections = CollectionStore.subscribe(() => this.vm.refreshLocal())
    mainShell.allArticles = true
  }

  aboutToDisappear(): void {
    this.unsubscribeCollections?.()
    this.unsubscribeCollections = undefined
  }

  @Monitor('tab')
  tabChanged(): void {
    this.vm.refreshLocal()
    this.vm.loadModules(this.getUIContext().getHostContext() as common.UIAbilityContext)
    this.vm.reset()
    this.filtering = false
  }

  private label(value: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(value) ?? ''
  }

  private date(day: number): string {
    const value = new Date()
    value.setDate(value.getDate() - day)
    return value.toLocaleDateString(this.vm.language, { month: 'short', day: '2-digit', year: 'numeric' })
  }

  @Builder
  icon(source: Resource, color: ResourceColor, size: number) {
    Image(source).width(size).height(size).supportSvg2(true).colorFilter(tintFilter(color))
  }

  @Builder
  tool(source: Resource, label: Resource, action: () => void) {
    Image(source).width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
      .accessibilityText(label).accessibilityDescription(label).onClick(action)
  }

  @Builder
  menuItem(title: ResourceStr, action: () => void) {
    MenuItem({ content: title }).onClick(action)
  }

  @Builder
  languages() {
    Menu() {
      ForEach(this.vm.languages, (code: string) => {
        MenuItem({ content: code.toUpperCase(), startIcon: code === this.vm.language ? $r('app.media.ic_check_black_24dp') : undefined })
          .onClick(() => {
            this.vm.language = code
            this.vm.refresh()
          })
      }, (code: string) => code + this.vm.language)
      this.menuItem($r('app.string.explore_feed_manage_languages_label'), () => this.vm.open('WikipediaLanguagesPage'))
    }
  }

  @Builder
  homeTab(label: Resource, personal: boolean) {
    Column() {
      Text(label).fontSize(14).fontWeight(FontWeight.Medium).lineHeight(20)
        .fontColor(mainShell.forYou ? $r('app.color.white') : personal ? wikiTheme.primary : wikiTheme.progressive)
        .padding({ bottom: 4 }).borderWidth({ bottom: 3 })
        .borderColor(mainShell.forYou !== personal ? Color.Transparent : personal ? $r('app.color.white') : wikiTheme.progressive)
    }.padding({ left: 12, right: 12, top: 8, bottom: 8 }).onClick(() => this.vm.choosePersonal(personal))
  }

  @Builder
  header() {
    Column() {
      Row() {
        Image($r('app.media.feed_header_wordmark')).width(128).height(24).objectFit(ImageFit.Contain)
          .supportSvg2(true).colorFilter(tintFilter(mainShell.forYou ? $r('app.color.white') : wikiTheme.primary))
          .margin({ left: 20, top: 16 })
        Blank()
        if (mainShell.tabCount > 0) {
          Row() {
            Text(String(mainShell.tabCount)).fontSize(12).textAlign(TextAlign.Center)
              .fontColor(mainShell.forYou ? $r('app.color.white') : wikiTheme.primary).width(21).height(20)
              .border({ width: 2, radius: 4, color: mainShell.forYou ? $r('app.color.white') : wikiTheme.primary })
          }.width(48).height(48).justifyContent(FlexAlign.Center)
          .onClick(() => this.vm.open(mainShell.tabCount === 1 ? 'PagePage' : 'TabPage'))
        }
        if (mainShell.accountName) {
          NotificationButtonView({ unreadCount: mainShell.unreadCount, action: () => this.vm.open('NotificationPage') })
        }
      }.height(48).width('100%').alignItems(VerticalAlign.Top)
      .backgroundColor(mainShell.forYou ? withAlphaOf($r('app.color.black'), 0.8) : wikiTheme.paper)
      Row() {
        this.homeTab($r('app.string.explore_feed_community_tab_label'), false)
        this.homeTab($r('app.string.explore_feed_for_you_tab_label'), true)
        Blank()
        Row() {
          Text(this.vm.language.toUpperCase()).fontSize(14).fontColor(mainShell.forYou ? $r('app.color.white') : wikiTheme.primary)
            .constraintSize({ minWidth: 20 }).height(20).textAlign(TextAlign.Center)
          this.icon($r('app.media.ic_arrow_down_24'), mainShell.forYou ? $r('app.color.white') : wikiTheme.primary, 16)
        }.padding(4).border({ width: 1, radius: 8, color: mainShell.forYou ? $r('app.color.white') : wikiTheme.border })
          .margin({ right: 8 }).bindMenu(this.languages())
      }.padding({ left: 8, right: 8, top: 16, bottom: mainShell.forYou ? 72 : 8 }).width('100%')
      .linearGradient({ direction: GradientDirection.Bottom, colors: mainShell.forYou ?
        [[withAlphaOf($r('app.color.black'), 0.8), 0], [withAlphaOf($r('app.color.black'), 0.64), 0.18],
          [withAlphaOf($r('app.color.black'), 0.4), 0.38], [withAlphaOf($r('app.color.black'), 0.2), 0.58],
          [withAlphaOf($r('app.color.black'), 0.08), 0.76], [withAlphaOf($r('app.color.black'), 0.02), 0.9], [Color.Transparent, 1]] :
        [[Color.Transparent, 0], [Color.Transparent, 1]] })
      .hitTestBehavior(HitTestMode.Transparent)
    }.width('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  articleMenu(story: FeedStory) {
    Menu() {
      this.menuItem($r('app.string.menu_long_press_open_page'), () => this.vm.read(story.title))
      this.menuItem($r('app.string.menu_long_press_open_in_new_tab'), () => this.vm.read(story.title, true))
      MenuItem({ content: this.vm.saved.includes(story.title) ? $r('app.string.link_preview_dialog_saved_button') : $r('app.string.feed_card_add_to_default_list') }).onClick(() => this.vm.save(story.title))
      this.menuItem($r('app.string.menu_page_share'), () => this.share(story))
      this.menuItem($r('app.string.menu_long_press_copy_page'), () => this.copy(story))
    }
  }

  @Builder
  feedMenu(kind: number, day: number) {
    Menu() {
      this.menuItem($r('app.string.menu_feed_card_dismiss'), () => this.vm.hide(kind + '/' + day))
      this.menuItem($r('app.string.explore_feed_header_overflow_hide_module_label'), () => this.vm.hide(String(kind)))
    }
  }

  @Builder
  feature(story: FeedStory) {
    Stack({ alignContent: Alignment.BottomStart }) {
      FadeInAsyncImage({ model: story.image, contentScale: ImageFit.Cover }).width('100%').height(415)
      Column() {
        Row({ space: 4 }) {
          if (this.vm.saved.includes(story.title)) {
            this.tool($r('app.media.ic_bookmark_white_24dp'), $r('app.string.feed_card_add_to_default_list'), () => this.vm.save(story.title))
          } else {
            this.tool($r('app.media.ic_bookmark_border_white_24dp'), $r('app.string.feed_card_add_to_default_list'), () => this.vm.save(story.title))
          }
          this.tool($r('app.media.ic_share'), $r('app.string.view_featured_image_card_share'), () => this.share(story))
        }.backgroundColor(withAlphaOf(wikiTheme.paper, 0.85)).borderRadius(24).alignSelf(ItemAlign.End)
          .width(100)
        Blank()
        Column() {
          Text(story.title).fontSize(24).fontFamily('serif').fontColor(wikiTheme.primary)
          Text(story.description).fontSize(14).fontColor(wikiTheme.secondary).margin({ top: 2 })
          Divider().width(48).color(wikiTheme.secondary).margin({ top: 12, bottom: 12 })
          Text(story.extract).fontSize(16).fontColor(wikiTheme.primary).lineHeight(22).maxLines(5)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16).borderRadius(8).backgroundColor(wikiTheme.paper)
      }.width('100%').height(415).padding(16).backgroundColor(withAlphaOf($r('app.color.black'), 100 / 255))
    }.width('100%').height(415).backgroundColor(wikiTheme.secondary).borderRadius(16).clip(true)
      .onClick(() => this.vm.read(story.title))
  }

  @Builder
  card(kind: number, day: number, story: FeedStory) {
    Column() {
      Row() {
        Column({ space: 4 }) {
          Text(this.titles[kind]).fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
          Text(this.subtitles[kind]).fontSize(12).fontColor(wikiTheme.secondary)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.primary)).bindMenu(this.feedMenu(kind, day))
      }.width('100%').margin({ top: 8, bottom: 16 })
      if (kind === 0) {
        this.feature(story)
      } else if (kind === 4) {
        FadeInAsyncImage({ model: story.image, contentScale: ImageFit.Cover }).width('100%').height(240)
          .borderRadius(16).clip(true).onClick(() => this.vm.open('FilePagePage', { title: story.title }))
      } else {
        ForEach(kind === 1 ? this.vm.stories : [story], (entry: FeedStory) => {
          Row() {
            PageItemView({ title: entry.title, description: kind === 1 ? entry.description : entry.extract,
              imageUrl: entry.image, action: () => this.vm.read(entry.title) }).layoutWeight(1)
            Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.primary)).bindMenu(this.articleMenu(entry))
          }.width('100%')
        }, (entry: FeedStory) => entry.title + entry.description + entry.extract + entry.image)
        AppTextButton({ action: () => {
          if (kind === 1) {
            const topReadArgs: TopReadArgs = { item: {
              site: { languageCode: this.vm.language },
              articles: { date: this.date(day), articles: this.vm.stories.map((entry: FeedStory): TopReadSummary => ({
                title: entry.title, description: entry.description, thumbnailUrl: entry.image })) } } }
            const homeArgs: HomeParams = { item: topReadArgs.item }
            this.vm.open('TopReadArticlesPage', homeArgs)
          } else if (kind === 2) {
            const newsArgs: NewsArgs = { wikiSite: this.vm.language, item: {
              story: story.extract, links: [{ title: story.title, description: story.description,
                thumbnailUrl: story.image }] } }
            const homeArgs: HomeParams = { wikiSite: newsArgs.wikiSite, item: newsArgs.item }
            this.vm.open('NewsPage', homeArgs)
          } else {
            this.vm.open('OnThisDayPage')
          }
        } }) {
          Text(kind === 1 ? $r('app.string.view_top_read_card_action') : kind === 2 ? $r('app.string.view_card_news_title') : $r('app.string.more_events_text'))
            .fontColor(wikiTheme.progressive)
        }
      }
    }.width('100%').margin({ bottom: 24 })
  }

  @Builder
  emptyFeed() {
    Column({ space: 16 }) {
      Text($r('app.string.home_feed_screen_empty_state_label')).fontSize(20).fontColor(mainShell.forYou ? $r('app.color.white') : wikiTheme.primary)
      Text(mainShell.forYou ? $r('app.string.home_feed_for_you_screen_all_modules_disabled_description') :
        $r('app.string.home_feed_community_screen_all_modules_disabled_description')).textAlign(TextAlign.Center)
        .fontColor(mainShell.forYou ? $r('app.color.white') : wikiTheme.secondary)
      AppButton({ action: () => this.vm.open('HomeFeedSettingsPage') }) {
        Text($r('app.string.home_feed_screen_all_modules_disabled_btn_label')).fontColor($r('app.color.white'))
      }
    }.padding(16).width('100%').height('100%').justifyContent(FlexAlign.Center)
  }

  @Builder
  community() {
    if ([0, 1, 2, 3, 4, 5].every((kind: number) => this.vm.communityModuleHidden(kind))) {
      this.emptyFeed()
    } else {
      Scroll() {
        Column() {
          Row({ space: 10 }) {
            Text($r('app.string.explore_feed_community_disclaimer')).layoutWeight(1).fontSize(14).lineHeight(20).fontColor(wikiTheme.secondary)
            Image($r('app.media.w_nav_mark_180')).width(45).height(45)
          }.width('100%').padding(16).borderRadius(24).backgroundColor(wikiTheme.border).margin({ bottom: 16 })
          ForEach(this.days(), (day: number) => {
            Text(day === 0 ? $r('app.string.explore_feed_date_today', this.date(day)) : this.date(day))
              .fontWeight(FontWeight.Bold).fontSize(14).fontColor(wikiTheme.secondary).margin({ top: day === 0 ? 16 : 24 })
            ForEach([0, 1, 2, 3, 4], (kind: number) => {
              if (!this.vm.communityModuleHidden(kind) && !this.vm.hidden.includes(kind + '/' + day)) {
                // BUILDER-STATIC: the fixture stories never change, dismissals only mutate personalStories.
                this.card(kind, day, this.vm.stories[(day + kind) % this.vm.stories.length])
              }
            }, (kind: number) => String(kind))
            if (!this.vm.communityModuleHidden(5) && !this.vm.hidden.includes('5/' + day)) {
              DidYouKnowModule({ wikiSite: this.vm.language,
                dyk: [{ html: this.vm.stories[1].extract, text: this.vm.stories[1].extract }],
                onPageClick: title => this.vm.read(title.text),
                onFooterClick: () => this.vm.open('DidYouKnowPage', {
                  wikiSite: this.vm.language, did_you_know_items: [this.vm.stories[1].extract] }),
                onHideCardClick: () => this.vm.hide('5/' + day), onHideModuleClick: () => this.vm.hide('5') })
            }
          }, (day: number) => String(day) + this.vm.language)
          AppButton({ action: () => { this.vm.dayCount++ } }) {
            Text($r('app.string.explore_feed_community_load_more_label')).fontColor($r('app.color.white'))
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
      }.width('100%').height('100%').align(Alignment.TopStart)
    }
  }

  private link(story: FeedStory): string {
    return 'https://' + this.vm.language + '.wikipedia.org/wiki/' + encodeURIComponent(story.title)
  }

  private share(story: FeedStory): void {
    const data = new systemShare.SharedData({ utd: uniformTypeDescriptor.UniformDataType.HYPERLINK,
      content: this.link(story), title: story.title })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
      .catch(() => { this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }) })
  }

  private copy(story: FeedStory): void {
    pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.link(story)))
      .then(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.address_copied') }))
      .catch(() => { this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }) })
  }

  @Builder
  personalMenu(story: FeedStory) {
    Menu() {
      this.menuItem($r('app.string.menu_page_article_share'), () => this.share(story))
      MenuItem({ content: this.vm.saved.includes(story.title) ? $r('app.string.link_preview_dialog_saved_button') : $r('app.string.menu_page_add_to_default_list') }).onClick(() => this.vm.save(story.title))
      this.menuItem($r('app.string.menu_feed_card_dismiss'), () => {
        this.vm.dismissPersonal(story)
      })
      this.menuItem($r('app.string.explore_feed_header_overflow_hide_module_label'), () => { this.vm.dismissPersonal() })
      this.menuItem($r('app.string.explore_feed_customize_interests'), () => this.vm.open('PersonalizationPage'))
    }
  }

  @Builder
  personalEmpty() {
    Column({ space: 16 }) {
      Image($r('app.media.empty_feed_illustration')).width(125).height(125)
      Text($r('app.string.home_feed_for_you_screen_empty_title')).fontColor($r('app.color.white')).fontSize(20).textAlign(TextAlign.Center)
      Text($r('app.string.home_feed_for_you_screen_empty_description')).fontColor($r('app.color.white')).fontSize(16).textAlign(TextAlign.Center)
      Text($r('app.string.home_feed_for_you_screen_empty_ways_to_start')).fontColor($r('app.color.white')).fontWeight(FontWeight.Bold)
      Row({ space: 16 }) {
        this.icon($r('app.media.ic_baseline_tune_24'), $r('app.color.white'), 24)
        HtmlText({ text: this.label($r('app.string.home_feed_for_you_screen_empty_add_interests')), color: $r('app.color.white'),
          linkInteractionListener: () => this.vm.open('PersonalizationPage') })
      }.padding(16).width('100%').onClick(() => this.vm.open('PersonalizationPage'))
      Row({ space: 16 }) {
        this.icon($r('app.media.ic_diversity_3_24dp'), $r('app.color.white'), 24)
        HtmlText({ text: this.label($r('app.string.home_feed_for_you_screen_empty_see_community')), color: $r('app.color.white'),
          linkInteractionListener: () => this.vm.choosePersonal(false) })
      }.padding(16).width('100%').onClick(() => this.vm.choosePersonal(false))
    }.padding({ top: 64, left: 16, right: 16 }).width('100%').justifyContent(FlexAlign.Center)
  }

  @Builder
  feedAction(icon: Resource, title: Resource, message: Resource, button: Resource, route: string) {
    Column({ space: 16 }) {
      this.icon(icon, $r('app.color.white'), 48)
      Text(title).textAlign(TextAlign.Center).fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.white'))
      Text(message).textAlign(TextAlign.Center).fontSize(16).fontColor($r('app.color.white'))
      AppButton({ action: () => this.vm.open(route) }) {
        Text(button).fontColor($r('app.color.white'))
      }
    }.padding(16).justifyContent(FlexAlign.Center).width('100%').height('100%')
  }

  @Builder
  personalFeed() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (!this.vm.personal || !this.vm.personalStories.length ||
        this.vm.moduleHiddenKeys.includes('BASED_ON_INTEREST')) {
        Scroll() {
          this.personalEmpty()
        }.height('100%').width('100%')
      } else {
        Swiper() {
          ForEach(this.vm.personalStories, (story: FeedStory) => {
            Stack({ alignContent: Alignment.BottomStart }) {
              FadeInAsyncImage({ model: story.image, contentScale: ImageFit.Cover }).width('100%').height('100%')
              Column({ space: 8 }) {
                Row() {
                  Text(story.title).fontSize(26).fontFamily('serif').fontColor($r('app.color.white')).layoutWeight(1)
                  Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12).supportSvg2(true)
                    .colorFilter(tintFilter($r('app.color.white'))).bindMenu(this.personalMenu(story))
                }
                Text(story.extract).fontSize(16).fontColor($r('app.color.white')).width('100%')
                if (this.vm.readAloud) {
                  Row() {
                    Image(this.vm.playing ? $r('app.media.ic_pause_black_24dp') : $r('app.media.ic_play_arrow_black_24dp')).width(48).height(48).padding(12)
                      .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
                      .accessibilityDescription(this.vm.playing ? $r('app.string.read_aloud_card_pause') : $r('app.string.read_aloud_card_play'))
                      .accessibilityText(this.vm.playing ? $r('app.string.read_aloud_card_pause') : $r('app.string.read_aloud_card_play')).onClick(() => {
                        this.vm.playing = !this.vm.playing
                        if (!this.vm.playing) {
                          this.vm.sheet = 'audio'
                        }
                      })
                    Text($r('app.string.read_aloud_lead_section_beta_label')).fontColor(wikiTheme.primary)
                    Blank()
                    Image($r('app.media.ic_info_outline_black_24dp')).width(48).height(48).padding(12)
                      .bindMenu(this.audioMenu())
                  }.backgroundColor(wikiTheme.paper).borderRadius(16)
                }
                PageIndicator({ pageCount: this.vm.personalStories.length, currentPage: this.current })
              }.padding(16).backgroundColor(withAlphaOf($r('app.color.black'), 0.64))
            }.width('100%').height('100%').onClick(() => this.vm.read(story.title))
          }, (story: FeedStory) => story.title + story.image + story.extract)
          this.feedAction($r('app.media.ic_location_on_filled_24dp'), $r('app.string.home_feed_places_of_interest_cta_title'),
            $r('app.string.home_feed_places_of_interest_cta_description'), $r('app.string.home_feed_places_of_interest_cta_button'), 'PlacesPage')
          if (this.vm.recommendations) {
            Column({ space: 16 }) {
              Text($r('app.string.home_feed_discover_see_all_title')).fontSize(24).fontColor($r('app.color.white'))
              Text($r('app.string.home_feed_discover_see_all_description')).fontColor($r('app.color.white'))
              AppButton({ action: () => this.vm.open('ReadingListPage', { readingListMode: 'RECOMMENDED' }) }) {
                Text($r('app.string.home_feed_discover_see_all_button')).fontColor($r('app.color.white'))
              }
              AppTextButton({ action: () => this.vm.open('RecommendedReadingListSettingsPage') }) {
                Text($r('app.string.explore_feed_customize_discover')).fontColor($r('app.color.blue300'))
              }
            }.padding(16).justifyContent(FlexAlign.Center).width('100%').height('100%')
          } else {
            this.feedAction($r('app.media.ic_lightbulb_24dp'), $r('app.string.home_feed_discover_cta_title'),
              $r('app.string.home_feed_discover_cta_description'), $r('app.string.home_feed_discover_cta_button'),
              'RecommendedReadingListOnboardingPage')
          }
          if (mainShell.gamesSupported) {
            this.feedAction($r('app.media.ic_esports_24'), $r('app.string.home_feed_games_module_cta_prompt_title'),
              $r('app.string.home_feed_games_module_cta_prompt_subtitle'), $r('app.string.home_feed_games_module_cta_prompt_button_text'),
              'GamesHubPage')
            this.feedAction($r('app.media.ic_esports_24'), $r('app.string.on_this_day_game_title'),
              $r('app.string.on_this_day_game_feed_entry_card_heading'), $r('app.string.on_this_day_game_play_today_btn_text'),
              'OnThisDayGamePage')
          }
          Column({ space: 16 }) {
            this.icon($r('app.media.ic_dice_24'), $r('app.color.white'), 48)
            Text($r('app.string.view_random_article_card_title')).fontSize(20).fontColor($r('app.color.white'))
            AppButton({ action: () => this.vm.open('RandomPage', { wikiSite: this.vm.language, invokeSource: 'FEED' }) }) {
              Text($r('app.string.home_feed_random_shuffle_button')).fontColor($r('app.color.white'))
            }
          }.justifyContent(FlexAlign.Center).width('100%').height('100%')
        }.vertical(true).loop(false).indicator(false).onChange((index: number) => { this.current = index })
        .height('100%').width('100%')
      }
      this.header()
    }.width('100%').height('100%').backgroundColor($r('app.color.black'))
  }

  @Builder
  home() {
    Refresh({ refreshing: this.vm.refreshing }) {
      if (mainShell.forYou) {
        this.personalFeed()
      } else {
        Column() {
          this.header()
          Column() {
            if (this.vm.loading) {
              LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
            } else if (this.vm.error) {
              WikiErrorView({ retryForGenericError: true, retryClickListener: () => this.vm.refresh() })
            } else {
              this.community()
            }
          }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        }.width('100%').height('100%')
      }
    }.onStateChange((status: RefreshStatus) => {
        this.pulling = status === RefreshStatus.Drag || status === RefreshStatus.OverDrag || (this.pulling && status === RefreshStatus.Refresh)
      }).onRefreshing(() => {
        if (this.pulling) {
          this.pulling = false
          this.vm.refresh()
        }
      }).width('100%').height('100%')
  }

  @Builder
  savedTab(all: boolean) {
    Column() {
      Text(all ? $r('app.string.reading_lists_tab_all_articles') : $r('app.string.reading_lists_tab_collections'))
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor(all === mainShell.allArticles ? wikiTheme.progressive : wikiTheme.secondary)
      Row().width('100%').height(3).borderRadius(3).margin({ top: 10 })
        .backgroundColor(all === mainShell.allArticles ? wikiTheme.progressive : Color.Transparent)
    }.layoutWeight(1).padding({ top: 12 }).onClick(() => this.vm.setArticles(all))
  }

  @Builder
  reminder() {
    if (!mainShell.allArticles) {
      MessageCard({ label: $r('app.string.recommended_reading_list_onboarding_card_new'),
        title: $r('app.string.recommended_reading_list_onboarding_card_title'),
        message: this.label($r('app.string.recommended_reading_list_onboarding_card_message')),
        positiveButtonText: $r('app.string.recommended_reading_list_onboarding_card_positive_button'),
        negativeButtonText: $r('app.string.recommended_reading_list_onboarding_card_negative_button'),
        onPositiveButtonClick: () => {
          this.vm.dismissReminder()
          this.vm.open('RecommendedReadingListOnboardingPage')
        }, onNegativeButtonClick: () => this.vm.dismissReminder() })
    } else if (mainShell.accountName && !mainShell.temporary) {
      MessageCard({ title: $r('app.string.reading_lists_sync_reminder_title'), message: this.label($r('app.string.reading_lists_sync_reminder_text')),
        positiveButtonText: $r('app.string.reading_lists_sync_reminder_action'), negativeButtonText: $r('app.string.reading_lists_ignore_button'),
        onPositiveButtonClick: () => this.vm.sync(), onNegativeButtonClick: () => this.vm.dismissReminder() })
    } else {
      MessageCard({ title: $r('app.string.reading_list_login_reminder_title'), message: this.label($r('app.string.reading_lists_login_reminder_text')),
        positiveButtonText: $r('app.string.reading_lists_login_button'), negativeButtonText: $r('app.string.reading_lists_ignore_button'),
        onPositiveButtonClick: () => this.vm.login(false), onNegativeButtonClick: () => this.vm.dismissReminder() })
    }
  }

  @Builder
  savedEmpty() {
    Column({ space: 12 }) {
      if (this.vm.query.length) {
        Text(mainShell.allArticles ? $r('app.string.reading_lists_search_empty_articles_title') : $r('app.string.reading_lists_search_empty_collections_title'))
          .fontWeight(FontWeight.Medium).fontSize(14).textAlign(TextAlign.Center).fontColor(wikiTheme.primary)
        Text(mainShell.allArticles ? $r('app.string.reading_lists_search_empty_articles_message', this.vm.query) :
          $r('app.string.reading_lists_search_empty_collections_message', this.vm.query))
          .fontSize(14).fontColor(wikiTheme.secondary).textAlign(TextAlign.Center)
      } else if (mainShell.allArticles && this.vm.filter && this.vm.saved.length) {
        Text($r('app.string.reading_lists_empty_not_in_collection_title')).fontSize(14).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
      } else {
        Text(mainShell.allArticles ? $r('app.string.saved_list_empty_title') : $r('app.string.reading_lists_empty_collections_title'))
          .fontSize(14).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center).fontColor(wikiTheme.primary)
        Text(mainShell.allArticles ? $r('app.string.reading_lists_empty_message') : $r('app.string.reading_lists_empty_collections_description'))
          .fontSize(14).fontColor(wikiTheme.secondary).textAlign(TextAlign.Center).letterSpacing(0.25)
        if (!mainShell.allArticles) {
          AppButton({ action: () => this.createList() }) {
            Row({ space: 6 }) {
              this.icon($r('app.media.ic_add_gray_white_24dp'), $r('app.color.white'), 24)
              Text($r('app.string.reading_lists_create_new_collection')).fontColor($r('app.color.white'))
            }
          }
        }
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding({ left: 30, right: 30 })
  }

  private createList(): void {
    // OVERLAY: KtDialog
    this.vm.target = ''
    this.vm.open('KtDialog')
  }

  @Builder
  savedMenu() {
    Menu() {
      if (mainShell.listAction === 'filter') {
        this.menuItem($r('app.string.reading_lists_tab_all_articles'), () => { this.vm.filter = false })
        this.menuItem($r('app.string.reading_lists_filter_not_in_collection'), () => { this.vm.filter = true })
      } else {
        this.menuItem($r('app.string.reading_list_menu_select'), () => { this.vm.selecting = true })
        this.menuItem($r('app.string.reading_list_sort_ellipsis'), () => { this.vm.sheet = 'sort' })
        if (!mainShell.allArticles) {
          this.menuItem($r('app.string.reading_lists_menu_create_list'), () => this.createList())
          this.menuItem($r('app.string.reading_lists_menu_import_list'), () => {
            // UNWIRED: ReadingListsFragment.kt filePickerIntent — external file picker
            this.vm.open('ReadingListPage', { readingListMode: 'PREVIEW' })
          })
        }
        if (mainShell.accountName) {
          this.menuItem($r('app.string.reading_lists_refresh_sync_option'), () => this.vm.refresh())
        }
      }
    }
  }

  @Builder
  selection(history: boolean) {
    Row() {
      this.tool($r('app.media.ic_close_black_24dp'), $r('app.string.dialog_close_description'), () => this.vm.reset())
      Text($r('app.string.multi_select_items_selected', this.vm.selected.length)).fontColor(wikiTheme.primary).layoutWeight(1)
      if (!history && mainShell.allArticles) {
        this.tool($r('app.media.ic_add_gray_white_24dp'), $r('app.string.reading_lists_menu_create_list'), () => {
          // OVERLAY: AddToReadingListDialog
          this.vm.open('AddToReadingListDialog')
        })
      }
      if (!history) {
        this.tool($r('app.media.ic_outline_library_add_check_24'), $r('app.string.notifications_menu_check_all'), () => {
          this.vm.selected = this.vm.selected.length === this.vm.rows().length ? [] : this.vm.rows()
        })
      }
      this.tool($r('app.media.ic_delete_white_24dp'), $r('app.string.reading_list_menu_delete'), () => this.vm.remove(this.vm.selected, history))
    }.width('100%').height(56)
  }

  @Builder
  listMenu(item: string) {
    Menu() {
      this.menuItem($r('app.string.reading_list_menu_rename'), () => {
        this.vm.target = item
        this.vm.open('KtDialog')
      })
      this.menuItem($r('app.string.reading_list_action_menu_save_all_for_offline'), () => {
        this.vm.target = item
        // OVERLAY: ReadingListBehaviorsUtilDialog2
        this.vm.open('ReadingListBehaviorsUtilDialog2')
      })
      this.menuItem($r('app.string.reading_list_action_menu_remove_all_from_offline'), () => {
        this.vm.target = item
        this.vm.open('ReadingListBehaviorsUtilDialog2')
      })
      this.menuItem($r('app.string.reading_list_menu_export'), () => this.vm.open('ReadingListPage',
        { readingListTitle: item, exportList: true }))
      this.menuItem($r('app.string.reading_list_menu_select'), () => this.vm.toggle(item))
      this.menuItem($r('app.string.reading_list_menu_delete'), () => {
        this.vm.target = item
        // OVERLAY: ReadingListBehaviorsUtilDialog
        this.vm.open('ReadingListBehaviorsUtilDialog')
      })
      this.menuItem($r('app.string.reading_list_share_menu_label'), () => this.vm.open('ReadingListPage',
        { readingListTitle: item, share: true }))
    }
  }

  @Builder
  row(item: string, history: boolean) {
    Row() {
      PageItemView({ title: item, selected: this.vm.selected.includes(item),
        searchQuery: history ? this.vm.historyQuery : this.vm.query,
        action: () => {
          if (this.vm.selecting) {
            this.vm.toggle(item)
          } else if (history || mainShell.allArticles) {
            this.vm.read(item)
          } else {
            this.vm.open('ReadingListPage', { readingListTitle: item })
          }
        }, onLongClick: () => {
          if (!history && mainShell.allArticles) {
            this.vm.target = item
            // OVERLAY: ReadingListItemActionsDialog
            this.vm.open('ReadingListItemActionsDialog')
          } else {
            this.vm.toggle(item)
          }
        } }).layoutWeight(1)
      if (!history && !mainShell.allArticles) {
        Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.primary)).bindMenu(this.listMenu(item))
      }
    }.width('100%')
  }

  @Builder
  saved() {
    Column() {
      if (this.vm.selecting) {
        this.selection(false)
      } else if (mainShell.listAction === 'search') {
        Search({ value: this.vm.query, placeholder: mainShell.allArticles ?
          $r('app.string.reading_lists_search_saved_articles') : $r('app.string.reading_lists_search_collections') })
          .onChange((value: string) => { this.vm.query = value })
      } else {
        Row() {
          this.savedTab(true)
          this.savedTab(false)
        }.width('100%').bindMenu(mainShell.listAction === 'filter' || mainShell.listAction === 'overflow',
          this.savedMenu(), { placement: Placement.BottomRight, onDisappear: () => { mainShell.listAction = '' } })
        Divider().strokeWidth(0.5).color(wikiTheme.border)
      }
      Refresh({ refreshing: this.vm.refreshing }) {
        if (!this.vm.rows().length && (mainShell.listAction === 'search' ||
          !this.vm.reminders[mainShell.allArticles ? 0 : 1]) && (mainShell.allArticles || !this.vm.recommendations)) {
          this.savedEmpty()
        } else {
          List() {
            if (mainShell.listAction !== 'search' && this.vm.reminders[mainShell.allArticles ? 0 : 1]) {
              ListItem() {
                this.reminder()
              }.padding({ left: 16, right: 16, top: 16, bottom: 24 })
            }
            if (!mainShell.allArticles && this.vm.recommendations) {
              ListItem() {
                Row() {
                  Text($r('app.string.recommended_reading_list_title')).fontColor(wikiTheme.primary).layoutWeight(1)
                  this.tool($r('app.media.ic_settings_black_24dp'), $r('app.string.settings_item_preferences'),
                    () => this.vm.open('RecommendedReadingListSettingsPage'))
                }.padding(16).onClick(() => this.vm.open('ReadingListPage', { readingListMode: 'RECOMMENDED' }))
              }
            }
            ForEach(this.vm.rows(), (item: string) => {
              ListItem() {
                this.row(item, false)
              }
            }, (item: string) => item + String(mainShell.allArticles) + this.vm.query + String(this.vm.selected.includes(item)))
          }.height('100%').width('100%')
        }
      }.width('100%').layoutWeight(1).onStateChange((status: RefreshStatus) => {
        this.pulling = status === RefreshStatus.Drag || status === RefreshStatus.OverDrag || (this.pulling && status === RefreshStatus.Refresh)
      }).onRefreshing(() => {
        if (this.pulling) {
          this.pulling = false
          this.vm.refresh()
        }
      })
    }.height('100%').width('100%')
  }

  private days(): number[] {
    const days: number[] = []
    for (let index = 0; index < this.vm.dayCount; index++) {
      days.push(index)
    }
    return days
  }

  private matches(): string[] {
    return this.vm.history.filter((name: string) => name.toLowerCase().includes(this.vm.historyQuery.toLowerCase()))
  }

  @Builder
  swipe(item: string) {
    SwipeAction({ onSwipe: () => this.vm.remove([item], true) })
  }

  @Builder
  history() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (!this.vm.history.length) {
        Column() {
          Row().height('37.5%')
          Image($r('app.media.no_history')).height('25%').width('100%').objectFit(ImageFit.Contain)
          Text($r('app.string.history_empty_title')).fontColor(wikiTheme.primary).fontSize(20).fontWeight(FontWeight.Bold).margin({ top: 16 })
          Text($r('app.string.history_empty_message')).fontColor(wikiTheme.secondary).fontSize(16).margin({ top: 12 })
        }.height('100%').width('100%')
      } else if (!this.matches().length) {
        SearchEmptyView({ emptyTexTitle: $r('app.string.search_history_no_results') })
      }
      List() {
        ListItem() {
          Column() {
            if (this.vm.selecting) {
              this.selection(true)
            } else if (this.filtering) {
              Search({ value: this.vm.historyQuery, placeholder: $r('app.string.history_filter_list_hint') })
                .onChange((value: string) => { this.vm.historyQuery = value })
            } else {
              Column() {
                WikiCard({ containerColor: wikiTheme.background, action: () => this.vm.open('SearchPage') }) {
                  Row() {
                    this.icon($r('app.media.ic_search_white_24dp'), wikiTheme.placeholder, 24)
                    Text($r('app.string.search_hint')).layoutWeight(1).margin({ left: 16 }).fontSize(16).fontColor(wikiTheme.placeholder)
                    this.tool($r('app.media.ic_mic_black_24dp'), $r('app.string.search_hint_voice_search'),
                      () => this.vm.open('SearchPage', { voiceSearch: true }))
                  }.height(48).width('100%').padding({ left: 16 })
                }
              }.width('100%').padding({ left: 16, right: 16, bottom: 24 })
              Row() {
                Text($r('app.string.history_list_title')).fontSize(24).fontColor(wikiTheme.primary).fontWeight(FontWeight.Bold)
                  .layoutWeight(1).padding({ left: 16, right: 16 })
                if (this.vm.history.length) {
                  this.tool($r('app.media.ic_filter_list_24'), $r('app.string.history_filter_list_hint'), () => { this.filtering = true })
                  this.tool($r('app.media.ic_delete_white_24dp'), $r('app.string.menu_clear_all_history'), () => {
                    this.vm.dialog = new HomeDialog($r('app.string.dialog_title_clear_history'), $r('app.string.dialog_message_clear_history'),
                      $r('app.string.dialog_message_clear_history_yes'), $r('app.string.dialog_message_clear_history_no'), () => this.vm.remove(this.vm.history, true))
                  })
                }
              }.width('100%').height(48)
            }
          }.width('100%')
        }
        if (this.matches().length) {
          ListItem() {
            SectionHeader({ text: $r('app.string.activity_tab_timeline_today') })
          }
        }
        ForEach(this.matches(), (item: string) => {
          ListItem() {
            this.row(item, true)
          }.swipeAction({ end: this.swipe(item) })
        }, (item: string) => item + this.vm.historyQuery + String(this.vm.selected.includes(item)))
      }.width('100%').height('100%')
    }.width('100%').height('100%')
  }

  @Builder
  activityRow(title: ResourceStr, route: string) {
    Row() {
      Text(title).layoutWeight(1).fontSize(16).fontColor(wikiTheme.primary)
      this.icon($r('app.media.ic_chevron_forward_white_24dp'), wikiTheme.secondary, 24)
    }.padding(16).width('100%').onClick(() => this.vm.open(route))
  }

  @Builder
  activity() {
    Scroll() {
      Column({ space: 16 }) {
        if (!mainShell.accountName || mainShell.temporary) {
          Image($r('app.media.illustration_activity_tab_logged_out')).height(164).width(164)
          Text($r('app.string.activity_tab_logged_out_title')).fontSize(14).fontWeight(FontWeight.Medium)
            .textAlign(TextAlign.Center).fontColor(wikiTheme.primary)
          Column() {
            AppButton({ action: () => this.vm.login(true) }) {
              Row({ space: 6 }) {
                this.icon($r('app.media.ic_user_avatar'), $r('app.color.white'), 20)
                Text($r('app.string.create_account_button')).fontColor($r('app.color.white')).fontSize(14)
              }
            }
            AppTextButton({ action: () => this.vm.login(false) }) {
              Text($r('app.string.menu_login')).fontColor(wikiTheme.primary).fontSize(14)
            }
          }
        } else if (!this.vm.modulesEnabled) {
          HtmlText({ text: this.label($r('app.string.activity_tab_customize_screen_no_modules_message')),
            linkInteractionListener: () => this.vm.open('ActivityTabCustomizationPage') })
        } else {
          Row() {
            Text(mainShell.accountName).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).layoutWeight(1)
            this.tool($r('app.media.ic_baseline_tune_24'), $r('app.string.activity_tab_menu_customize'), () => this.vm.open('ActivityTabCustomizationPage'))
          }
          SectionHeader({ text: $r('app.string.activity_tab_highlights') })
          WikiCard() {
            Column() {
              Text($r('app.string.activity_tab_user_reading', mainShell.accountName)).fontSize(20).fontColor(wikiTheme.primary)
              Row({ space: 16 }) {
                Column() {
                  Text(String(this.vm.history.length)).fontSize(24).fontColor(wikiTheme.primary)
                  Text($r('app.string.activity_tab_monthly_articles_read')).fontColor(wikiTheme.secondary).fontSize(12)
                }.layoutWeight(1).onClick(() => this.onNavigate('HistoryFragment'))
                Column() {
                  Text(String(this.vm.saved.length)).fontSize(24).fontColor(wikiTheme.primary)
                  Text($r('app.string.activity_tab_monthly_articles_saved')).fontColor(wikiTheme.secondary).fontSize(12)
                }.layoutWeight(1).onClick(() => this.onNavigate('ReadingListsFragment'))
              }.margin({ top: 16 })
              if (!this.vm.history.length) {
                AppTextButton({ action: () => this.onNavigate('HomeFragment') }) {
                  Text($r('app.string.activity_tab_explore_wikipedia')).fontColor(wikiTheme.progressive)
                }
              } else {
                this.activityRow($r('app.string.activity_tab_monthly_top_categories'), 'CategoryPage')
              }
            }.width('100%').padding(16)
          }
          if (mainShell.gamesSupported) {
            WikiGamesModule({ uiState: { status: 'success' }, onPlayGameCardClick: () => this.vm.open('OnThisDayGamePage'),
              onStatsCardClick: () => this.vm.open('GamesHubPage') })
          }
          SectionHeader({ text: $r('app.string.activity_tab_impact') })
          WikiCard() {
            Column() {
              this.activityRow($r('app.string.activity_tab_impact_contributions_this_month'), 'UserContribListPage')
              this.activityRow($r('app.string.activity_tab_total_edits_all_projects'), 'UserContribListPage')
              this.activityRow($r('app.string.activity_tab_impact_suggested_edits_button'), 'SuggestedEditsTasksPage')
              this.activityRow($r('app.string.activity_tab_timeline_view_changes_button'), 'ArticleEditDetailsPage')
              this.activityRow($r('app.string.activity_tab_impact_most_viewed'), 'PagePage')
              Row() {
                Text($r('app.string.activity_tab_donation_last_donation')).fontColor(wikiTheme.primary).layoutWeight(1)
                Text($r('app.string.activity_tab_donation_unknown')).fontColor(wikiTheme.secondary)
              }.padding(16).onClick(() => {
                // OVERLAY: DonateDialog
                mainShell.donate = true
              })
            }.width('100%')
          }
        }
        if (this.vm.review) {
          MessageCard({ title: $r('app.string.year_in_review_entry_card_title_collective'),
            message: this.label($r('app.string.year_in_review_entry_card_subtitle_collective')), positiveButtonText: $r('app.string.year_in_review_get_started'),
            onPositiveButtonClick: () => this.vm.open('YearInReviewOnboardingPage') })
        }
      }.width('100%').padding(mainShell.accountName && !mainShell.temporary ? 0 : 16)
    }.width('100%').height('100%')
  }

  private external(url: Resource): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.viewData', uri: this.label(url) })
      .catch(() => { this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }) })
  }

  @Builder
  audioMenu() {
    Menu() {
      this.menuItem($r('app.string.read_aloud_lead_section_about_experiment'), () => this.external($r('app.string.read_aloud_lead_section_info_link')))
      this.menuItem($r('app.string.read_aloud_lead_section_report_issue'), () => { this.vm.sheet = 'audio' })
    }
  }

  @Builder
  survey() {
    Column({ space: 12 }) {
      Text(this.vm.sheet === 'audio' ? $r('app.string.read_aloud_lead_section_survey_title') : $r('app.string.home_feed_survey_title')).fontSize(20).fontColor(wikiTheme.primary)
      if (this.vm.sheet !== 'audio') {
        Text($r('app.string.home_feed_survey_message')).fontColor(wikiTheme.secondary)
      }
      ForEach(this.vm.sheet === 'audio' ? [$r('app.string.read_aloud_lead_section_survey_choice1'), $r('app.string.read_aloud_lead_section_survey_choice2'),
        $r('app.string.read_aloud_lead_section_survey_choice3'), $r('app.string.read_aloud_lead_section_survey_choice4'), $r('app.string.read_aloud_lead_section_survey_choice5')] :
        [$r('app.string.survey_dialog_option_very_satisfied'), $r('app.string.survey_dialog_option_satisfied'), $r('app.string.survey_dialog_option_neutral'),
          $r('app.string.survey_dialog_option_unsatisfied'), $r('app.string.survey_dialog_option_very_unsatisfied')], (title: Resource, index: number) => {
        Row() {
          Radio({ value: String(index), group: 'homeSurvey' }).checked(this.vm.surveyChoice === index)
            .onChange((checked: boolean) => { if (checked) { this.vm.surveyChoice = index } })
          Text(title).fontColor(wikiTheme.primary).layoutWeight(1)
        }.onClick(() => { this.vm.surveyChoice = index })
      }, (title: Resource) => String(title.id))
      TextArea({ placeholder: $r('app.string.survey_dialog_input_hint') })
      Row() {
        AppTextButton({ action: () => { this.vm.sheet = '' } }) {
          Text($r('app.string.survey_dialog_cancel')).fontColor(wikiTheme.progressive)
        }
        AppButton({ isEnabled: this.vm.surveyChoice >= 0, action: () => {
          this.vm.sheet = ''
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.survey_dialog_submitted_snackbar') })
        } }) {
          Text($r('app.string.survey_dialog_submit')).fontColor($r('app.color.white'))
        }
      }
    }.padding(24).backgroundColor(wikiTheme.paper).borderRadius(28)
  }

  @Builder
  widgetPreview() {
    Image($r('app.media.reading_challenge_blur_background')).objectFit(ImageFit.Cover).width('100%').height('100%')
    Image($r('app.media.widget_search')).objectFit(ImageFit.Contain).width('100%')
  }

  @Builder
  private widgetBottom() {
    AppButton({ action: () => { this.vm.sheet = '' } }) {
      Text(this.vm.widgets ? $r('app.string.search_widget_install_prompt_add') :
        $r('app.string.search_widget_install_prompt_got_it')).fontColor($r('app.color.white'))
    }
  }

  @Builder
  overlaySheet() {
    if (this.vm.overlay === 'SaveArticleSheetDialog') {
      SaveArticleSheetDialog({ article: { title: this.vm.target, isSaved: this.vm.saved.includes(this.vm.target) },
        collections: CollectionStore.readLists().filter(list => list.id !== 0).map((list): SaveCollectionUiModel => ({
          id: list.id, title: list.listTitle,
          totalPages: CollectionStore.readArticles().filter(article => article.listId === list.id).length,
          containsArticle: CollectionStore.readArticles().some(article => article.listId === list.id &&
            article.apiTitle === this.vm.target && article.lang === this.vm.language) })),
        existingTitles: this.vm.collections,
        listLimitReached: CollectionStore.readLists().length >= 100,
        onToggleSaved: (removeEverywhere: boolean) => {
          this.vm.toggleSaved(removeEverywhere)
        },
        onCollectionToggle: (id: number) => {
          CollectionStore.toggleListArticle(this.vm.target, this.vm.language, id)
          this.vm.refreshLocal()
        },
        onCreateCollection: (title: string, description: string) => {
          CollectionStore.createList(title, description); this.vm.refreshLocal()
        },
        onDismiss: () => { this.vm.overlay = '' } })
    } else if (this.vm.overlay === 'AddToReadingListDialog') {
      AddToReadingListDialog({ titles: this.vm.selected.map((title: string): WikiPageTitle => ({ wikiSite: this.vm.language, text: title,
        displayText: title })),
        lists: CollectionStore.readLists(),
        invokeSource: 'TABS_ACTIVITY', onDismiss: () => { this.vm.overlay = '' },
        onCreateList: (title: string, description: string) => {
          const list = CollectionStore.createList(title, description) ?? new WikiReadingList()
          if (!list.listTitle) list.id = -1
          this.vm.refreshLocal()
          return list
        },
        onAdd: (list, titles) => {
          titles.forEach(title => CollectionStore.addArticle(title.text, this.vm.language, list.id))
          this.vm.refreshLocal()
          return titles.map(title => title.displayText ?? title.text)
        },
        onMessage: (message) => this.getUIContext().getPromptAction().showToast({ message }) })
    } else if (this.vm.overlay === 'ReadingListItemActionsDialog') {
      ReadingListItemActionsDialog({ data: { pageId: 0, displayTitle: this.vm.target,
        readingListName: this.label($r('app.string.default_reading_list_name')),
        readingListSize: this.vm.saved.length, customCollectionCount: this.vm.collections.length,
        offline: false, hasActionMode: this.vm.selecting }, onDismiss: () => { this.vm.overlay = '' },
        onAction: (action) => {
          if (action === 'select') this.vm.toggle(this.vm.target)
          else if (action === 'delete') this.vm.remove([this.vm.target], false)
          else if (action === 'manageCollections') this.vm.open('AddToReadingListDialog')
          else if (action === 'toggleOffline') this.vm.open('ReadingListBehaviorsUtilDialog2')
          else this.vm.open('ReadingListPage', { readingListTitle: this.vm.target, share: true })
        } })
    } else if (mainShell.donate) {
      DonateDialog({ args: { campaignId: 'appmenu', languageCode: this.vm.language },
        onDismiss: () => { mainShell.donate = false } })
    }
  }

  @Builder
  sheetContent() {
    if (this.vm.overlay === 'SaveArticleSheetDialog' || this.vm.overlay === 'AddToReadingListDialog' ||
      this.vm.overlay === 'ReadingListItemActionsDialog' || mainShell.donate) {
      this.overlaySheet()
    } else if (this.vm.sheet === 'challengeInstall') {
      ReadingChallengeInstallWidgetDialog({ pinWidgetSupported: this.vm.widgets,
        onDismiss: () => { this.vm.sheet = '' }, onClose: () => { this.vm.sheet = '' },
        onAccept: () => { this.vm.sheet = '' }, onAddWidget: () => { this.vm.sheet = '' } })
    } else if (this.vm.sheet === 'widget') {
      InfoActionScreen({ title: $r('app.string.search_widget_install_prompt_title'), message: $r('app.string.search_widget_install_prompt_message'),
        onCloseClick: () => { this.vm.sheet = '' }, previewContent: () => { this.widgetPreview() },
        bottomContent: () => { this.widgetBottom() } })
    } else if (this.vm.sheet === 'reward') {
      Column({ space: 16 }) {
        this.tool($r('app.media.ic_close_black_24dp'), $r('app.string.dialog_close_description'), () => { this.vm.sheet = '' })
        Image($r('app.media.reading_challenge_reward')).width('100%').height(190).objectFit(ImageFit.Contain)
        Text($r('app.string.reading_challenge_widget_reward_title')).fontSize(20).fontColor(wikiTheme.primary)
        Text(this.label($r('app.string.reading_challenge_widget_reward_body')).replace('%%', '%')).fontColor(wikiTheme.secondary)
        AppButton({ action: () => this.external($r('app.string.reading_challenge_reward_url')) }) {
          Text(this.label($r('app.string.reading_challenge_widget_reward_button_label')).replace('%%', '%')).fontColor($r('app.color.white'))
        }
      }.padding(16).width('100%')
    } else if (this.vm.sheet === 'sort') {
      Column() {
        Text($r('app.string.reading_lists_menu_sort_by')).fontColor(wikiTheme.primary).fontSize(20).padding(16)
        ForEach(this.getUIContext().getHostContext()?.resourceManager.getStringArrayValueSync(
          mainShell.allArticles ? $r('app.strarray.sort_article_options').id : $r('app.strarray.sort_options').id) ?? [],
          (option: string, index: number) => {
            Row() {
              Text(option).fontColor(wikiTheme.primary).layoutWeight(1)
              if (this.vm.order === index) {
                this.icon($r('app.media.ic_check_black_24dp'), wikiTheme.progressive, 24)
              }
            }.height(48).padding({ left: 16, right: 16 }).width('100%').onClick(() => {
              this.vm.order = index
              this.vm.sheet = ''
            })
          }, (option: string) => option)
      }.width('100%')
    }
  }

  @Builder
  swipePrompt() {
    if (mainShell.forYou && this.vm.dialog?.title === this.vm.gestureTitle) {
      Image($r('app.media.swipe_gesture_illustration')).height(125).width('100%').objectFit(ImageFit.Contain)
    }
  }

  @Builder
  notice(dialog: HomeDialog) {
    WikipediaAlertDialog({ title: dialog.title, message: dialog.message, confirmButtonText: dialog.confirm,
      dismissButtonText: dialog.cancel, image: () => { this.swipePrompt() },
      onDismissRequest: () => { this.vm.dialog = undefined },
      onConfirmButtonClick: () => {
        dialog.action?.()
        this.vm.dialog = undefined
      }, onDismissButtonClick: () => {
        dialog.negative?.()
        this.vm.dialog = undefined
      } })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.tab === 0) {
        this.home()
      } else if (this.tab === 1) {
        this.saved()
      } else if (this.tab === 2) {
        this.history()
      } else {
        this.activity()
      }
      if ((this.tab === 0 && this.vm.lastHidden) || (this.tab === 2 && this.vm.previousHistory.length)) {
        Row() {
          Text(this.tab === 0 ? $r('app.string.menu_feed_card_dismissed') :
            $r('app.string.history_items_deleted', this.vm.previousHistory.length - this.vm.history.length))
            .fontColor(wikiTheme.paper).layoutWeight(1)
          AppTextButton({ action: () => {
            if (this.tab === 0) {
              this.vm.undoHide()
            } else {
              this.vm.undoHistory()
            }
          } }) {
            Text(this.tab === 0 ? $r('app.string.explore_feed_header_overflow_hide_module_message_action') : $r('app.string.history_item_delete_undo'))
              .fontColor(wikiTheme.paper)
          }
        }.width('100%').padding(12).backgroundColor(wikiTheme.primary)
      }
      if (this.vm.dialog || this.vm.sheet === 'survey' || this.vm.sheet === 'audio' ||
        ['KtDialog', 'ReadingListBehaviorsUtilDialog', 'ReadingListBehaviorsUtilDialog2'].includes(this.vm.overlay)) {
        Stack() {
          Row().width('100%').height('100%').backgroundColor(withAlphaOf($r('app.color.black'), 0.4)).onClick(() => {
            this.vm.dialog = undefined
            this.vm.sheet = ''
            this.vm.overlay = ''
          })
          if (this.vm.dialog) {
            // BUILDER-STATIC: one immutable notice per opening, disposed on dismiss.
            this.notice(this.vm.dialog)
          } else if (this.vm.overlay === 'KtDialog') {
            KtDialog({ primaryHint: $r('app.string.reading_list_name_hint'),
              secondaryHint: $r('app.string.reading_list_description_hint'),
              initialPrimary: this.vm.target, showSecondary: true, requireNonBlank: true,
              existingTitles: this.vm.collections.filter((title: string) => title !== this.vm.target),
              onConfirm: (title: string) => {
                if (this.vm.target) CollectionStore.renameList(this.vm.target, title.trim())
                else CollectionStore.createList(title.trim())
                this.vm.refreshLocal()
              }, onDismiss: () => { this.vm.overlay = '' } })
          } else if (this.vm.overlay === 'ReadingListBehaviorsUtilDialog') {
            ReadingListBehaviorsUtilDialog({ listTitle: this.vm.target,
              onConfirm: () => this.vm.remove([this.vm.target], false), onDismiss: () => { this.vm.overlay = '' } })
          } else if (this.vm.overlay === 'ReadingListBehaviorsUtilDialog2') {
            ReadingListBehaviorsUtilDialog2({ onAllowMobileData: () => {
              this.getUIContext().getPromptAction().showToast({ message: $r('app.string.reading_list_article_offline') })
            }, onDismiss: () => { this.vm.overlay = '' } })
          } else {
            this.survey()
          }
        }.width('100%').height('100%')
      }
    }.width('100%').height('100%').background(this.tab === 0 && mainShell.forYou ? $r('app.color.black') : wikiTheme.paper,
      { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
      .onAppear(() => {
        this.vm.navigation = this.queryNavigationInfo()?.pathStack
        this.vm.start()
      })
      .bindSheet(['sort', 'reward', 'widget', 'challengeInstall'].includes(this.vm.sheet) ||
        ['SaveArticleSheetDialog', 'AddToReadingListDialog', 'ReadingListItemActionsDialog'].includes(this.vm.overlay) || mainShell.donate,
        this.sheetContent(), {
        showClose: false, dragBar: mainShell.donate,
        height: this.vm.overlay === 'AddToReadingListDialog' ? 360 : SheetSize.FIT_CONTENT,
        backgroundColor: wikiTheme.paper, onDisappear: () => {
          this.vm.sheet = ''
          this.vm.overlay = ''
          mainShell.donate = false
        }
      })
  }
}
