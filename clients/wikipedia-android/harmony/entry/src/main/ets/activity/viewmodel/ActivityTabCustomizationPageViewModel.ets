import { ActivityTabCustomizationItem } from '../model/ActivityTabCustomizationPage/ActivityTabCustomizationItem'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

interface ActivityTabModules {
  isTimeSpentEnabled: boolean
  isReadingInsightsEnabled: boolean
  isEditingInsightsEnabled: boolean
  isImpactEnabled: boolean
  isGamesEnabled: boolean
  isDonationsEnabled: boolean
  isTimelineEnabled: boolean
}

@ObservedV2
export class ActivityTabCustomizationPageViewModel {
  private prefs?: preferences.Preferences
  @Trace timeSpent: boolean = true
  @Trace readingInsights: boolean = true
  @Trace editingInsights: boolean = true
  @Trace impact: boolean = true
  @Trace games: boolean = true
  @Trace donations: boolean = false
  @Trace timeline: boolean = true
  @Trace haveAtLeastOneDonation: boolean = false
  @Trace areGamesAvailable: boolean = true

  load(context: common.UIAbilityContext): void {
    this.prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    try {
      const value = String(this.prefs.getSync('activityTabModules', ''))
      if (!value) return
      const modules = JSON.parse(value) as ActivityTabModules
      this.timeSpent = modules.isTimeSpentEnabled ?? true
      this.readingInsights = modules.isReadingInsightsEnabled ?? true
      this.editingInsights = modules.isEditingInsightsEnabled ?? true
      this.impact = modules.isImpactEnabled ?? true
      this.games = modules.isGamesEnabled ?? true
      this.donations = modules.isDonationsEnabled ?? false
      this.timeline = modules.isTimelineEnabled ?? true
    } catch (_error) { /* malformed settings use defaults */ }
  }

  rows(): ActivityTabCustomizationItem[] {
    const all: ActivityTabCustomizationItem[] = [
      { key: 'timeSpent', title: $r('app.string.activity_tab_customize_screen_time_spent_switch_title'), enabled: this.timeSpent },
      { key: 'readingInsights', title: $r('app.string.activity_tab_customize_screen_reading_insights_switch_title'), enabled: this.readingInsights },
      { key: 'editingInsights', title: $r('app.string.activity_tab_customize_screen_editing_insights_switch_title'), enabled: this.editingInsights },
      { key: 'impact', title: $r('app.string.activity_tab_customize_screen_impact_switch_title'), enabled: this.impact },
      { key: 'games', title: $r('app.string.activity_tab_customize_screen_games_switch_title'), enabled: this.games },
      { key: 'donations', title: $r('app.string.activity_tab_customize_screen_donations_switch_title'), enabled: this.donations },
      { key: 'timeline', title: $r('app.string.activity_tab_customize_screen_timeline_switch_title'), enabled: this.timeline }
    ]
    return all.filter((item: ActivityTabCustomizationItem) =>
      (item.key !== 'games' || this.areGamesAvailable) &&
      (item.key !== 'donations' || this.haveAtLeastOneDonation))
  }

  setEnabled(key: string, enabled: boolean): void {
    switch (key) {
      case 'timeSpent': this.timeSpent = enabled; break
      case 'readingInsights': this.readingInsights = enabled; break
      case 'editingInsights': this.editingInsights = enabled; break
      case 'impact': this.impact = enabled; break
      case 'games': this.games = enabled; break
      case 'donations': this.donations = enabled; break
      case 'timeline': this.timeline = enabled; break
    }
    const modules: ActivityTabModules = {
      isTimeSpentEnabled: this.timeSpent, isReadingInsightsEnabled: this.readingInsights,
      isEditingInsightsEnabled: this.editingInsights, isImpactEnabled: this.impact,
      isGamesEnabled: this.games, isDonationsEnabled: this.donations,
      isTimelineEnabled: this.timeline
    }
    this.prefs?.putSync('activityTabModules', JSON.stringify(modules))
    this.prefs?.flush()
  }

  areAllModulesEnabled(): boolean {
    return this.timeSpent && this.readingInsights && this.editingInsights && this.impact &&
      this.games && this.donations && this.timeline
  }

  noModulesVisible(): boolean {
    return !this.timeSpent && !this.readingInsights && !this.editingInsights && !this.impact &&
      (!this.areGamesAvailable || !this.games) &&
      (!this.haveAtLeastOneDonation || !this.donations) && !this.timeline
  }
}
