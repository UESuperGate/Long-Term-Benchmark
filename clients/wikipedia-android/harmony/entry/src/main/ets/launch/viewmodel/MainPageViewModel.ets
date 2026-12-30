import { FeedStory, HomeDialog, HomeParams } from '../model/MainPage/HomeModels'
import { mainShell } from '../MainShell'
import { i18n } from '@kit.LocalizationKit'
import { CollectionStore, HistoryEntry } from '../../collection/model/CollectionStore'
import { ModuleVisibilityStore } from '../../configuration/model/ModuleVisibilityStore'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class MainPageViewModel {
  // TODO(data-layer) Replace the fixture feed and in-memory session lists with repository state.
  @Trace stories: FeedStory[] = [
    new FeedStory('Earth', 'Third planet from the Sun',
      'Earth is the only astronomical object known to harbor life. Almost all of its water is contained in its global ocean.',
      'https://upload.wikimedia.org/wikipedia/commons/9/97/The_Earth_seen_from_Apollo_17.jpg'),
    new FeedStory('Moon', 'Natural satellite of Earth',
      'The Moon is in synchronous rotation with Earth, meaning that the same side always faces our planet.',
      'https://upload.wikimedia.org/wikipedia/commons/e/e1/FullMoon2010.jpg'),
    new FeedStory('Mars', 'Fourth planet from the Sun',
      'Mars is a terrestrial planet with a thin atmosphere and a surface rich in iron oxides.',
      'https://upload.wikimedia.org/wikipedia/commons/0/02/OSIRIS_Mars_true_color.jpg')
  ]
  @Trace personalStories: FeedStory[] = this.stories.slice()
  @Trace history: string[] = []
  @Trace saved: string[] = []
  @Trace collections: string[] = []
  @Trace filed: string[] = []
  @Trace selected: string[] = []
  @Trace query: string = ''
  @Trace historyQuery: string = ''
  @Trace filter: boolean = false
  @Trace order: number = 0
  @Trace reminders: boolean[] = [true, true]
  @Trace language: string = i18n.System.getSystemLanguage().split('-')[0]
  @Trace languages: string[] = [this.language]
  @Trace dialog?: HomeDialog
  @Trace sheet: string = ''
  // STATE-UNREAD: shared overlays are mounted in the integration stage using this discriminator.
  @Trace overlay: string = ''
  // STATE-UNREAD: selected title passed to the overlay host at integration.
  @Trace target: string = ''
  @Trace hidden: string[] = []
  @Trace moduleHiddenKeys: string[] = []
  private context?: common.UIAbilityContext
  private readonly communityKeys: string[] = ['FEATURED_ARTICLE', 'TOP_READ', 'NEWS', 'ON_THIS_DAY',
    'FEATURED_IMAGE', 'DID_YOU_KNOW']

  loadModules(context: common.UIAbilityContext): void {
    this.context = context
    this.moduleHiddenKeys = ModuleVisibilityStore.read(context)
  }

  communityModuleHidden(kind: number): boolean {
    return this.moduleHiddenKeys.includes(this.communityKeys[kind]) || this.hidden.includes(String(kind))
  }
  @Trace lastHidden: string = ''
  @Trace previousHistory: string[] = []
  private previousHistoryRows: HistoryEntry[] = []
  @Trace dayCount: number = 1
  @Trace refreshing: boolean = false
  @Trace error: boolean = false
  @Trace loading: boolean = false
  @Trace personal: boolean = false
  gestureTitle: Resource = $r('app.string.explore_feed_swipe_to_explore_prompt_title')
  private previousPersonal: FeedStory[] = []
  @Trace showGesture: boolean = true
  @Trace review: boolean = false
  @Trace modulesEnabled: boolean = true
  @Trace recommendations: boolean = false
  @Trace readAloud: boolean = false
  @Trace playing: boolean = false
  @Trace surveyChoice: number = -1
  @Trace selecting: boolean = false
  @Trace widgets: boolean = false
  @Trace pendingStart: string = ''
  navigation?: NavPathStack

  refreshLocal(): void {
    this.saved = CollectionStore.readArticles().map(article => article.apiTitle)
      .filter((title: string, index: number, all: string[]) => all.indexOf(title) === index)
    this.collections = CollectionStore.readLists().filter(list => list.id !== 0).map(list => list.listTitle)
    this.history = CollectionStore.readHistory().map(entry => entry.apiTitle)
      .filter((title: string, index: number, all: string[]) => all.indexOf(title) === index)
  }

  open(name: string, param: HomeParams | null = null): void {
    mainShell.listAction = ''
    if (name.endsWith('Dialog')) {
      this.overlay = name
      return
    }
    if (name === 'SearchPage') {
      this.navigation?.pushPathByName(name, param, (info: PopInfo) => {
        if (info.result === 98) this.reset()
      })
    } else if (name === 'ExploreFeedUpdatePromptPage' || name === 'PersonalizationPage' ||
      name === 'YearInReviewOnboardingPage') {
      this.navigation?.pushPathByName(name, param, (info: PopInfo) => {
        if (info.result === true) {
          mainShell.tab = 0
          this.reset()
        }
      })
    } else {
      this.navigation?.pushPathByName(name, param)
    }
  }

  read(title: string, newTab: boolean = false): void {
    CollectionStore.recordHistory(title, this.language)
    this.history = [title, ...this.history.filter((entry: string) => entry !== title)]
    this.personal = true
    mainShell.tabCount = newTab ? mainShell.tabCount + 1 : Math.max(1, mainShell.tabCount)
    this.open('PagePage', { title: title, newTab: newTab, wikiSite: this.language })
  }

  save(title: string): void {
    this.target = title
    // OVERLAY: SaveArticleSheetDialog
    this.open('SaveArticleSheetDialog')
  }

  toggleSaved(removeEverywhere: boolean = false): void {
    if (removeEverywhere) CollectionStore.removeArticleEverywhere(this.target, this.language)
    else CollectionStore.toggleDefaultArticle(this.target, this.language)
    this.refreshLocal()
  }

  login(create: boolean): void {
    this.open('LoginPage', { create_account_first: create,
      login_request_source: mainShell.tab === 3 ? 'activity_tab' : 'reading_lists' })
  }

  choosePersonal(value: boolean): void {
    mainShell.forYou = value
    if (value && this.personal && this.showGesture) {
      this.showGesture = false
      this.dialog = new HomeDialog(this.gestureTitle,
        $r('app.string.explore_feed_swipe_to_explore_prompt_message'), $r('app.string.onboarding_got_it'))
    }
  }

  refresh(): void {
    this.refreshing = true
    this.error = false
    this.dayCount = 1
    this.lastHidden = ''
    this.hidden = this.hidden.filter((key: string) => !key.includes('/'))
    setTimeout(() => { this.refreshing = false }, 400)
  }

  hide(key: string): void {
    this.hidden = [...this.hidden, key]
    if (!key.includes('/') && this.context) {
      const moduleKey = this.communityKeys[Number(key)]
      if (moduleKey && !this.moduleHiddenKeys.includes(moduleKey)) {
        this.moduleHiddenKeys = [...this.moduleHiddenKeys, moduleKey]
        ModuleVisibilityStore.write(this.context, this.moduleHiddenKeys)
      }
    }
    this.lastHidden = key
  }

  dismissPersonal(story?: FeedStory): void {
    this.previousPersonal = this.personalStories.slice()
    this.lastHidden = 'personal'
    if (story) {
      this.personalStories = this.personalStories.filter((item: FeedStory) => item.title !== story.title)
    } else {
      this.personal = false
    }
  }

  undoHide(): void {
    if (this.lastHidden === 'personal') {
      this.personalStories = this.previousPersonal
      this.personal = true
    }
    this.hidden = this.hidden.filter((key: string) => key !== this.lastHidden)
    if (!this.lastHidden.includes('/') && this.context) {
      const moduleKey = this.communityKeys[Number(this.lastHidden)]
      if (moduleKey) {
        this.moduleHiddenKeys = this.moduleHiddenKeys.filter((key: string) => key !== moduleKey)
        ModuleVisibilityStore.write(this.context, this.moduleHiddenKeys)
      }
    }
    this.lastHidden = ''
  }

  setArticles(value: boolean): void {
    this.reset()
    mainShell.allArticles = value
  }

  reset(): void {
    this.query = ''
    this.historyQuery = ''
    this.selected = []
    this.selecting = false
    mainShell.listAction = ''
    mainShell.toolbarVisible = true
  }

  rows(): string[] {
    const items = mainShell.allArticles ? this.saved : this.collections
    const matches = items.filter((item: string) => item.toLowerCase().includes(this.query.toLowerCase()) &&
      !(mainShell.allArticles && this.filter && this.filed.includes(item)))
    if (this.order < 2) {
      matches.sort((a: string, b: string) => a.localeCompare(b))
    }
    return this.order % 2 === 0 ? matches : matches.reverse()
  }

  toggle(item: string): void {
    this.selected = this.selected.includes(item) ? this.selected.filter((title: string) => title !== item) :
      [...this.selected, item]
    this.selecting = this.selected.length > 0
  }

  remove(items: string[], history: boolean): void {
    if (history) {
      this.previousHistoryRows = CollectionStore.readHistory()
      this.previousHistory = this.history.slice()
      this.history = this.history.filter((item: string) => !items.includes(item))
      CollectionStore.removeHistory(items)
    } else if (mainShell.allArticles) {
      this.saved = this.saved.filter((item: string) => !items.includes(item))
      CollectionStore.writeArticles(CollectionStore.readArticles().filter(article => !items.includes(article.apiTitle)))
    } else {
      this.collections = this.collections.filter((item: string) => !items.includes(item))
      CollectionStore.removeLists(items)
    }
    this.selected = []
    this.selecting = false
  }

  undoHistory(): void {
    CollectionStore.restoreHistory(this.previousHistoryRows)
    this.history = this.previousHistory
    this.previousHistory = []
    this.previousHistoryRows = []
  }

  dismissReminder(): void {
    this.reminders = mainShell.allArticles ? [false, this.reminders[1]] : [this.reminders[0], false]
  }

  sync(): void {
    this.dialog = new HomeDialog($r('app.string.reading_list_prompt_turned_sync_on_dialog_title'),
      $r('app.string.reading_list_prompt_turned_sync_on_dialog_text'), $r('app.string.reading_list_prompt_turned_sync_on_dialog_enable_syncing'),
      $r('app.string.reading_list_prompt_turned_sync_on_dialog_no_thanks'), () => this.dismissReminder())
  }

  start(): void {
    // TODO(data-layer) Cold-start intent, account and preference events after onboarding.
    switch (this.pendingStart) {
      case 'logout':
        this.dialog = new HomeDialog($r('app.string.logged_out_in_background_title'), $r('app.string.logged_out_in_background_dialog'),
          $r('app.string.logged_out_in_background_login'), $r('app.string.logged_out_in_background_cancel'), () => this.login(false))
        break
      case 'shared':
        this.dialog = new HomeDialog($r('app.string.shareable_reading_lists_new_install_dialog_title'),
          $r('app.string.shareable_reading_lists_new_install_dialog_content'), $r('app.string.shareable_reading_lists_new_install_dialog_got_it'))
        break
      case 'syncOff':
        this.dialog = new HomeDialog($r('app.string.reading_list_turned_sync_off_dialog_title'), $r('app.string.reading_list_turned_sync_off_dialog_text'),
          $r('app.string.reading_list_turned_sync_off_dialog_ok'), $r('app.string.reading_list_turned_sync_off_dialog_settings'), undefined,
          () => this.open('SettingsPage'))
        break
      case 'split':
        this.dialog = new HomeDialog('', $r('app.string.split_reading_list_message', 5000), $r('app.string.reading_list_split_dialog_ok_button_text'))
        break
      case 'reward':
      case 'widget':
      case 'survey':
        this.sheet = this.pendingStart
        break
      case 'update':
        this.open('ExploreFeedUpdatePromptPage')
        break
      case 'challenge':
        this.open('ReadingChallengeOnboardingPage')
        break
      case 'encourage':
        this.open('CreateAccountEncouragePage')
        break
      case 'install':
        // OVERLAY: ReadingChallengeInstallWidgetDialog
        this.sheet = 'challengeInstall'
        break
      case 'edit':
        this.open('EditSectionPage')
        break
    }
  }
}
