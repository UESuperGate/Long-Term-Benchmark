import { SubscribersListNavParams } from '../navigation/CommonRouteParams';
import { SubscriberListItem, SubscribersListPageViewModel } from './viewmodel/SubscribersListPageViewModel'

@Builder
export function SubscribersListPageBuilder() { SubscribersListPage() }

// The Activity owns the app bar. This component can be embedded by SubscribersPage.
@ComponentV2
export struct SubscribersListContent {
  @Param items: SubscriberListItem[] = []
  @Param loadingState: string = 'empty'
  @Param refreshing: boolean = false
  @Param errorMessage: string = ''
  @Event onItem: (item: SubscriberListItem) => void = () => {}
  @Event onSearch: (query: string) => void = () => {}
  @Event onFilter: (filter: string) => void = () => {}
  @Event onSort: (field: string, ascending: boolean) => void = () => {}
  @Event onRefresh: () => void = () => {}
  @Event onFetchMore: () => void = () => {}
  @Local private vm: SubscribersListPageViewModel = new SubscribersListPageViewModel()
  private userPull: boolean = false

  @Builder
  private filterMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.subscribers_filter_email_subscription') })
        .onClick(() => { this.vm.filter = this.vm.filter === 'email' ? '' : 'email'; this.onFilter(this.vm.filter) })
      MenuItem({ content: $r('app.string.subscribers_filter_reader_subscription') })
        .onClick(() => { this.vm.filter = this.vm.filter === 'reader' ? '' : 'reader'; this.onFilter(this.vm.filter) })
    }
  }

  @Builder
  private sortMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.subscribers_sort_date') })
        .onClick(() => { this.vm.sort = 'date'; this.onSort(this.vm.sort, this.vm.ascending) })
      MenuItem({ content: $r('app.string.subscribers_sort_name') })
        .onClick(() => { this.vm.sort = 'name'; this.onSort(this.vm.sort, this.vm.ascending) })
      MenuItem({ content: $r('app.string.ascending') })
        .onClick(() => { this.vm.ascending = true; this.onSort(this.vm.sort, true) })
      MenuItem({ content: $r('app.string.descending') })
        .onClick(() => { this.vm.ascending = false; this.onSort(this.vm.sort, false) })
    }
  }

  @Builder
  private subscriberRow(item: SubscriberListItem) {
    Row() {
      if (item.avatar.length > 0) {
        Image(item.avatar).width(40).height(40).borderRadius(20).objectFit(ImageFit.Cover)
      } else {
        Image($r('app.media.ic_user_placeholder_primary_24')).width(40).height(40).borderRadius(20)
      }
      Column() {
        Text(item.name.length > 0 ? item.name : item.email).fontSize(16).fontWeight(FontWeight.Bold)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Row() {
          Text(item.status).fontSize(14).layoutWeight(0.6).maxLines(2)
          Text(item.dateSubscribed).fontSize(12).layoutWeight(0.4).textAlign(TextAlign.End).maxLines(1)
        }.width('100%')
      }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 16 })
    }.width('100%').padding(16).borderRadius(4).backgroundColor($r('app.color.white'))
      .onClick(() => this.onItem(item))
  }

  build() {
    Refresh({ refreshing: this.refreshing }) {
    Column() {
      Row({ space: 8 }) {
        TextInput({ placeholder: $r('app.string.search'), text: this.vm.query })
          .layoutWeight(1).onChange((query: string) => { this.vm.query = query; this.onSearch(query) })
        Image($r('app.media.ic_filter_list_white_24dp')).width(48).height(48).padding(12)
          .accessibilityText($r('app.string.filter')).accessibilityDescription($r('app.string.filter')).bindMenu(this.filterMenu)
        Image($r('app.media.ic_sort_24dp')).width(48).height(48).padding(12)
          .accessibilityText($r('app.string.sort_by')).accessibilityDescription($r('app.string.sort_by')).bindMenu(this.sortMenu)
      }.width('100%').margin({ bottom: 16 })
      if (this.loadingState === 'loading') {
        Column() { LoadingProgress().width(48).height(48) }
          .layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
      } else if (this.loadingState === 'offline' || this.loadingState === 'error') {
        Column() {
          if (this.loadingState === 'offline') {
            Text($r('app.string.no_network_title')).fontSize(20).textAlign(TextAlign.Center)
          } else {
            Text($r('app.string.subscribers_error_title')).fontSize(20).textAlign(TextAlign.Center)
            if (this.errorMessage.length > 0) { Text(this.errorMessage).fontSize(16).margin({ top: 8 }) }
            else { Text($r('app.string.error_generic_network')).fontSize(16).margin({ top: 8 }) }
          }
        }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
      } else if (this.vm.visible(this.items).length === 0) {
        Column() {
          if (this.vm.query.length > 0 || this.loadingState === 'emptySearch') {
            Image($r('app.media.img_illustration_empty_results_216dp')).width(216).height(216)
            Text($r('app.string.subscribers_empty_search')).fontSize(20).textAlign(TextAlign.Center)
          } else {
            Image($r('app.media.img_jetpack_empty_state')).width(216).height(216)
            Text($r('app.string.subscribers_empty')).fontSize(20).textAlign(TextAlign.Center)
          }
        }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
      } else {
        List({ space: 4 }) {
          ForEach(this.vm.visible(this.items), (item: SubscriberListItem) => {
            ListItem() { this.subscriberRow(item) }
          }, (item: SubscriberListItem) => `${item.userId}:${item.name}:${item.email}:${item.avatar}:${item.status}:${item.dateSubscribed}`)
          if (this.loadingState === 'loadingMore') {
            ListItem() { LoadingProgress().width(48).height(48) }
          }
        }.layoutWeight(1).width('100%').onReachEnd(() => this.onFetchMore())
      }
    }.width('100%').height('100%').padding(16).alignItems(HorizontalAlign.Start)
    }.onStateChange((status: RefreshStatus) => {
      if (status === RefreshStatus.Drag || status === RefreshStatus.OverDrag) { this.userPull = true }
      if (status === RefreshStatus.Inactive || status === RefreshStatus.Done) { this.userPull = false }
    }).onRefreshing(() => {
      if (this.userPull) { this.userPull = false; this.onRefresh() }
    })
  }
}

@ComponentV2
export struct SubscribersListPage {
  private pathStack: NavPathStack = new NavPathStack()
  // TODO(data-layer): provide subscriber list and loading state from the site repository.
  build() {
    NavDestination() {
      SubscribersListContent({ onItem: (item: SubscriberListItem) => {
        const nav: SubscribersListNavParams = { userId: item.userId };
        this.pathStack.pushPathByName('SubscribersDetailPage', nav);
      } })
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
