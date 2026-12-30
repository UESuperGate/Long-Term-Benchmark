export interface WatchlistItem {
  language: string
  title: string
  user: string
  isAnon: boolean
  pageId: number
  revid: number
  timestamp: number
  parsedComment: string
  newlen: number
  oldlen: number
  logtype: string
  logdisplay: string
  changeType: string
}

export class WatchlistFilters {
  readonly defaults: string[] = ['pageEdits', 'pageCreations', 'loggedActions', 'allEdits', 'allChanges',
    'latestRevision', 'allEditors', 'allUsers']
  included: string[] = this.defaults.slice()
  excluded: string[] = []

  count(languages: string[]): number {
    const types = ['pageEdits', 'pageCreations', 'loggedActions', 'categoryChanges', 'wikidataEdits']
    const defaultTypes = types.slice(0, 3)
    const typeDiff = types.filter((code: string) => this.included.includes(code) !== defaultTypes.includes(code)).length
    const otherDefaults = this.defaults.slice(3)
    return languages.filter((code: string) => this.excluded.includes(code)).length + typeDiff +
      otherDefaults.filter((code: string) => !this.included.includes(code)).length
  }
}

export const watchlistFilters: WatchlistFilters = new WatchlistFilters()
