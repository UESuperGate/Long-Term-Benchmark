import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'
import { PageReference } from '../ReferenceDialog/ReferenceModels'

export interface ArticleSection {
  heading: string
  html: string
  level?: number
}

export interface ArticleInput {
  historyEntry?: Object
  title?: string
  displayText?: string
  pageTitle?: string
  description?: string
  extract?: string
  thumbnail?: string
  imageUrl?: string
  languageCode?: string
  wikiSite?: string
  sections?: ArticleSection[]
  issues?: string[]
  url?: string
  action?: string
  source?: string | number
  reminder?: string
  error?: string
  saved?: boolean
  watched?: boolean
  mobileWeb?: boolean
  locked?: boolean
  anonymousLimit?: boolean
  visualEditor?: boolean
  coordinates?: string
  definitions?: string[]
  campaign?: string
  anonymousNotification?: boolean
  imageAction?: string
  highlightText?: string
  inNewTab?: boolean
  showSemanticSearchFeedback?: boolean
  semanticSearchId?: string
  revertQNumber?: string
  categories?: WikiPageTitle[]
  references?: PageReference[]
}

export function copyArticleInput(source: ArticleInput): ArticleInput {
  return {
    historyEntry: source.historyEntry, title: source.title, displayText: source.displayText,
    pageTitle: source.pageTitle, description: source.description, extract: source.extract,
    thumbnail: source.thumbnail, imageUrl: source.imageUrl, languageCode: source.languageCode,
    wikiSite: source.wikiSite, sections: source.sections, issues: source.issues, url: source.url,
    action: source.action, reminder: source.reminder, error: source.error, saved: source.saved,
    source: source.source,
    watched: source.watched, mobileWeb: source.mobileWeb, locked: source.locked,
    anonymousLimit: source.anonymousLimit, visualEditor: source.visualEditor,
    coordinates: source.coordinates, definitions: source.definitions, campaign: source.campaign,
    anonymousNotification: source.anonymousNotification, imageAction: source.imageAction,
    highlightText: source.highlightText, inNewTab: source.inNewTab,
    showSemanticSearchFeedback: source.showSemanticSearchFeedback,
    semanticSearchId: source.semanticSearchId, revertQNumber: source.revertQNumber,
    categories: source.categories, references: source.references
  }
}

export class ReaderAction {
  id: number
  label: Resource
  icon: Resource
  constructor(id: number, label: Resource, icon: Resource) {
    this.id = id
    this.label = label
    this.icon = icon
  }
}
