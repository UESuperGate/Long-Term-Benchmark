export interface PlaceLocation { lat: number; lon: number }
export interface PlacesLocation {
  latitude: number
  longitude: number
}

export interface PlacesArticle {
  pageId: number
  title: string
  description: string
  displayText: string
  thumbnailUrl?: string
  latitude: number
  longitude: number
  distanceText?: string
  wikiSite: string
}

export interface PlacesArgs {
  title?: string
  location?: PlacesLocation
  languageCode?: string
  tabCount?: number
  pages?: PlacesArticle[]
}

export interface PlacesSearchResult {
  extraReturnLinkTitle?: string
  extraLocation?: PlaceLocation
}

export interface PlacesFilterResult {
  langChanged: boolean
  languageCode: string
}
