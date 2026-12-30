export interface WatchlistExpiryChoice {
  expiry: string
  title: ResourceStr
  icon?: Resource
}

export const WATCHLIST_EXPIRY_CHOICES: WatchlistExpiryChoice[] = [
  { expiry: 'never', title: $r('app.string.watchlist_expiry_dialog_permanent'), icon: $r('app.media.ic_star_24') },
  { expiry: '1 week', title: $r('app.string.watchlist_page_add_to_watchlist_snackbar_period_for_one_week'),
    icon: $r('app.media.ic_baseline_star_half_24') },
  { expiry: '1 month', title: $r('app.string.watchlist_page_add_to_watchlist_snackbar_period_for_one_month') },
  { expiry: '3 months', title: $r('app.string.watchlist_page_add_to_watchlist_snackbar_period_for_three_months') },
  { expiry: '6 months', title: $r('app.string.watchlist_page_add_to_watchlist_snackbar_period_for_six_months') }
]
