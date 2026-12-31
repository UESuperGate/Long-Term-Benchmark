import {
  ActivityLogEvent,
  ActivityLogListPageViewModel,
  ActivityLogListParams,
  ActivityLogType
} from './viewmodel/ActivityLogListPageViewModel'
import { SiteRecord } from '../persistence/model/SiteRecord'
import { ActivityLogDetailData } from './viewmodel/ActivityLogDetailPageViewModel'
import { ActivityIdRouteParams } from '../navigation/CommonRouteParams'

@Builder
export function ActivityLogListPageBuilder() { ActivityLogListPage() }

@ComponentV2
export struct ActivityLogListPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: ActivityLogListPageViewModel = new ActivityLogListPageViewModel()
  @Local private userRefreshing: boolean = false

  private showDateRange(): void {
    CalendarPickerDialog.show({ selected: this.vm.startDate ?? new Date(), onAccept: (from: Date) => {
      CalendarPickerDialog.show({ selected: this.vm.endDate ?? new Date(), onAccept: (finish: Date) => {
        if (from.getTime() > finish.getTime() || finish.getTime() > Date.now()) return
        this.vm.startDate = from
        this.vm.endDate = finish
        this.vm.refresh()
      } })
    } })
  }

  private openDetail(event: ActivityLogEvent): void {
    const detailParams: ActivityLogDetailData = {
      activityId: event.id,
      isButtonVisible: event.rewindable,
      isRestoreHidden: event.restoreHidden,
      rewindId: event.rewindId,
      site: this.routeSite
    };
    this.pathStack.pushPathByName('ActivityLogDetailPage', detailParams)
  }

  private routeSite: SiteRecord | undefined = undefined

  @Builder
  private eventRow(event: ActivityLogEvent) {
    Row() {
      Image(event.icon).width(40).height(40).margin(16)
      Column() {
        Text(event.description).fontSize(16).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
        Row() {
          Text(event.title).fontSize(12).maxLines(1)
          if (event.actorMetadata.length > 0) {
            Text($r('app.string.activity_log_metadata_separator')).fontSize(12).margin({ left: 4, right: 4 })
            Text(event.actorMetadata).fontSize(12).maxLines(1).layoutWeight(1)
          }
        }.width('100%')
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).onClick(() => this.openDetail(event))
      if (event.rewindable && event.restoreHidden) {
        Image($r('app.media.ic_ellipsis_vertical_white_24dp')).width(24).height(24).margin(16)
          .accessibilityText($r('app.string.activity_log_button')).accessibilityDescription($r('app.string.activity_log_button'))
          .bindMenu([{ value: $r('app.string.activity_log_item_menu_download_backup_label'), action: () => {
            const backupParams: ActivityIdRouteParams = { activityId: event.id };
            this.pathStack.pushPathByName('BackupDownloadPage', backupParams)
          } }])
      } else if (event.rewindable) {
        Image($r('app.media.ic_ellipsis_vertical_white_24dp')).width(24).height(24).margin(16)
          .accessibilityText($r('app.string.activity_log_button')).accessibilityDescription($r('app.string.activity_log_button'))
          .bindMenu([
            { value: $r('app.string.activity_log_item_menu_restore_label'), action: () => {
              const restoreParams: ActivityIdRouteParams = { activityId: event.id };
              this.pathStack.pushPathByName('RestorePage', restoreParams)
            } },
            { value: $r('app.string.activity_log_item_menu_download_backup_label'), action: () => {
              const backupParams: ActivityIdRouteParams = { activityId: event.id };
            this.pathStack.pushPathByName('BackupDownloadPage', backupParams)
            } }
          ])
      }
    }.width('100%')
  }

  @Builder
  private typeFilter() {
    Column() {
      Row() {
        Image($r('app.media.ic_close_white_24dp')).width(24).height(24).onClick(() => { this.vm.filterOpen = false })
        Text($r('app.string.activity_log_activity_type_filter_header')).fontSize(20).layoutWeight(1).margin({ left: 16 })
        Text($r('app.string.activity_log_activity_type_filter_clear')).onClick(() => { this.vm.draftTypes = [] })
        Text($r('app.string.activity_log_activity_type_filter_apply')).margin({ left: 16 }).onClick(() => this.vm.applyTypes())
      }.width('100%').height(56).padding({ left: 16, right: 16 })
      if (this.vm.filterStatus === 'loading') {
        LoadingProgress().width(32).height(32).margin({ top: 40 })
      } else if (this.vm.filterStatus === 'error') {
        Column() {
          Text($r('app.string.activity_log_activity_type_error_title'))
          Text($r('app.string.activity_log_activity_type_error_subtitle'))
          Button($r('app.string.retry')).onClick(() => this.vm.retryFilter())
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.vm.types.length === 0) {
        Column() {
          Text($r('app.string.activity_log_activity_type_empty_title'))
          Text($r('app.string.activity_log_activity_type_empty_subtitle'))
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List() {
          ForEach(this.vm.types, (item: ActivityLogType) => {
            ListItem() {
              Row() {
                Text(item.label).layoutWeight(1)
                Text(`${item.count}`).margin({ right: 12 })
                Checkbox({ name: item.id }).select(this.vm.draftTypes.includes(item.id))
                  .onChange(() => this.vm.toggleType(item.id))
              }.width('100%').padding({ top: 12, bottom: 12 })
            }
          }, (item: ActivityLogType) => `${item.id}:${item.label}:${item.count}:${this.vm.draftTypes.includes(item.id)}`)
        }.width('100%').layoutWeight(1).padding({ left: 24, right: 24 })
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.white'))
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Row() {
            Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
              .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back')).onClick(() => this.pathStack.pop())
            Text(this.vm.rewindableOnly ? $r('app.string.backup') : $r('app.string.activity_log'))
              .fontSize(20).margin({ left: 16 }).layoutWeight(1)
          }.width('100%').height(56).padding({ left: 16, right: 16 })
          if (this.vm.status !== 'fetching' || this.vm.events.length > 0) {
            Row() {
              Image($r('app.media.ic_filter_list_white_24dp')).width(24).height(24).margin({ left: 24, right: 16 })
              Text(this.vm.startDate !== null && this.vm.endDate !== null ?
                `${this.vm.startDate.toLocaleDateString()} – ${this.vm.endDate.toLocaleDateString()}` :
                $r('app.string.activity_log_date_range_filter_label'))
                .padding(8).onClick(() => this.showDateRange())
              if (this.vm.startDate !== null) { Text('×').padding(8).onClick(() => this.vm.clearDates()) }
              if (!this.vm.rewindableOnly) {
                Text($r('app.string.activity_log_activity_type_filter_label')).padding(8).onClick(() => this.vm.openFilter())
                if (this.vm.selectedTypes.length > 0) { Text('×').padding(8).onClick(() => this.vm.clearTypes()) }
              }
            }.width('100%').padding({ top: 8, bottom: 8 })
            Divider()
          }
          if (this.vm.status === 'fetching' && this.vm.events.length === 0) {
            Column() { LoadingProgress().width(32).height(32) }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else if (this.vm.events.length === 0) {
            Column() {
              Text(this.vm.hasFilter() ? $r('app.string.activity_log_active_filter_empty_title') : $r('app.string.activity_log_empty_title')).fontSize(18)
              Text(this.vm.hasFilter() ? $r('app.string.activity_log_active_filter_empty_subtitle') : $r('app.string.activity_log_empty_subtitle'))
                .fontSize(14).margin({ top: 8 })
              if (this.vm.status === 'error') { Button($r('app.string.retry')).onClick(() => this.vm.retry()) }
            }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).padding(24)
          } else {
            Refresh({ refreshing: this.vm.status === 'fetching' }) {
              List() {
                ForEach(this.vm.events, (event: ActivityLogEvent) => {
                  ListItemGroup({ header: event.showDateHeader ? this.dateHeader(event.date) : () => {} }) {
                    ListItem() { this.eventRow(event) }
                  }
                }, (event: ActivityLogEvent) => `${event.id}:${event.date}:${event.title}:${event.description}:${event.actorMetadata}:${event.rewindable}`)
                if (this.vm.status === 'loadingMore') { ListItem() { LoadingProgress().width(32).height(32) } }
              }.width('100%').height('100%').onReachEnd(() => this.vm.loadMore())
            }.layoutWeight(1).onStateChange((state: RefreshStatus) => {
              if (state === RefreshStatus.Drag || state === RefreshStatus.OverDrag) this.userRefreshing = true
              if (state === RefreshStatus.Inactive) this.userRefreshing = false
            }).onRefreshing(() => {
              if (this.userRefreshing) { this.userRefreshing = false; this.vm.refresh() }
            })
          }
        }.width('100%').height('100%')
        if (this.vm.filterOpen) { this.typeFilter() }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as ActivityLogListParams | undefined
      this.routeSite = params?.site
      this.vm.start(params).then(() => {})
    }).onDisAppear(() => {
      this.vm.onDisappear().then(() => {})
    }).onBackPressed(() => {
      if (this.vm.filterOpen) { this.vm.filterOpen = false; return true }
      return false
    })
  }

  @Builder
  private dateHeader(date: string) {
    Text(date).fontSize(14).width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }
}
