import { WikiPageTitle } from '../ArticleCard/ArticleCardModels'
export class DidYouKnowItem {
  html: string = ''
  text: string = ''
}

export interface DidYouKnowPageSummary {
  title: WikiPageTitle
  extract?: string
  thumbnail?: string
}
