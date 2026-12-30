import { PersonalizationArticle, PersonalizationLoadState, PersonalizationPreview,
  PersonalizationStep, PersonalizationTopic, HomePreferenceType, PERSONALIZATION_TOPICS } from
  '../model/PersonalizationPage/PersonalizationModels'

@ObservedV2
export class PersonalizationPageViewModel {
  @Trace showInterestsOnly: boolean = false
  @Trace pageIndex: number = 0
  @Trace topics: PersonalizationTopic[] = PERSONALIZATION_TOPICS.map((topic: PersonalizationTopic): PersonalizationTopic => ({
    id: topic.id, title: topic.title, selected: topic.selected
  }))
  // TODO(data-layer) Replace source preview fixtures with InterestSelectionRepository.loadInitialArticles.
  @Trace articles: PersonalizationArticle[] = [
    { id: 'Psychology of art', page: { wikiSite: 'en', text: 'Psychology of art',
      description: 'Study of mental functions and behaviors' }, selected: false },
    { id: 'Industrial design', page: { wikiSite: 'en', text: 'Industrial design',
      description: 'Process of design applied to physical products' }, selected: false },
    { id: 'Dufourspitze', page: { wikiSite: 'en', text: 'Dufourspitze',
      description: 'Highest mountain in Switzerland' }, selected: false },
    { id: 'Octagon house', page: { wikiSite: 'en', text: 'Octagon house',
      description: 'North American house style briefly popular in the 1850s' }, selected: false }
  ]
  @Trace articleStatus: PersonalizationLoadState = 'success'
  @Trace communityStatus: PersonalizationLoadState = 'success'
  @Trace personalizedStatus: PersonalizationLoadState = 'empty'
  @Trace selectedType: HomePreferenceType = 'COMMUNITY'
  @Trace interestsUpdated: boolean = false
  @Trace errorMessage: string = ''

  // TODO(data-layer) Replace source preview fixtures with HomePreferenceRepository previews.
  @Trace communityPreview: PersonalizationPreview[] = [
    { id: 'winter-paralympics', title: 'Winter Paralympics',
      description: '2026 Winter Olympics Multi-sport event in Italy', tag: 'In the news',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/en/thumb/8/80/Wikipedia-logo-v2.svg/120px-Wikipedia-logo-v2.svg.png' },
    { id: 'rosa-parks', title: 'Rosa Parks',
      description: 'American civil rights activist (1913–2005)', tag: 'Featured article',
      imageUrl: 'https://upload.wikimedia.org/wikipedia/en/thumb/8/80/Wikipedia-logo-v2.svg/120px-Wikipedia-logo-v2.svg.png' }
  ]
  @Trace personalizedPreview: PersonalizationPreview[] = []

  init(showInterestsOnly: boolean): void {
    this.showInterestsOnly = showInterestsOnly
    this.pageIndex = 0
    // TODO(data-layer) Restore selected topics, articles, and home preference from persistence.
  }

  currentStep(): PersonalizationStep {
    if (this.showInterestsOnly) return 'INTERESTS'
    if (this.pageIndex === 0) return 'CURIOSITY'
    if (this.pageIndex === 1) return 'INTERESTS'
    return 'HOME_PREFERENCE'
  }

  pageCount(): number {
    return this.showInterestsOnly ? 1 : 3
  }

  advance(): boolean {
    if (this.pageIndex < this.pageCount() - 1) {
      this.pageIndex += 1
      return false
    }
    return true
  }

  selectedCount(): number {
    return this.topics.filter((topic: PersonalizationTopic) => topic.selected).length +
      this.articles.filter((article: PersonalizationArticle) => article.selected).length
  }

  toggleTopic(id: string): void {
    this.topics = this.topics.map((topic: PersonalizationTopic) => topic.id === id ?
      { id: topic.id, title: topic.title, selected: !topic.selected } : topic)
    this.interestsUpdated = true
    this.refreshPersonalizedPreview()
    // TODO(data-layer) Persist the topic selection, clear the For You cache, and load articles for the last topic.
  }

  toggleArticle(id: string): void {
    this.articles = this.articles.map((article: PersonalizationArticle) => article.id === id ?
      { id: article.id, page: article.page, selected: !article.selected } : article)
    this.interestsUpdated = true
    this.refreshPersonalizedPreview()
    // TODO(data-layer) Persist the article selection and clear the For You cache.
  }

  addFromSearch(title: string): void {
    if (!title) return
    this.articles = [{ id: title, page: { wikiSite: 'en', text: title }, selected: true },
      ...this.articles.filter((article: PersonalizationArticle) => article.id !== title)]
    this.interestsUpdated = true
    this.refreshPersonalizedPreview()
    // TODO(data-layer) Save the returned PageTitle to the interest repository.
  }

  deselectAll(): void {
    this.topics = this.topics.map((topic: PersonalizationTopic): PersonalizationTopic => ({
      id: topic.id, title: topic.title, selected: false
    }))
    this.articles = this.articles.map((article: PersonalizationArticle): PersonalizationArticle => ({
      id: article.id, page: article.page, selected: false
    }))
    this.interestsUpdated = true
    this.refreshPersonalizedPreview()
    // TODO(data-layer) Delete persisted topics and articles.
  }

  selectPreference(type: HomePreferenceType): void {
    if (type === 'PERSONALIZED' && this.personalizedStatus === 'empty') return
    this.selectedType = type
    // TODO(data-layer) Persist Prefs.homePreferenceSelection.
  }

  retryArticles(): void {
    this.errorMessage = ''
    this.articleStatus = 'success'
    // TODO(data-layer) Reload articles from the selected topic.
  }

  retryPreview(type: HomePreferenceType): void {
    this.errorMessage = ''
    if (type === 'COMMUNITY') this.communityStatus = 'success'
    else this.personalizedStatus = this.personalizedPreview.length ? 'success' : 'empty'
    // TODO(data-layer) Reload the respective HomePreferenceRepository preview.
  }

  private refreshPersonalizedPreview(): void {
    const chosen: PersonalizationArticle[] = this.articles.filter((article: PersonalizationArticle) => article.selected)
    this.personalizedPreview = chosen.map((article: PersonalizationArticle): PersonalizationPreview => ({
      id: article.id, title: article.page.text, description: article.page.description ?? '',
      tag: '', imageUrl: article.page.thumbUrl ?? ''
    }))
    this.personalizedStatus = this.personalizedPreview.length ? 'success' : 'empty'
    if (this.personalizedStatus === 'empty') this.selectedType = 'COMMUNITY'
  }
}
