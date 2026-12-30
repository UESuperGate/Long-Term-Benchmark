import { DevItem, developerItems } from '../model/DeveloperSettingsPage/DevItem'
import { common } from '@kit.AbilityKit'
import { SettingsStore } from '../model/SettingsStore'

@ObservedV2
export class DeveloperSettingsPageViewModel {
  items: DevItem[] = developerItems()
  private context?: common.UIAbilityContext

  private preferenceKey(key: string): string {
    if (key === 'app_channel') return 'channel'
    if (key === 'visited_article_page') return 'hasVisitedArticlePage'
    if (key === 'reading_app_install_id') return 'readingAppInstallID'
    if (key === 'restbase_uri_format') return 'RESTBaseUriFormat'
    return key.replace(/_([a-z])/g, (_match: string, letter: string) => letter.toUpperCase())
  }

  load(context: common.UIAbilityContext): void {
    this.context = context
    this.newest = SettingsStore.readBoolean(context, 'developerSettingsNewestFirst', false)
    this.yirEnabled = SettingsStore.readBoolean(context, 'isYearInReviewEnabled', true)
    this.items.forEach((row: DevItem) => {
      if (row.kind === 'Switch') row.checked = SettingsStore.readBoolean(context, this.preferenceKey(row.key), row.checked)
      if (row.kind === 'Text' || row.kind === 'List') row.value = SettingsStore.readString(context, this.preferenceKey(row.key))
      if (row.kind === 'Number') row.value = String(SettingsStore.readNumber(context, this.preferenceKey(row.key), 0))
    })
  }

  toggle(row: DevItem): void {
    row.checked = !row.checked
    if (this.context) SettingsStore.write(this.context, this.preferenceKey(row.key), row.checked)
  }

  toggleNewest(): void {
    this.newest = !this.newest
    if (this.context) SettingsStore.write(this.context, 'developerSettingsNewestFirst', this.newest)
  }
  @Trace newest: boolean = false
  @Trace query: string = ''
  @Trace preProd: boolean = true
  @Trace selected: DevItem = this.items[0]
  @Trace draft: string = ''
  @Trace error: string = ''
  mockFailure: string = ''
  @Trace announcementCount: number = 0
  @Trace time: Date = new Date()
  @Trace data: number = 0
  @Trace slide: string = ''
  @Trace test: boolean = false
  @Trace published: boolean = true
  @Trace period: number = 1
  @Trace country: string = 'RU'
  @Trace countryInput: string = 'RU'
  @Trace hidden: string[] = ['RU']
  @Trace yirEnabled: boolean = true
  @Trace streak: number = 0
  @Trace flags: boolean[] = [false, false, false, false]
  @Trace dates: string[] = ['', '2026-05-11', '2026-06-18']
  @Trace edits: string[] = this.dates.slice()
  @Trace newUser: boolean = true
  @Trace article: string = ''
  @Trace extract: string = ''

  choices(): string[] {
    switch (this.selected.key) {
      case 'retrofit_log_level': return ['NONE', 'BASIC', 'HEADERS', 'BODY']
      case 'event_platform_intake_base_uri_list': return ['Production', 'Beta']
      case 'yir_survey_state': return ['NOT_TRIGGERED', 'SHOULD_SHOW', 'SHOWN']
      case 'home_preference_selection': return ['COMMUNITY', 'PERSONALIZED']
      default: return ['DAILY', 'WEEKLY', 'MONTHLY']
    }
  }

  summary(row: DevItem): ResourceStr {
    if (row.key === 'announcement_shown_dialogs') {
      return $r('app.string.preferences_developer_announcement_reset_shown_dialogs_summary', this.announcementCount)
    }
    if (row.key === 'notifications_experiment_discover_dev_trigger_time') {
      return row.value || $r('app.string.dev_panel_unset_52')
    }
    if (row.kind === 'Number' || row.kind === 'Text') {
      return row.changed ? row.value : $r('app.string.preference_summary_no_value')
    }
    if (row.key === 'retrofit_log_level' || row.key === 'event_platform_intake_base_uri_list') {
      return row.value
    }
    return row.summary
  }

  visible(resolve: (value: ResourceStr) => string): DevItem[] {
    const groups: DevItem[][] = []
    const query = this.query.trim().toLowerCase()
    this.items.forEach((row: DevItem) => {
      if (row.kind === 'Heading') {
        groups.push([row])
      } else if ((this.preProd || query || (row.key !== 'reading_challenge_widgets' && row.key !== 'yir_playground')) &&
        (!query || resolve(row.title).toLowerCase().includes(query) || resolve(this.summary(row)).toLowerCase().includes(query))) {
        groups[groups.length - 1].push(row)
      }
    })
    const result: DevItem[] = []
    if (this.newest) {
      groups.reverse()
    }
    groups.forEach((group: DevItem[]) => {
      if (group.length > 1) {
        result.push(...group)
      }
    })
    return result
  }

  prepare(row: DevItem): void {
    this.selected = row
    this.error = ''
    this.draft = row.value || (row.kind === 'Number' ? '0' : row.key === 'home_preference_selection' ? 'COMMUNITY' : '')
    this.time = new Date()
    if (row.key.startsWith('missing_description_test')) {
      this.error = this.mockFailure
      // TODO(data-layer) Replace both sample summaries with EditingSuggestionsProvider responses.
      this.article = row.key.endsWith('2') ? 'Mount Everest' : 'Albert Einstein'
      this.extract = row.key.endsWith('2') ? 'Highest mountain above sea level' : 'Theoretical physicist (1879–1955)'
    }
  }

  save(value: string): void {
    const row = this.selected
    if ((row.key.startsWith('add_') || row.key.startsWith('delete_')) && this.mockFailure) {
      this.error = this.mockFailure
      return
    }
    row.changed = true
    row.value = row.kind === 'Number' ? String(Math.trunc(Number(value) || 0)) : value
    if (this.context) SettingsStore.write(this.context, this.preferenceKey(row.key), row.kind === 'Number' ?
      Math.trunc(Number(value) || 0) : row.value)
    if (row.key === 'event_platform_intake_base_uri_list') {
      const endpoint = this.items.find((item: DevItem) => item.key === 'event_platform_intake_base_uri')
      if (endpoint) {
        endpoint.value = value === 'Beta' ? 'https://intake-analytics-beta.wmflabs.org' : 'https://intake-analytics.wikimedia.org'
        endpoint.changed = true
        if (this.context) SettingsStore.write(this.context, 'eventPlatformIntakeBaseUri', endpoint.value)
      }
    }
  }

  slides(): string[] {
    return this.data === 3 ?
      ['total_articles', 'visits', 'time_spent', 'reading_streak', 'reading_pattern', 'top_topic', 'other_top_topics',
        'biggest_reading_day', 'biggest_reading_day_articles', 'category', 'revisited_articles', 'geography',
        'saved_articles', 'total_edits', 'edited_article_views', 'most_viewed_edited_articles', 'thank_you', 'you_matter', 'end'] :
      ['total_articles_empty', 'reading_streak_empty', 'reading_pattern_empty', 'top_topic_empty',
        'revisited_articles_empty', 'geography_empty', 'saved_articles_empty', 'total_edits_empty', 'end']
  }

  reasons(): string[] {
    const reasons: string[] = []
    if (!this.yirEnabled) {
      reasons.push('Year in Review is turned off in Settings')
    }
    if (!this.test) {
      return reasons
    }
    if (!this.published) {
      reasons.push("the remote config isn't published")
      return reasons
    }
    if (this.period !== 1) {
      reasons.push(this.period === 0 ? 'the date is before the active window' : 'the date is after the active window')
    }
    if (this.hidden.includes(this.country)) {
      reasons.push(this.country + ' is a hidden country')
    }
    return reasons
  }

  dateAgo(days: number): string {
    const date = new Date()
    date.setDate(date.getDate() - days)
    return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 10)
  }

  valid(index: number): boolean {
    const value = this.edits[index]
    return !value || (/^\d{4}-\d{2}-\d{2}$/.test(value) && !isNaN(Date.parse(value)) &&
      new Date(value).toISOString().slice(0, 10) === value)
  }

  state(): string {
    const today = this.dateAgo(0)
    const ended = today > (this.dates[2] || '2026-06-18')
    if (today > '2026-07-28' || this.newUser) return 'RandomArticle'
    if (today < (this.dates[1] || '2026-05-11')) return 'NotLiveYet'
    if (!this.flags[0]) return ended ? 'ChallengeConcludedNoStreak' : 'NotEnrolled'
    if (this.streak >= 25) return 'ChallengeCompleted'
    if (ended && this.dates[0] < this.dateAgo(1)) {
      return this.streak > 0 ? 'ChallengeConcludedIncomplete' : 'ChallengeConcludedNoStreak'
    }
    if (!this.streak) return 'EnrolledNotStarted'
    return this.dates[0] === today ? 'StreakOngoingReadToday' : 'StreakOngoingNeedsReading'
  }

  reset(): void {
    this.streak = 0
    this.flags = [false, this.flags[1], false, false]
    this.dates = ['', '2026-05-11', '2026-06-18']
    this.edits = this.dates.slice()
  }
}
