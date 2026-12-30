export interface ForYouModuleSetting {
  key: string
  title: Resource
  subtitle: Resource
}

export const FOR_YOU_MODULES: ForYouModuleSetting[] = [
  { key: 'READ_ALOUD_LEAD_SECTION', title: $r('app.string.home_feed_settings_read_aloud_lead_section_title'),
    subtitle: $r('app.string.home_feed_settings_read_aloud_lead_section_subtitle') },
  { key: 'BASED_ON_INTEREST', title: $r('app.string.home_feed_settings_based_on_interest_title'),
    subtitle: $r('app.string.home_feed_settings_based_on_interest_subtitle') },
  { key: 'BECAUSE_YOU_READ', title: $r('app.string.view_because_you_read_card_title'),
    subtitle: $r('app.string.home_feed_settings_because_you_read_subtitle') },
  { key: 'CONTINUE_READING', title: $r('app.string.home_feed_settings_continue_reading_title'),
    subtitle: $r('app.string.home_feed_settings_continue_reading_subtitle') },
  { key: 'PLACES_OF_INTEREST', title: $r('app.string.home_feed_settings_places_of_interest_title'),
    subtitle: $r('app.string.home_feed_settings_places_of_interest_subtitle') },
  { key: 'DISCOVER', title: $r('app.string.home_feed_settings_discover_title'),
    subtitle: $r('app.string.home_feed_settings_discover_subtitle') },
  { key: 'RANDOM', title: $r('app.string.home_feed_random_title'),
    subtitle: $r('app.string.home_feed_random_subtitle') },
  { key: 'GAMES', title: $r('app.string.home_feed_settings_games_title'),
    subtitle: $r('app.string.home_feed_settings_games_subtitle') }
]
