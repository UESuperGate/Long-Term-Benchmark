import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'

export type PersonalizationStep = 'CURIOSITY' | 'INTERESTS' | 'HOME_PREFERENCE'
export type PersonalizationLoadState = 'loading' | 'success' | 'error' | 'empty'
export type HomePreferenceType = 'COMMUNITY' | 'PERSONALIZED'

export interface PersonalizationArgs {
  showInterestsOnly?: boolean
}

export interface PersonalizationSearchResult {
  extraReturnLinkTitle?: string
}

export interface PersonalizationTopic {
  id: string
  title: Resource
  selected: boolean
}

export interface PersonalizationArticle {
  id: string
  page: WikiPageTitle
  selected: boolean
}

export interface PersonalizationPreview {
  id: string
  title: string
  description: string
  tag: string
  imageUrl: string
}

// ArticleTopics.all in Android source defines this order.
export const PERSONALIZATION_TOPICS: PersonalizationTopic[] = [
  { id: 'architecture', title: $r('app.string.wikimedia_articletopics_topic_architecture'), selected: false },
  { id: 'art', title: $r('app.string.wikimedia_articletopics_topic_art'), selected: false },
  { id: 'comics-and-anime', title: $r('app.string.wikimedia_articletopics_topic_comics_and_anime'), selected: false },
  { id: 'entertainment', title: $r('app.string.wikimedia_articletopics_topic_entertainment'), selected: false },
  { id: 'fashion', title: $r('app.string.wikimedia_articletopics_topic_fashion'), selected: false },
  { id: 'literature', title: $r('app.string.wikimedia_articletopics_topic_literature'), selected: false },
  { id: 'music', title: $r('app.string.wikimedia_articletopics_topic_music'), selected: false },
  { id: 'performing-arts', title: $r('app.string.wikimedia_articletopics_topic_performing_arts'), selected: false },
  { id: 'sports', title: $r('app.string.wikimedia_articletopics_topic_sports'), selected: false },
  { id: 'tv-and-film', title: $r('app.string.wikimedia_articletopics_topic_tv_and_film'), selected: false },
  { id: 'video-games', title: $r('app.string.wikimedia_articletopics_topic_video_games'), selected: false },
  { id: 'biography', title: $r('app.string.wikimedia_articletopics_topic_biography'), selected: false },
  { id: 'women', title: $r('app.string.wikimedia_articletopics_topic_women'), selected: false },
  { id: 'business-and-economics', title: $r('app.string.wikimedia_articletopics_topic_business_and_economics'), selected: false },
  { id: 'education', title: $r('app.string.wikimedia_articletopics_topic_education'), selected: false },
  { id: 'food-and-drink', title: $r('app.string.wikimedia_articletopics_topic_food_and_drink'), selected: false },
  { id: 'history', title: $r('app.string.wikimedia_articletopics_topic_history'), selected: false },
  { id: 'military-and-warfare', title: $r('app.string.wikimedia_articletopics_topic_military_and_warfare'), selected: false },
  { id: 'philosophy-and-religion', title: $r('app.string.wikimedia_articletopics_topic_philosophy_and_religion'), selected: false },
  { id: 'politics-and-government', title: $r('app.string.wikimedia_articletopics_topic_politics_and_government'), selected: false },
  { id: 'society', title: $r('app.string.wikimedia_articletopics_topic_society'), selected: false },
  { id: 'transportation', title: $r('app.string.wikimedia_articletopics_topic_transportation'), selected: false },
  { id: 'biology', title: $r('app.string.wikimedia_articletopics_topic_biology'), selected: false },
  { id: 'chemistry', title: $r('app.string.wikimedia_articletopics_topic_chemistry'), selected: false },
  { id: 'computers-and-internet', title: $r('app.string.wikimedia_articletopics_topic_computers_and_internet'), selected: false },
  { id: 'earth-and-environment', title: $r('app.string.wikimedia_articletopics_topic_earth_and_environment'), selected: false },
  { id: 'engineering', title: $r('app.string.wikimedia_articletopics_topic_engineering'), selected: false },
  { id: 'general-science', title: $r('app.string.wikimedia_articletopics_topic_general_science'), selected: false },
  { id: 'mathematics', title: $r('app.string.wikimedia_articletopics_topic_mathematics'), selected: false },
  { id: 'medicine-and-health', title: $r('app.string.wikimedia_articletopics_topic_medicine_and_health'), selected: false },
  { id: 'physics', title: $r('app.string.wikimedia_articletopics_topic_physics'), selected: false },
  { id: 'technology', title: $r('app.string.wikimedia_articletopics_topic_technology'), selected: false },
  { id: 'africa', title: $r('app.string.wikimedia_articletopics_topic_africa'), selected: false },
  { id: 'asia', title: $r('app.string.wikimedia_articletopics_topic_asia'), selected: false },
  { id: 'central-america', title: $r('app.string.wikimedia_articletopics_topic_central_america'), selected: false },
  { id: 'europe', title: $r('app.string.wikimedia_articletopics_topic_europe'), selected: false },
  { id: 'north-america', title: $r('app.string.wikimedia_articletopics_topic_north_america'), selected: false },
  { id: 'oceania', title: $r('app.string.wikimedia_articletopics_topic_oceania'), selected: false },
  { id: 'south-america', title: $r('app.string.wikimedia_articletopics_topic_south_america'), selected: false }
]
