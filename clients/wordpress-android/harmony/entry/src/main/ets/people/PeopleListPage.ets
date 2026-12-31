import { PeopleListPerson } from './model/PeopleListPage/PeopleListPerson'
import { PeopleListPageViewModel } from './viewmodel/PeopleListPageViewModel'
import { ActionableEmptyView } from '../siteSettings/components/SiteSettingsTagListPage/ActionableEmptyView'

// PeopleManagementShell supplies the current site's users and fetch callbacks.
@ComponentV2
export struct PeopleListPage {
  @Event onNavigate: (name: string) => void = () => {}
  @Event onBack: () => void = () => {}
  @Event onPersonSelected: (person: PeopleListPerson) => void = () => {}
  @Event onFetch: (loadMore: boolean) => void = () => {}
  @Param people: PeopleListPerson[] = []
  @Param state: string = 'loading' // loading, content, empty, offline, error
  @Param loadingMore: boolean = false
  @Param canLoadMore: boolean = false
  private vm: PeopleListPageViewModel = new PeopleListPageViewModel()

  aboutToAppear(): void {
    // TODO(data-layer): host fetches TEAM users for the active site.
    this.onFetch(false)
  }

  private select(person: PeopleListPerson): void {
    this.onPersonSelected(person)
    this.onNavigate('PersonDetailPage')
  }

  @Builder private emptyState() {
    Column({ space: 12 }) {
      if (this.state === 'offline') {
        ActionableEmptyView({ title: $r('app.string.no_network_title'), subtitle: $r('app.string.no_network_message'),
          button: $r('app.string.retry'), onAction: () => this.onFetch(false) })
      } else if (this.state === 'error') {
        ActionableEmptyView({ title: $r('app.string.error_fetch_users_list'),
          button: $r('app.string.retry'), onAction: () => this.onFetch(false) })
      } else {
        ActionableEmptyView({ title: $r('app.string.people_empty_list_filtered_users'),
          subtitle: $r('app.string.people_empty_list_filtered_users_subtitle'),
          button: $r('app.string.people_empty_list_filtered_users_button'),
          onAction: () => this.onNavigate('PeopleInvitePage') })
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding(24)
  }

  build() {
    Column() {
      Row() {
        Text('‹').fontSize(28).onClick(() => this.onBack())
          .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
        Text($r('app.string.users')).fontSize(20).layoutWeight(1).margin({ left: 16 })
        Text('+').fontSize(28).onClick(() => this.onNavigate('PeopleInvitePage'))
          .accessibilityText($r('app.string.button_invite')).accessibilityDescription($r('app.string.button_invite'))
      }.width('100%').height(56).padding({ left: 16, right: 16 })
      if (this.people.length > 0) {
        List() {
          ForEach(this.people, (person: PeopleListPerson) => {
            ListItem() {
              Row() {
                if (person.avatarUrl) {
                  Image(person.avatarUrl).width(40).height(40).borderRadius(20)
                } else {
                  Circle().width(40).height(40).fill($r('app.color.start_window_background'))
                }
                Column() {
                  Row() {
                    Text(person.displayName).fontSize(16).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                    if (person.role) { Text(person.role).fontSize(12).maxLines(1).margin({ left: 16 }) }
                  }.width('100%')
                  if (person.username) { Text('@' + person.username).fontSize(14).maxLines(1).opacity(0.6) }
                  if (person.subscribedText) { Text(person.subscribedText).fontSize(12).margin({ top: 4, bottom: 16 }) }
                }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 16 })
              }.width('100%').constraintSize({ minHeight: 72 }).padding({ left: 24, right: 24 })
                .onClick(() => this.select(person))
            }
          }, (person: PeopleListPerson) => this.vm.key(person))
          if (this.loadingMore) { ListItem() { LoadingProgress().width(32).height(32) }.width('100%') }
        }.layoutWeight(1).width('100%')
          .onReachEnd(() => { if (this.canLoadMore && !this.loadingMore) this.onFetch(true) })
      } else if (this.state === 'loading') {
        Column() { LoadingProgress().width(32).height(32) }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
      } else {
        Column() { this.emptyState() }.layoutWeight(1).width('100%')
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
  }
}
