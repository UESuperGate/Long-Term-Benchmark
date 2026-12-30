import { ElementMapBottomSheetScaffold } from '../components/MapBottomSheetScaffold/MapBottomSheetScaffold'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementLocationPin } from '../components/LocationPin/LocationPin'
import { ElementLocationFloatingActionButton } from '../components/LocationFloatingActionButton/LocationFloatingActionButton'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { elementTheme } from '../components/ElementTheme'
import { LocationShare, ShowLocationPageParams } from './model/ShowLocationPage/LocationShare'
import { ShowLocationPageViewModel } from './viewmodel/ShowLocationPageViewModel'
import { ElementLocationConstraintsDialog } from './components/LocationConstraintsDialog/LocationConstraintsDialog'

@Builder
export function ShowLocationPageBuilder() { ShowLocationPage() }

@ComponentV2
export struct ShowLocationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ShowLocationPageViewModel = new ShowLocationPageViewModel()

  aboutToDisappear(): void { this.vm.dispose() }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }
  @Builder
  private topBar() {
    ElementTopAppBar({ titleStr: this.str($r('app.string.screen_view_location_title')),
      navigationIcon: () => { this.backButton() } })
  }
  @Builder
  private mapContent() {
    Stack({ alignContent: Alignment.Center }) {
      // TODO(data-layer): MapLibre map tiles, camera, focused coordinate and live markers.
      Row().width('100%').height('100%').backgroundColor($r('app.color.compound_bg_subtle_secondary'))
        .hitTestBehavior(HitTestMode.None)
      if (this.vm.focused) {
        ElementLocationPin({ variant: this.vm.focused.assetType === 'pin' ? 'PinnedLocation' : 'UserLocation' })
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Move) { this.vm.trackMyLocation = false }
      })
  }
  @Builder
  private mapOverlay() {
    Column() {
      Row() {
        Blank().layoutWeight(1)
        ElementLocationFloatingActionButton({ isMapCenteredOnUser: this.vm.trackMyLocation,
          uiOnClick: () => this.vm.centerOnMe() })
      }.width('100%').padding(16)
      Blank().layoutWeight(1)
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
  }
  @Builder
  private iconButton(icon: Resource, label: Resource, action: () => void) {
    Button({ type: ButtonType.Normal }) {
      Image(icon).width(24).height(24).supportSvg2(true)
    }.width(48).height(48).backgroundColor(Color.Transparent)
      .accessibilityDescription(this.str(label)).onClick(action)
  }
  @Builder
  private shareRow(share: LocationShare) {
    Row({ space: 16 }) {
      ElementAvatar({ avatarData: { id: share.userId, name: share.displayName,
        url: share.avatarUrl, size: 40 } })
      Column({ space: 2 }) {
        Text(share.displayName).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary')).maxLines(1)
        Row({ space: 4 }) {
          Image(share.isLive ? $r('app.media.ic_compound_location_pin_solid') :
            share.assetType === 'pin' ? $r('app.media.ic_compound_location_navigator') :
              $r('app.media.ic_compound_location_navigator_centred')).width(16).height(16)
          Text(share.isLive ? this.str($r('app.string.screen_room_live_location_banner')) :
            (share.formattedTimestamp ?? '')).fontSize(12)
            .fontColor(share.isLive ? $r('app.color.compound_text_primary') :
              $r('app.color.compound_text_secondary')).maxLines(1)
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        .onClick(() => this.vm.focus(share))
      if (share.isLive && share.isOwnUser) {
        this.iconButton($r('app.media.ic_compound_stop'), $r('app.string.action_stop'),
          () => this.vm.stop(share))
      }
      this.iconButton($r('app.media.ic_compound_share_android'), $r('app.string.action_share'),
        () => this.vm.share(share))
    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }
  @Builder
  private sheetContent() {
    Column() {
      if (!this.vm.isSheetDraggable()) { Blank().height(20) }
      if (this.vm.shares.length === 0) {
        Text($r('app.string.screen_live_location_sheet_nobody_sharing'))
          .fontSize(16).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
          .fontColor($r('app.color.compound_text_primary'))
          .width('100%').padding(16)
      } else {
        Text($r('app.string.screen_static_location_sheet_title'))
          .fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        List() {
          ForEach(this.vm.shares, (share: LocationShare) => {
            ListItem() { this.shareRow(share) }
          }, (share: LocationShare) => [share.userId, share.displayName, share.avatarUrl ?? '',
            share.formattedTimestamp ?? '', String(share.latitude), String(share.longitude),
            String(share.isLive), share.assetType ?? '', String(share.isOwnUser)].join(':'))
        }.width('100%')
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
  @Builder
  private dragHandle() {
    Row().width(32).height(4).borderRadius(2)
      .backgroundColor($r('app.color.compound_icon_secondary')).margin({ top: 12, bottom: 12 })
  }
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementMapBottomSheetScaffold({
          sheetSwipeEnabled: this.vm.isSheetDraggable(),
          topBar: () => { this.topBar() },
          sheetDragHandle: () => { if (this.vm.isSheetDraggable()) { this.dragHandle() } },
          sheetContent: () => { this.sheetContent() },
          mapContent: () => { this.mapContent() },
          overlayContent: () => { this.mapOverlay() }
        })
        if (this.vm.showConstraints) {
          ElementLocationConstraintsDialog({ state: this.vm.constraint, appName: this.vm.appName,
            onRequestPermissions: () => { void this.vm.resolveConstraint('request') },
            onOpenAppSettings: () => { void this.vm.resolveConstraint('appSettings') },
            onOpenLocationSettings: () => { void this.vm.resolveConstraint('locationSettings') },
            onDismiss: () => { this.vm.showConstraints = false } })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as ShowLocationPageParams)
      })
      .onBackPressed(() => {
        if (this.vm.showConstraints) this.vm.showConstraints = false
        else this.pathStack.pop()
        return true
      })
  }
}
