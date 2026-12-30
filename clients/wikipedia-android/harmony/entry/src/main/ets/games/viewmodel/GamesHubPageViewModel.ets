import { GamesHubCard, GamesHubLanguage, GamesHubLoadState } from '../model/GamesHubPage/GamesHubModels'

@ObservedV2
export class GamesHubPageViewModel {
  @Trace selectedLanguage: string = 'en'
  @Trace languages: GamesHubLanguage[] = [
    new GamesHubLanguage('en', 'English', true),
    new GamesHubLanguage('de', 'Deutsch', true),
    new GamesHubLanguage('fr', 'Français', true),
    new GamesHubLanguage('es', 'Español', true),
    new GamesHubLanguage('pt', 'Português', true),
    new GamesHubLanguage('ru', 'Русский', true),
    new GamesHubLanguage('ar', 'العربية', true),
    new GamesHubLanguage('tr', 'Türkçe', true),
    new GamesHubLanguage('zh', '中文', true)
  ]
  @Trace cards: GamesHubCard[] = []
  @Trace state: GamesHubLoadState = 'loading'
  @Trace refreshing: boolean = false

  load(refresh: boolean = false): void {
    this.refreshing = refresh
    if (!refresh) {
      this.state = 'loading'
    }
    // TODO(data-layer) Load the app language list and four GameState entries from OnThisDayGameProvider.
    const today = new Date()
    const next: GamesHubCard[] = []
    for (let index = 0; index < 4; index++) {
      const date = new Date(today.getFullYear(), today.getMonth(), today.getDate() - index)
      next.push(new GamesHubCard(date))
    }
    this.cards = next
    this.state = 'success'
    this.refreshing = false
  }

  selectLanguage(language: GamesHubLanguage): boolean {
    if (!language.supported) {
      return false
    }
    this.selectedLanguage = language.code
    this.load()
    return true
  }

  dateLabel(date: Date): string {
    return date.toLocaleDateString(undefined, { month: 'long', day: 'numeric' })
  }

  dateKey(date: Date): string {
    const month = (date.getMonth() + 1).toString().padStart(2, '0')
    const day = date.getDate().toString().padStart(2, '0')
    return `${date.getFullYear()}-${month}-${day}`
  }
}
