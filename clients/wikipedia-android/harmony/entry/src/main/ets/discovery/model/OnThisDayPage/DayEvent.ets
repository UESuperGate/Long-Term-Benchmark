export interface DayArticle {
  title: string
  description?: string
  thumbnailUrl?: string
  saved?: boolean
}

export interface DayEvent {
  year: number
  text: string
  pages: DayArticle[]
}

export interface DayParams {
  age?: number
  year?: number
  wikiSite?: string
  invokeSource?: string
  errorType?: string
}
