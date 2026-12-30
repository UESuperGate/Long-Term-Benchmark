import { FeedConfigurationItem } from '../model/FeedConfigurationPage/FeedConfigurationItem'

@ObservedV2
export class FeedConfigurationPageViewModel {
  @Trace status: string = 'loading'
  @Trace hasInterests: boolean = false
  @Trace hasReadingHistory: boolean = false

  initialize(): void {
    this.status = 'loading'
    // TODO(data-layer): observe topicInterestDao, articleInterestDao, and historyEntryDao.
    this.hasInterests = false
    this.hasReadingHistory = false
    this.status = 'success'
  }

  items(): FeedConfigurationItem[] {
    return [
      {
        type: 'INTERESTS', title: $r('app.string.home_feed_settings_feed_configuration_interest_title'),
        description: this.hasInterests ? $r('app.string.home_feed_settings_feed_configuration_interest_subtitle') :
          $r('app.string.home_feed_settings_feed_configuration_empty_interest_subtitle'),
        icon: $r('app.media.ic_baseline_tune_24')
      },
      {
        type: 'LOCATION', title: $r('app.string.home_feed_settings_feed_configuration_location_title'),
        description: $r('app.string.home_feed_settings_feed_configuration_location_subtitle'),
        icon: $r('app.media.ic_location_on_24dp')
      },
      {
        type: 'READING_HISTORY', title: $r('app.string.home_feed_settings_feed_configuration_reading_history_title'),
        description: this.hasReadingHistory ? $r('app.string.home_feed_settings_feed_configuration_reading_history_subtitle') :
          $r('app.string.home_feed_settings_feed_configuration_empty_reading_history_subtitle'),
        icon: $r('app.media.ic_history_24')
      },
      {
        type: 'LANGUAGES', title: $r('app.string.home_feed_settings_feed_configuration_languages_title'),
        description: $r('app.string.home_feed_settings_feed_configuration_languages_subtitle'),
        icon: $r('app.media.ic_translate_white_24dp')
      }
    ]
  }
}
