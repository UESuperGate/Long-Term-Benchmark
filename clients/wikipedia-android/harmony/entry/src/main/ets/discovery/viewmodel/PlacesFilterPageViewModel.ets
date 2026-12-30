import { wikipediaLanguages } from '../../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class PlacesFilterPageViewModel {
  private prefs?: preferences.Preferences
  @Trace codes: string[] = []
  @Trace selectedCode: string = ''
  private initialCode: string = ''

  load(context: common.UIAbilityContext): void {
    this.prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    this.codes = wikipediaLanguages.codes.slice()
    this.selectedCode = String(this.prefs.getSync('filterPlacesWikiCode', this.codes[0] || 'en'))
    this.initialCode = this.selectedCode
  }

  refreshLanguages(): void {
    this.codes = wikipediaLanguages.codes.slice()
    if (!this.codes.includes(this.selectedCode)) {
      this.selectedCode = this.codes[0] || 'en'
      this.prefs?.putSync('filterPlacesWikiCode', this.selectedCode)
      this.prefs?.flush()
    }
  }

  select(code: string): void {
    this.selectedCode = code
    this.prefs?.putSync('filterPlacesWikiCode', code)
    this.prefs?.flush()
  }

  languageName(code: string): string {
    return wikipediaLanguages.title(code)
  }

  changed(): boolean {
    return this.initialCode !== this.selectedCode
  }
}
