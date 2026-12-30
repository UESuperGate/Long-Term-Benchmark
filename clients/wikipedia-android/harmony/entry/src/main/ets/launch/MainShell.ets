import { ArticleInput, copyArticleInput } from '../reader/model/PagePage/Article'
import { common } from '@kit.AbilityKit'
import { preferences } from '@kit.ArkData'

@ObservedV2
export class MainShell {
  private tabStore?: preferences.Preferences
  @Trace allArticles: boolean = false
  @Trace listAction: string = ''
  @Trace tabCount: number = 0
  @Trace tabs: ArticleInput[] = []
  @Trace unreadCount: number = 0
  @Trace toolbarVisible: boolean = true
  @Trace tab: number = 0
  @Trace showMore: boolean = false
  @Trace savedDot: boolean = true
  @Trace activityDot: boolean = true
  @Trace visible: boolean = true
  @Trace forYou: boolean = false
  @Trace accountName: string = ''
  @Trace temporary: boolean = false
  @Trace gamesSupported: boolean = true
  @Trace donate: boolean = false
  @Trace activityIntro: boolean = true

  openTabs(context: common.UIAbilityContext): void {
    this.tabStore = preferences.getPreferencesSync(context, { name: 'wikipedia_tab_session' })
    try {
      const restored = JSON.parse(this.tabStore.getSync('tabs', '[]') as string) as ArticleInput[]
      this.tabs = Array.isArray(restored) ? restored : []
    } catch (_) {
      this.tabs = []
    }
    this.tabCount = this.tabs.length
  }

  saveTabs(): void {
    this.tabCount = this.tabs.length
    this.tabStore?.putSync('tabs', JSON.stringify(this.tabs))
    this.tabStore?.flushSync()
  }

  recordTab(input: ArticleInput, newTab: boolean = false): void {
    const tab: ArticleInput = copyArticleInput(input)
    tab.inNewTab = false
    if (newTab || this.tabs.length === 0) this.tabs = this.tabs.concat(tab)
    else this.tabs = this.tabs.slice(0, -1).concat(tab)
    this.saveTabs()
  }

  select(name: string): void {
    const index = ['HomeFragment', 'ReadingListsFragment', 'HistoryFragment', 'ActivityTabFragment'].indexOf(name)
    if (index >= 0) {
      this.tab = index
    } else if (name === 'MenuNavTabDialog') {
      this.showMore = true
    } else if (name === 'DonateDialog' && !this.donate) {
      this.donate = true
    }
  }
}

export const mainShell: MainShell = new MainShell()
