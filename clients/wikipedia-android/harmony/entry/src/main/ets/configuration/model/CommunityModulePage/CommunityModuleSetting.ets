export interface CommunityModuleSetting {
  key: string
  title: Resource
  subtitle: Resource
}

export const COMMUNITY_MODULES: CommunityModuleSetting[] = [
  { key: 'FEATURED_ARTICLE', title: $r('app.string.view_featured_article_card_title'),
    subtitle: $r('app.string.explore_feed_featured_article_subtitle') },
  { key: 'TOP_READ', title: $r('app.string.view_top_read_card_title'),
    subtitle: $r('app.string.view_top_read_card_description') },
  { key: 'DID_YOU_KNOW', title: $r('app.string.home_feed_did_you_know_title'),
    subtitle: $r('app.string.home_feed_did_you_know_subtitle') },
  { key: 'NEWS', title: $r('app.string.view_card_news_title'),
    subtitle: $r('app.string.explore_feed_in_the_news_subtitle') },
  { key: 'ON_THIS_DAY', title: $r('app.string.on_this_day_card_title'),
    subtitle: $r('app.string.explore_feed_on_this_day_subtitle') },
  { key: 'FEATURED_IMAGE', title: $r('app.string.view_featured_image_card_title'),
    subtitle: $r('app.string.explore_feed_potd_subtitle') }
]
