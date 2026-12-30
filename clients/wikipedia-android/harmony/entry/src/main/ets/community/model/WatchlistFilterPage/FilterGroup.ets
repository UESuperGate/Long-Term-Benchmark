export interface FilterOption {
  code: string
  title: Resource
}

export interface FilterGroup {
  title: Resource
  multiple: boolean
  options: FilterOption[]
}

export const groups: FilterGroup[] = [
  {
    title: $r('app.string.watchlist_filter_latest_revisions_header'),
    multiple: false,
    options: [
      { code: 'latestRevision', title: $r('app.string.watchlist_filter_latest_revisions_latest_revision') },
      { code: 'notLatestRevision', title: $r('app.string.watchlist_filter_latest_revisions_not_latest_revision') }
    ]
  },
  {
    title: $r('app.string.watchlist_filter_watchlist_activity_header'),
    multiple: false,
    options: [
      { code: 'allChanges', title: $r('app.string.watchlist_filter_all_text') },
      { code: 'unseenChanges', title: $r('app.string.watchlist_filter_watchlist_activity_unseen') },
      { code: 'seenChanges', title: $r('app.string.watchlist_filter_watchlist_activity_seen') }
    ]
  },
  {
    title: $r('app.string.watchlist_filter_automated_contributions_header'),
    multiple: false,
    options: [
      { code: 'allEditors', title: $r('app.string.watchlist_filter_all_text') },
      { code: 'bot', title: $r('app.string.watchlist_filter_automated_contributions_bot') },
      { code: 'human', title: $r('app.string.watchlist_filter_automated_contributions_human') }
    ]
  },
  {
    title: $r('app.string.watchlist_filter_significance_header'),
    multiple: false,
    options: [
      { code: 'allEdits', title: $r('app.string.watchlist_filter_all_text') },
      { code: 'minorEdits', title: $r('app.string.watchlist_filter_significance_minor') },
      { code: 'nonMinorEdits', title: $r('app.string.watchlist_filter_significance_edits') }
    ]
  },
  {
    title: $r('app.string.watchlist_filter_user_status_header'),
    multiple: false,
    options: [
      { code: 'allUsers', title: $r('app.string.watchlist_filter_all_text') },
      { code: 'unregistered', title: $r('app.string.watchlist_filter_user_status_unregistered') },
      { code: 'registered', title: $r('app.string.watchlist_filter_user_status_registered') }
    ]
  },
  {
    title: $r('app.string.watchlist_filter_type_of_change_header'),
    multiple: true,
    options: [
      { code: 'pageEdits', title: $r('app.string.watchlist_filter_type_of_change_page_edits') },
      { code: 'pageCreations', title: $r('app.string.watchlist_filter_type_of_change_page_creations') },
      { code: 'categoryChanges', title: $r('app.string.watchlist_filter_type_of_change_category_changes') },
      { code: 'wikidataEdits', title: $r('app.string.watchlist_filter_type_of_change_wikidata_edits') },
      { code: 'loggedActions', title: $r('app.string.watchlist_filter_type_of_change_logged_actions') }
    ]
  }
]
