export class SubscriberListItem {
  userId: number = 0
  subscriptionId: number = 0
  name: string = ''
  email: string = ''
  avatar: string = ''
  status: string = ''
  dateSubscribed: string = ''
  dateSubscribedRaw: string = ''
  subscriptionType: string = ''
  raw?: Record<string, Object>
}

@ObservedV2
export class SubscribersListPageViewModel {
  @Trace query: string = ''
  @Trace filter: string = ''
  @Trace sort: string = ''
  @Trace ascending: boolean = false

  visible(items: SubscriberListItem[]): SubscriberListItem[] {
    const query = this.query.trim().toLowerCase()
    const result = items.filter((item: SubscriberListItem) =>
      (this.filter.length === 0 || item.subscriptionType === this.filter) &&
      (query.length === 0 || item.name.toLowerCase().includes(query) || item.email.toLowerCase().includes(query)))
    if (this.sort.length > 0) {
      result.sort((a: SubscriberListItem, b: SubscriberListItem) => {
        const left = this.sort === 'name' ? (a.name || a.email) : (a.dateSubscribedRaw || a.dateSubscribed)
        const right = this.sort === 'name' ? (b.name || b.email) : (b.dateSubscribedRaw || b.dateSubscribed)
        const comparison = left.localeCompare(right)
        return this.ascending ? comparison : -comparison
      })
    }
    return result
  }
}
