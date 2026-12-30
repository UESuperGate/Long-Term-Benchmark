import { YearInReviewSlide } from '../model/YearInReviewPage/YearInReviewSlide'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

interface CachedReadingStats {
  articlesReadCount?: number
  visitedDaysCount?: number
  articlesSavedTotal?: number
}
interface CachedEditingStats { totalEditCount?: number }
interface CachedYearStats {
  readingStats?: CachedReadingStats
  editingStats?: CachedEditingStats
}

@ObservedV2
export class YearInReviewPageViewModel {
  @Trace state: string = 'loading'
  @Trace slides: YearInReviewSlide[] = []
  @Trace isPersonalized: boolean = false
  @Trace isDonor: boolean = false
  @Trace isDonationEligible: boolean = true
  @Trace canShareHighlights: boolean = false

  load(context?: common.UIAbilityContext): void {
    this.state = 'loading'
    if (context) {
      try {
        const prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
        const cached = JSON.parse(String(prefs.getSync('yirCachedStats', '{}'))) as Record<string, CachedYearStats>
        const stats = cached['2026']
        if (stats?.readingStats) {
          const reading = stats.readingStats
          const editing = stats.editingStats
          const personalized = Number(reading.articlesReadCount ?? 0) >= 3 &&
            (Number(reading.visitedDaysCount ?? 0) >= 2 || Number(editing?.totalEditCount ?? 0) > 0)
          if (personalized) {
            this.isPersonalized = true
            this.slides = [
              { id: 'total_articles', headline: $r('app.string.yir_article_count_headline'),
                value: String(reading.articlesReadCount ?? 0), body: $r('app.string.yir_article_count_supporting'), kind: 'stat' },
              { id: 'visits', headline: $r('app.string.yir_days_visited_headline', 2026),
                value: String(reading.visitedDaysCount ?? 0), body: '', kind: 'stat' },
              { id: 'end', headline: $r('app.string.yir_closing_headline'), value: '',
                body: $r('app.string.yir_closing_supporting'), kind: 'end' }
            ]
            this.state = 'success'
            return
          }
        }
      } catch (_error) { /* ignore malformed cache and use collective flow */ }
    }
    // TODO(data-layer) Replace fallback remote config and anonymous flow with YearInReviewRepository data.
    this.slides = [
      { id: 'collective_hours_read', headline: $r('app.string.yir_community_reading_hours_headline', 2026),
        value: '2,376,881,343', body: $r('app.plural.yir_community_reading_hours_supporting', 270000, 270000), kind: 'stat' },
      { id: 'collective_languages', headline: $r('app.string.yir_community_languages_title'),
        value: '300+', body: $r('app.string.yir_community_languages_supporting'), kind: 'stat' },
      { id: 'collective_articles', headline: $r('app.string.yir_community_articles_headline'),
        value: '65,667,790', body: $r('app.string.yir_community_articles_supporting'), kind: 'stat' },
      { id: 'collective_saved_articles', headline: $r('app.string.yir_community_saved_articles_headline', 2026),
        value: '46,392,587', body: $r('app.string.yir_community_saved_articles_supporting'), kind: 'stat' },
      { id: 'collective_volunteer_editors', headline: $r('app.string.yir_community_editors_headline'),
        value: '1,234,567', body: $r('app.string.yir_community_editors_supporting'), kind: 'stat' },
      { id: 'collective_edits', headline: $r('app.string.yir_community_edits_headline'),
        value: '78,952,894', body: $r('app.string.yir_community_edits_supporting'), kind: 'stat' },
      { id: 'collective_global_reach', headline: $r('app.string.yir_community_global_reach_title'),
        value: '', body: $r('app.string.yir_community_global_reach_supporting'), kind: 'stat' },
      { id: 'you_matter', headline: $r('app.string.yir_non_contributor_headline'),
        value: '', body: $r('app.string.yir_community_contribute_supporting'), kind: 'stat' },
      { id: 'end', headline: $r('app.string.yir_closing_headline'),
        value: '', body: $r('app.string.yir_closing_supporting'), kind: 'end' }
    ]
    this.state = 'success'
  }

  // SETTER-UNUSED: YearInReviewRepository integration supplies the personalized branch after account data loads.
  loadPersonalized(): void {
    this.isPersonalized = true
    // TODO(data-layer) Build only insights whose repository status is PERSONALIZED or EMPTY_STATE.
    this.slides = [
      { id: 'total_articles', headline: $r('app.string.yir_article_count_headline'), value: '0',
        body: $r('app.string.yir_article_count_supporting'), kind: 'stat' },
      { id: 'visits', headline: $r('app.string.yir_days_visited_headline', 2026), value: '0',
        body: '', kind: 'stat' },
      { id: 'top_topic_empty', headline: $r('app.string.yir_top_topic_empty_headline', 2026), value: '',
        body: $r('app.string.yir_top_topic_empty_supporting'), kind: 'stat' },
      { id: 'revisited_articles_empty', headline: $r('app.string.yir_reread_articles_empty_headline'),
        value: '', body: $r('app.string.yir_reread_articles_empty_supporting'), kind: 'stat' },
      { id: 'geography_empty', headline: $r('app.string.yir_places_empty_headline'), value: '',
        body: $r('app.string.yir_places_empty_supporting', 2026), kind: 'stat' },
      { id: 'saved_articles_empty', headline: $r('app.string.yir_saved_articles_empty_headline'), value: '',
        body: $r('app.string.yir_saved_articles_empty_supporting'), kind: 'stat' },
      { id: 'total_edits_empty', headline: $r('app.string.yir_edits_empty_headline'), value: '',
        body: $r('app.string.yir_edits_empty_supporting'), kind: 'stat' },
      { id: 'end', headline: $r('app.string.yir_closing_headline'), value: '',
        body: $r('app.string.yir_closing_supporting'), kind: 'end' }
    ]
    this.state = 'success'
  }

}
