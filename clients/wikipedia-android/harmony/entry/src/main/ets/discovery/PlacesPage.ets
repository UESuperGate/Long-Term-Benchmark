import { RoutePayload } from '../launch/RoutePayload'
import { MapComponent, map, mapCommon } from '@kit.MapKit'
import { AsyncCallback, pasteboard } from '@kit.BasicServicesKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { ColorMetrics } from '@kit.ArkUI'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { mainShell } from '../launch/MainShell'
import { ArticleInput, copyArticleInput } from '../reader/model/PagePage/Article'
import { PlacesArgs, PlacesArticle, PlacesFilterResult, PlacesLocation, PlacesSearchResult } from './model/PlacesPage/PlacesModels'
import { PlacesPageViewModel } from './viewmodel/PlacesPageViewModel'
import { PlacesMarkerIcons } from './model/PlacesPage/PlacesMarkerIcons'
import { LinkPreviewDialog } from '../reader/components/LinkPreviewDialog/LinkPreviewDialog'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'

class PlacesClusterItem extends mapCommon.ClusterItem {
  pageId: number

  constructor(pageId: number, position: mapCommon.LatLng) {
    super()
    this.pageId = pageId
    this.position = position
  }
}

@Builder
export function PlacesPageBuilder() {
  PlacesPage()
}

@ComponentV2
export struct PlacesPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: PlacesPageViewModel = new PlacesPageViewModel()
  @Local private sheetMode: string = ''
  @Local private savedTitles: string[] = []

  @Builder
  private sharedSheet() {
    if (this.vm.selected) {
      if (this.sheetMode === 'preview') {
        LinkPreviewDialog({ data: { title: this.vm.selected.displayText,
          pageUri: this.vm.selected.title, extractHtml: this.vm.selected.description,
          thumbnailUrl: this.vm.selected.thumbnailUrl, distance: this.vm.selected.distanceText,
          fromPlaces: true }, state: 'content',
          onDismiss: () => { this.sheetMode = '' },
          onOpenPage: (newTab: boolean) => {
            const article = this.vm.selected!
            this.sheetMode = ''
            const pageInput: ArticleInput = copyArticleInput(this.vm.pageArgs(article))
            pageInput.inNewTab = newTab
            this.pathStack.pushPathByName('PagePage', pageInput)
          }, onSaveArticle: () => { this.sheetMode = 'save' } })
      } else if (this.sheetMode === 'save') {
        SaveArticleSheetDialog({ article: { title: this.vm.selected.displayText,
          description: this.vm.selected.description, thumbUrl: this.vm.selected.thumbnailUrl,
          isSaved: this.savedTitles.includes(this.vm.selected.title) },
          onToggleSaved: () => {
            const title = this.vm.selected!.title
            this.savedTitles = this.savedTitles.includes(title) ?
              this.savedTitles.filter((item: string) => item !== title) : [...this.savedTitles, title]
            this.sheetMode = ''
          }, onDismiss: () => { this.sheetMode = '' } })
      } else if (this.sheetMode === 'menu') {
        Column() {
          Text(this.vm.selected.displayText).fontSize(18).fontColor(wikiTheme.primary).padding(16)
          Button($r('app.string.menu_long_press_open_page')).onClick(() => {
            const article = this.vm.selected!
            this.sheetMode = ''
            this.openArticle(article)
          })
          Button($r('app.string.feed_card_add_to_default_list')).onClick(() => { this.sheetMode = 'save' })
          Button($r('app.string.menu_long_press_open_in_new_tab')).onClick(() => {
            const pageInput: ArticleInput = copyArticleInput(this.vm.pageArgs(this.vm.selected!))
            pageInput.inNewTab = false
            mainShell.recordTab(pageInput, true)
            this.vm.tabCount = mainShell.tabCount
            this.sheetMode = ''
          })
          Button($r('app.string.menu_page_share')).onClick(() => {
            const article = this.vm.selected!
            this.sheetMode = ''
            const data = new systemShare.SharedData({
              utd: uniformTypeDescriptor.UniformDataType.HYPERLINK,
              content: this.pageUrl(article), title: article.displayText })
            new systemShare.ShareController(data).show(
              this.getUIContext().getHostContext() as common.UIAbilityContext, {})
          })
          Button($r('app.string.menu_long_press_copy_page')).onClick(() => {
            const article = this.vm.selected!
            this.sheetMode = ''
            pasteboard.getSystemPasteboard().setData(
              pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.pageUrl(article)))
          })
          Button($r('app.string.button_get_directions')).onClick(() => {
            const article = this.vm.selected!
            this.sheetMode = '';
            (this.getUIContext().getHostContext() as common.UIAbilityContext)?.openLink(
              `geo:${article.latitude},${article.longitude}?q=${article.latitude},${article.longitude}`).catch(() => {})
          })
        }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
      }
    }
  }
  private controller?: map.MapComponentController
  private clusterOverlay?: map.ClusterOverlay
  private icons: PlacesMarkerIcons = new PlacesMarkerIcons()
  private renderVersion: number = 0
  private options: mapCommon.MapOptions = {
    position: { target: { latitude: 0, longitude: 0 }, zoom: 15 },
    maxZoom: 20,
    zoomControlsEnabled: false,
    myLocationControlsEnabled: false,
    compassControlsEnabled: true
  }
  private callback: AsyncCallback<map.MapComponentController> = (err, controller) => {
    if (err) return
    this.controller = controller
    const events = controller.getEventManager()
    events.on('mapClick', () => this.clearSelection())
    events.on('cameraIdle', () => {
      const position = controller.getCameraPosition()
      this.vm.center = { latitude: position.target.latitude, longitude: position.target.longitude }
      this.vm.zoom = position.zoom
      if (position.zoom >= 3) this.vm.fetchNearby().then(() => this.renderMarkers())
    })
    this.moveTo(this.vm.center, this.vm.zoom)
    this.renderMarkers()
  }

  private moveTo(location: PlacesLocation, zoom: number): void {
    this.controller?.moveCamera(map.newLatLng(location, zoom))
  }

  private async renderMarkers(): Promise<void> {
    if (!this.controller) return
    const version = ++this.renderVersion
    if (this.clusterOverlay) await this.clusterOverlay.remove()
    if (version !== this.renderVersion || !this.controller) return
    const markerItems: PlacesClusterItem[] = this.vm.pages.slice(0, 250).map((article: PlacesArticle) =>
      new PlacesClusterItem(article.pageId, { latitude: article.latitude, longitude: article.longitude }))
    const color = ColorMetrics.resourceColor(wikiTheme.secondary)
    this.icons.setTint(color.red, color.green, color.blue)
    const overlay = await this.controller.addClusterOverlay({
      distance: 48,
      clusterItems: markerItems,
      getCustomIcon: async (items: mapCommon.ClusterItem[]) => {
        if (items.length > 1) return this.icons.cluster(items.length)
        const item = items[0] as PlacesClusterItem
        const article = this.vm.pages.find((page: PlacesArticle) => page.pageId === item.pageId)
        return this.icons.article(item.pageId, article?.thumbnailUrl,
          this.vm.selected?.pageId === item.pageId)
      }
    })
    if (version !== this.renderVersion) {
      await overlay.remove()
      return
    }
    this.clusterOverlay = overlay
    overlay.on('markerClusterClick', (info: map.MarkerClusterInfo) => {
      const items = info.clusterItems as PlacesClusterItem[]
      if (items.length === 1) {
        const article = this.vm.pages.find((page: PlacesArticle) => page.pageId === items[0].pageId)
        if (article) this.openPreview(article)
      } else if (items.length > 1) {
        const origin: PlacesLocation = { latitude: 0, longitude: 0 }
        const location: PlacesLocation = items.reduce((sum: PlacesLocation, item: PlacesClusterItem) => {
          const next: PlacesLocation = {
            latitude: sum.latitude + item.position.latitude / items.length,
            longitude: sum.longitude + item.position.longitude / items.length
          }
          return next
        }, origin)
        this.controller?.animateCamera(map.newLatLng(location, Math.min(this.vm.zoom + 2, 20)), 1000)
      }
    })
  }

  private openPreview(article: PlacesArticle): void {
    this.vm.select(article)
    this.sheetMode = 'preview'
    this.renderMarkers()
    // OVERLAY: LinkPreviewDialog
  }

  private clearSelection(): void {
    this.vm.clearSearch()
    this.renderMarkers()
  }

  private openArticle(article: PlacesArticle): void {
    this.pathStack.pushPathByName('PagePage', this.vm.pageArgs(article))
  }

  private pageUrl(article: PlacesArticle): string {
    const host = article.wikiSite.includes('.') ? article.wikiSite : `${article.wikiSite}.wikipedia.org`
    return `https://${host}/wiki/${encodeURIComponent(article.title.replace(/ /g, '_'))}`
  }

  private openSearch(): void {
    const searchArgs: RoutePayload = {
      'invokeSource': 'PLACES', 'query': this.vm.searchText, 'returnLink': true
    }
    this.pathStack.pushPathByName('SearchPage', searchArgs, (popInfo) => {
      const result = popInfo.result as PlacesSearchResult | undefined
      if (result?.extraLocation) {
        const location: PlacesLocation = {
          latitude: result.extraLocation.lat, longitude: result.extraLocation.lon
        }
        this.vm.load({ title: result.extraReturnLinkTitle, location: location })
        this.vm.showMap = true
        this.moveTo(location, 15.9)
        this.renderMarkers()
      }
    })
  }

  private openFilter(): void {
    this.pathStack.pushPathByName('PlacesFilterPage', { languageCode: this.vm.languageCode } as RoutePayload, (popInfo) => {
      const result = popInfo.result as PlacesFilterResult | undefined
      if (result?.langChanged === true) {
        this.vm.changeLanguage(result.languageCode)
        this.renderMarkers()
        this.vm.fetchNearby().then(() => this.renderMarkers())
      }
    })
  }

  private openTabs(): void {
    if (this.vm.tabCount === 1) this.pathStack.pushPathByName('PagePage', {} as RoutePayload)
    else this.pathStack.pushPathByName('TabPage', { tabs: mainShell.tabs.slice() } as RoutePayload)
  }

  @Builder
  private searchCard() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp'))
        .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .accessibilityText($r('app.string.nav_item_back'))
        .accessibilityDescription($r('app.string.nav_item_back'))
        .onClick(() => this.pathStack.pop())
      Text(this.vm.searchText || $r('app.string.places_search_hint'))
        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontSize(14).fontColor(wikiTheme.secondary).onClick(() => this.openSearch())
      if (this.vm.searchText) {
        Image($r('app.media.ic_close_black_24dp'))
          .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => this.clearSelection())
      }
      Text(this.vm.languageCode).width(48).height(48).textAlign(TextAlign.Center)
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .accessibilityText($r('app.string.places_filter_title')).onClick(() => this.openFilter())
      if (this.vm.tabCount > 0) {
        Text(this.vm.tabCount.toString()).width(48).height(48).textAlign(TextAlign.Center)
          .fontSize(14).fontColor(wikiTheme.primary)
          .accessibilityText($r('app.string.menu_page_show_tabs')).onClick(() => this.openTabs())
      }
    }
    .width('100%').height(48).backgroundColor(wikiTheme.paper).borderRadius(22)
  }

  @Builder
  private modeToggle() {
    Row({ space: 0 }) {
      Text($r('app.string.places_toggle_buttons_map'))
        .fontSize(14).fontColor(this.vm.showMap ? wikiTheme.progressive : wikiTheme.placeholder)
        .padding({ left: 16, right: 16 }).height(44).textAlign(TextAlign.Center)
        .backgroundColor(this.vm.showMap ? wikiTheme.background : wikiTheme.paper)
        .border({ width: 3, color: wikiTheme.paper })
        .onClick(() => this.vm.showMap = true)
      Text($r('app.string.places_toggle_buttons_list'))
        .fontSize(14).fontColor(!this.vm.showMap ? wikiTheme.progressive : wikiTheme.placeholder)
        .padding({ left: 16, right: 16 }).height(44).textAlign(TextAlign.Center)
        .backgroundColor(!this.vm.showMap ? wikiTheme.background : wikiTheme.paper)
        .border({ width: 3, color: wikiTheme.paper })
        .onClick(() => this.vm.showMap = false)
    }
    .borderRadius(24).margin({ top: 8, bottom: 8 })
  }

  @Builder
  private listItem(article: PlacesArticle) {
    Row({ space: 12 }) {
      Column() {
        Text(article.displayText).fontFamily('serif').fontSize(16).lineHeight('24fp')
          .fontColor(wikiTheme.primary).padding({ bottom: 2 })
        if (article.description) {
          Text(article.description).fontSize(14).fontColor(wikiTheme.placeholder)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            .padding({ top: 2, bottom: 3 })
        }
        if (article.distanceText) {
          Row({ space: 4 }) {
            Image($r('app.media.location_gradient')).width(16).height(16).supportSvg2(true)
            Text(article.distanceText).fontSize(14).fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.green700'))
          }.padding({ top: 3 })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Image(article.thumbnailUrl || $r('app.media.ic_w_logo_circle'))
        .width(72).height(72).borderRadius(36).objectFit(ImageFit.Cover)
    }
    .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .gesture(GestureGroup(GestureMode.Exclusive,
      LongPressGesture().onAction(() => {
        this.vm.selected = article
        this.vm.showLongPressMenu = true
        this.sheetMode = 'menu'
        // OVERLAY: SaveArticleSheetDialog
      }),
      TapGesture().onAction(() => this.openArticle(article))))
  }

  @Builder
  private listContent() {
    if (this.vm.pages.length) {
      List() {
        ForEach(this.vm.pages, (article: PlacesArticle) => {
          ListItem() {
            this.listItem(article)
          }
        }, (article: PlacesArticle) => article.pageId.toString() + article.displayText + article.description +
          (article.distanceText ?? '') + (article.thumbnailUrl ?? ''))
      }.width('100%').layoutWeight(1).divider({ strokeWidth: 1, color: wikiTheme.border })
    } else {
      Scroll() {
        Column({ space: 24 }) {
          Image($r('app.media.ic_places_empty_state_illustration'))
            .width(160).supportSvg2(true).objectFit(ImageFit.Contain)
          Text($r('app.string.places_empty_list'))
            .fontSize(14).fontColor(wikiTheme.secondary).textAlign(TextAlign.Center)
            .onClick(() => this.vm.showMap = true)
        }.width('100%').padding({ left: 16, right: 16, top: 32 })
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.vm.showMap) {
          MapComponent({ mapOptions: this.options, mapCallback: this.callback })
            .width('100%').height('100%')
        } else {
          Column() { this.listContent() }
            .width('100%').height('100%').backgroundColor(wikiTheme.paper)
        }
        Column() {
          Row() { this.searchCard() }
            .width('100%').padding({ left: 8, right: 8, top: 4 })
          this.modeToggle()
        }.width('100%').hitTestBehavior(HitTestMode.Transparent)
        if (this.vm.showMap) {
          Image($r('app.media.my_location_24'))
            .width(56).height(56).padding(16).borderRadius(28).backgroundColor(wikiTheme.paper)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
            .align(Alignment.BottomEnd).margin({ right: 16, bottom: 16 })
            .onClick(() => {
              // TODO(data-layer) Get the user's last known location after permission approval.
              this.moveTo(this.vm.center, 15)
            })
        }
      }.width('100%').height('100%')
      .bindSheet(this.sheetMode !== '', this.sharedSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.sheetMode = ''; this.vm.showLongPressMenu = false }
      })
    }
    .hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load(ctx.pathInfo.param as PlacesArgs)
      this.vm.fetchNearby().then(() => this.renderMarkers())
      this.vm.tabCount = mainShell.tabCount
      this.moveTo(this.vm.center, this.vm.zoom)
      this.renderMarkers()
    })
  }
}
