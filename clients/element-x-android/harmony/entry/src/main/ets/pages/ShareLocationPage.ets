import { ElementMapBottomSheetScaffold } from '../components/MapBottomSheetScaffold/MapBottomSheetScaffold'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementLocationPin } from '../components/LocationPin/LocationPin'
import { ElementLocationFloatingActionButton } from '../components/LocationFloatingActionButton/LocationFloatingActionButton'
import { ElementUserLocationPuck } from '../components/UserLocationPuck/UserLocationPuck'
import { Location } from '../components/UserLocationPuck/UserLocationPuckModels'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementButton } from '../components/Button/Button'
import { tintFilter } from '../components/IconTint'
import { ShareLocationPageViewModel, ShareLocationParams } from './viewmodel/ShareLocationPageViewModel'
import { elementTheme } from '../components/ElementTheme'
import { ElementLocationConstraintsDialog } from './components/LocationConstraintsDialog/LocationConstraintsDialog'

@Builder
export function ShareLocationPageBuilder() { ShareLocationPage() }

@ComponentV2
export struct ShareLocationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ShareLocationPageViewModel = new ShareLocationPageViewModel()

  @Monitor('vm.liveStarted')
  onLiveStarted(): void { if (this.vm.liveStarted) this.pathStack.pop() }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private durationLabel(index: number): string {
    const minutes = index === 0
    const value = index === 0 ? 15 : index === 1 ? 1 : 8
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      (minutes ? $r('app.string.m3c_time_picker_minute_suffix') : $r('app.string.m3c_time_picker_hour_24h_suffix')).id,
      value) ?? ''
  }

  private sharePinned(isPinned: boolean): void {
    void this.vm.shareStaticLocation(isPinned).then((sent: boolean) => {
      if (sent) this.pathStack.pop()
    })
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }

  @Builder
  private topBar() {
    ElementTopAppBar({ titleStr: this.str($r('app.string.screen_share_location_title')),
      navigationIcon: (): void => this.backButton() })
  }

  @Builder
  private mapContent() {
    Stack({ alignContent: Alignment.TopStart }) {
      // TODO(data-layer): Render MapLibre tiles using the configured map tiler and camera target.
      Row().width('100%').height('100%').backgroundColor($r('app.color.compound_bg_subtle_secondary'))
        .hitTestBehavior(HitTestMode.None)
      if (this.vm.userLocation) {
      ElementUserLocationPuck({ location: this.vm.userLocation ? {
        lat: this.vm.userLocation.latitude, lon: this.vm.userLocation.longitude
      } as Location : undefined })
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
      .onTouch((event: TouchEvent) => { if (event.type === TouchType.Move) this.vm.stopTracking() })
  }

  @Builder
  private mapOverlay() {
    Column() {
      Row() {
        Blank().layoutWeight(1)
        ElementLocationFloatingActionButton({ isMapCenteredOnUser: this.vm.trackUserLocation,
          uiOnClick: () => this.vm.startTracking() })
      }.width('100%').padding(16)
      Blank().layoutWeight(1)
      Row() { ElementLocationPin({ variant: this.vm.trackUserLocation ? 'UserLocation' : 'PinnedLocation' }) }
        .width('100%').justifyContent(FlexAlign.Center).padding({ bottom: 140 })
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  private sheetAction(label: Resource, icon: Resource, onClick: () => void) {
    Row({ space: 16 }) {
      Image(icon).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      Text(label).fontSize(16).fontColor($r('app.color.compound_text_primary'))
    }.width('100%').height(56).padding({ left: 24, right: 24 }).onClick(onClick)
  }

  @Builder
  private sheetContent() {
    Column() {
      Blank().height(20)
      if (this.vm.trackUserLocation && this.vm.userLocation) {
        this.sheetAction($r('app.string.screen_share_my_location_action'),
          $r('app.media.ic_compound_location_navigator_centred'), () => this.sharePinned(false))
      } else {
        this.sheetAction($r('app.string.screen_share_this_location_action'),
          $r('app.media.ic_compound_location_navigator'), () => this.sharePinned(true))
      }
      if (this.vm.canShareLiveLocation) {
        this.sheetAction($r('app.string.action_share_live_location'),
          $r('app.media.ic_compound_location_pin_solid'), () => this.vm.initiateLiveLocation())
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private durationDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
        .onClick(() => this.vm.dismissDialog())
      Column() {
        Text($r('app.string.screen_share_location_live_location_duration_picker_title'))
          .fontSize(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary'))
          .padding({ left: 24, right: 24, top: 24, bottom: 16 })
        ForEach([0, 1, 2], (index: number) => {
          Row({ space: 16 }) {
            Radio({ value: `${index}`, group: 'liveLocationDuration' })
              .checked(this.vm.selectedDuration === index)
              .onChange(() => this.vm.selectDuration(index))
            Text(this.durationLabel(index)).fontSize(16).fontColor($r('app.color.compound_text_primary'))
          }.width('100%').height(56).padding({ left: 24, right: 24 })
            .onClick(() => this.vm.selectDuration(index))
        }, (index: number) => `${index}`)
        Row() {
          Blank().layoutWeight(1)
          ElementButton({ text: $r('app.string.action_continue'), variant: 'Text',
            uiOnClick: () => this.vm.startLiveLocation() })
        }.width('100%').padding({ left: 16, right: 16, bottom: 16 })
      }.width('90%').backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(28)
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementMapBottomSheetScaffold({ sheetSwipeEnabled: false,
          topBar: (): void => this.topBar(), sheetContent: (): void => this.sheetContent(),
          mapContent: (): void => this.mapContent(), overlayContent: (): void => this.mapOverlay() })
        if (this.vm.dialog === 'disclaimer') {
          ElementConfirmationDialog({
            content: this.str($r('app.string.screen_share_location_live_location_disclaimer_title')),
            submitText: this.str($r('app.string.action_accept')),
            cancelText: this.str($r('app.string.action_decline')),
            onSubmitClick: () => this.vm.acceptDisclaimer(),
            onDismiss: () => this.vm.dismissDialog()
          })
        }
        if (this.vm.dialog === 'durations') { this.durationDialog() }
        if (this.vm.dialog === 'constraints') {
          ElementLocationConstraintsDialog({ state: this.vm.constraint, appName: this.str($r('app.string.app_name')),
            onRequestPermissions: () => { void this.vm.resolveConstraint('request') },
            onOpenAppSettings: () => { void this.vm.resolveConstraint('appSettings') },
            onOpenLocationSettings: () => { void this.vm.resolveConstraint('locationSettings') },
            onDismiss: () => this.vm.dismissDialog() })
        }
        if (this.vm.startLiveLocationPending) {
          Column() {
            LoadingProgress().width(32).height(32)
            Text($r('app.string.common_waiting_live_location')).fontSize(14)
          }.width('100%').alignItems(HorizontalAlign.Center).padding({ top: 72 })
        }
        if (this.vm.startLiveLocationFailed || this.vm.staticShareFailed) {
          Text($r('app.string.common_something_went_wrong')).fontSize(14)
            .fontColor($r('app.color.compound_text_critical_primary')).padding({ top: 72, left: 16 })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.initialize(ctx.pathInfo.param as ShareLocationParams)
      })
      .onBackPressed(() => {
        if (this.vm.dialog !== 'none') this.vm.dismissDialog()
        else this.pathStack.pop()
        return true
      })
  }
}
