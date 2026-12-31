import { SubscribersListContent } from './SubscribersListPage'
import { SubscribersAddContent } from './SubscribersAddPage'
import { SubscribersPlanContent } from './SubscribersPlanPage'
import { SubscriberListItem } from './viewmodel/SubscribersListPageViewModel'
import { SubscribersDetailContent } from '../statistics/SubscribersDetailPage'
import { SubscribersCoordinator } from './coordinator/SubscribersCoordinator'
import { common } from '@kit.AbilityKit'

@Builder
export function SubscribersPageBuilder() { SubscribersPage() }

@ComponentV2
export struct SubscribersPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local coordinator: SubscribersCoordinator = new SubscribersCoordinator()

  aboutToAppear(): void {
    this.coordinator.bootstrap();
  }

  private back(): void {
    if (this.coordinator.screen !== 'list') {
      this.coordinator.back();
    } else {
      this.pathStack.pop();
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).onClick(() => this.back())
            .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
          if (this.coordinator.screen === 'list') { Text($r('app.string.subscribers')).fontSize(22).layoutWeight(1) }
          else if (this.coordinator.screen === 'add') { Text($r('app.string.subscribers_add_subscribers')).fontSize(22).layoutWeight(1) }
          else if (this.coordinator.screen === 'plan') { Text(this.coordinator.plan.title).fontSize(22).layoutWeight(1) }
          else { Text(this.coordinator.selected.displayName || this.coordinator.selected.emailAddress).fontSize(22).layoutWeight(1) }
          if (this.coordinator.screen === 'list') {
            Text('+').fontSize(28).onClick(() => { this.coordinator.addFailed = false; this.coordinator.screen = 'add' })
              .accessibilityText($r('app.string.subscribers_add_subscribers'))
              .accessibilityDescription($r('app.string.subscribers_add_subscribers'))
          }
        }.width('100%').justifyContent(FlexAlign.Start).height(64).padding({ left: 16, right: 16 })
        if (this.coordinator.addFailed) { Text($r('app.string.subscribers_add_failed')) }
        if (this.coordinator.deleteFailed) { Text($r('app.string.subscribers_delete_failed')) }
        if (this.coordinator.screen === 'list') {
          SubscribersListContent({
            items: this.coordinator.items,
            loadingState: this.coordinator.loadingState,
            refreshing: this.coordinator.refreshing,
            errorMessage: this.coordinator.errorMessage,
            onItem: (item: SubscriberListItem) => this.coordinator.selectItem(item),
            onSearch: (query: string) => this.coordinator.scheduleSearch(query),
            onFilter: (filter: string) => { this.coordinator.onFilter(filter); },
            onSort: (field: string, ascending: boolean) => { this.coordinator.onSort(field, ascending); },
            onRefresh: () => { this.coordinator.refresh(); },
            onFetchMore: () => { this.coordinator.fetchMore(); }
          })
        } else if (this.coordinator.screen === 'add') {
          SubscribersAddContent({
            showProgress: this.coordinator.addInProgress,
            onCancel: () => this.back(),
            onSubmit: (emails: string[]) => { this.coordinator.submitAdd(emails); }
          })
        } else if (this.coordinator.screen === 'detail') {
          SubscribersDetailContent({
            subscriber: this.coordinator.selected,
            onPlanClick: (index: number) => this.coordinator.openPlan(index),
            onEmailClick: (email: string) => {
              const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
              ctx.startAbility({ action: 'ohos.want.action.sendToData', uri: `mailto:${email}` });
            },
            onUrlClick: (url: string) => {
              if (url.length > 0) {
                const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
                ctx.startAbility({ action: 'ohos.want.action.viewData', uri: url });
              }
            },
            onDeleteClick: () => {
              AlertDialog.show({
                title: $r('app.string.subscribers_delete_confirmation_title'),
                message: $r('app.string.subscribers_delete_confirmation_message'),
                primaryButton: { value: $r('app.string.cancel'), action: () => {} },
                secondaryButton: {
                  value: $r('app.string.delete'),
                  action: () => {
                    this.coordinator.deleteSelected().then((ok: boolean) => {
                      if (ok) {
                        AlertDialog.show({ message: $r('app.string.subscribers_delete_success'), primaryButton: { value: $r('app.string.ok'), action: () => {} } });
                      }
                    });
                  }
                }
              });
            }
          })
        } else {
          SubscribersPlanContent({ plan: this.coordinator.plan })
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('sys.color.background_primary'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
      .onBackPressed(() => { if (this.coordinator.screen !== 'list') { this.back(); return true }; return false })
  }
}