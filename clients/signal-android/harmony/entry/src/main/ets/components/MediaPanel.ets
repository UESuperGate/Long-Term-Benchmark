import { common } from '@kit.AbilityKit'
import { LibraryState, LibraryAsset, LocalPack, categories, filterLibrary, setInstalled, movePack, recordSelection } from '../core/MediaLibrary'
import { LibraryDisk } from '../platform/LibraryDisk'
import { GifResult, GifSearchSession, StickerInstallSession, StickerOffer } from '../core/MediaCatalogService'
import { MediaCatalogGateway, PickedStickerChunks } from '../platform/MediaCatalogGateway'
import { StickerDiskSink } from '../platform/StickerDownload'

@Component
export struct MediaPanel {
  @Prop manageOnly: boolean = false
  onBack: () => void = () => {}
  onPick: (emoji: string, uri: string) => void = () => {}
  @State private library: LibraryState = new LibraryState()
  @State private composed: string = ''
  @State private tab: string = 'Emoji'
  @State private section: string = 'All'
  @State private query: string = ''
  @State private title: string = ''
  @State private error: string = ''
  @State private busy: boolean = false
  @State private manage: boolean = false
  @State private preview: LibraryAsset | null = null
  @State private gifResults: GifResult[] = []
  @State private searching: boolean = false
  @State private offers: StickerOffer[] = []
  @State private endpoint: string = ''
  private disk: LibraryDisk | null = null
  private gifSearch: GifSearchSession | null = null
  private gifRequest: number = 0
  private installer: StickerInstallSession = new StickerInstallSession()
  private active: boolean = true

  aboutToAppear(): void {
    this.active = true
    this.manage = this.manageOnly
    try {
      this.disk = new LibraryDisk((this.getUIContext().getHostContext() as common.UIAbilityContext).filesDir)
      this.library = this.disk.read()
      this.endpoint = this.library.catalogEndpoint || ''
      this.gifSearch = new GifSearchSession(new MediaCatalogGateway(this.endpoint))
      this.tab = this.manage ? 'Stickers' : this.library.preferred === 'GIF' && this.library.allowGifs === false ? 'Emoji' : this.library.preferred
      if (this.tab === 'GIF') this.searchGifs('')
    } catch (e) { this.error = (e as Error).message }
  }

  aboutToDisappear(): void { this.active = false; this.gifRequest++; this.gifSearch?.cancel(); this.installer.cancel() }

  private change(fn: (s: LibraryState) => void): boolean {
    if (!this.disk || this.busy || !this.active) return false
    try {
      this.library = this.disk.update(fn)
      this.error = ''
      return true
    } catch (e) { this.error = (e as Error).message }
    return false
  }

  private reset(section: string = 'All'): void {
    this.gifRequest++
    this.gifSearch?.cancel()
    this.gifResults = []
    this.searching = false
    this.query = ''
    this.section = section
    this.preview = null
    this.error = ''
    if (this.tab === 'GIF' && section === 'All') this.searchGifs('')
  }

  private async searchGifs(query: string): Promise<void> {
    if (!this.gifSearch || this.tab !== 'GIF' || !this.library.allowGifs) return
    const request = ++this.gifRequest
    this.gifResults = []
    this.searching = true
    try {
      const results = await this.gifSearch.search(query, this.library)
      if (results !== null && request === this.gifRequest && this.active && this.tab === 'GIF' && this.query === query) {
        this.gifResults = results
        this.error = ''
        this.searching = false
      }
    } catch (e) {
      if (request === this.gifRequest && this.active && this.query === query) {
        this.error = (e as Error).message
        this.searching = false
      }
    }
  }

  private async chooseGif(result: GifResult): Promise<void> {
    if (!this.disk || this.busy) return
    const existing = this.library.assets.find(asset => asset.key === result.key && asset.kind === 'GIF')
    if (existing && !result.url) { this.preview = existing; return }
    this.busy = true
    try {
      const bytes = await new MediaCatalogGateway(this.endpoint).fetchGif(result.url)
      if (!this.active || this.library.allowGifs === false) return
      const asset = await this.disk.cacheGif(result, bytes)
      this.library = this.disk.read()
      this.busy = false
      this.choose(asset)
    } catch (e) { if (this.active) this.error = (e as Error).message }
    finally { if (this.active) this.busy = false }
  }

  private saveEndpoint(): void {
    if (!this.change(state => { state.catalogEndpoint = this.endpoint.trim() })) return
    this.gifSearch?.cancel()
    this.gifSearch = new GifSearchSession(new MediaCatalogGateway(this.endpoint))
    this.offers = []
    if (this.tab === 'GIF') this.searchGifs(this.query)
  }

  private async loadOffers(): Promise<void> {
    if (this.busy) return
    this.busy = true
    try { this.offers = await new MediaCatalogGateway(this.endpoint).offers() }
    catch (e) { this.error = (e as Error).message }
    finally { if (this.active) this.busy = false }
  }

  private async installOffer(offer: StickerOffer): Promise<void> {
    if (!this.disk || this.busy) return
    this.busy = true
    try {
      const root = (this.getUIContext().getHostContext() as common.UIAbilityContext).filesDir
      await this.installer.install(offer, new MediaCatalogGateway(this.endpoint), new StickerDiskSink(this.disk, root))
      if (this.active) { this.library = this.disk.read(); this.error = ''; this.reset() }
    } catch (e) { if (this.active) this.error = (e as Error).message }
    finally { if (this.active) this.busy = false }
  }

  private async add(gifs: boolean): Promise<void> {
    if (!this.disk || this.busy) return
    this.busy = true
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
      let result: LibraryState
      if (gifs) {
        result = await this.disk.importFiles(ctx, this.title, true, () => this.active)
      } else {
        const provider = new PickedStickerChunks()
        const offer = await provider.select(ctx, this.title)
        if (!offer || !this.active) return
        await this.installer.install(offer, provider, new StickerDiskSink(this.disk, ctx.filesDir))
        result = this.disk.read()
      }
      if (this.active) {
        this.library = result
        this.title = ''
        this.reset()
      }
    } catch (e) {
      if (this.active) this.error = (e as Error).message || 'Unable to import files'
    } finally { if (this.active) this.busy = false }
  }

  private choose(a: LibraryAsset): void {
    if (!this.disk || !this.disk.available(a)) {
      this.error = 'Media file unavailable'
      return
    }
    if (!this.change(s => recordSelection(s, a))) return
    if (a.kind === 'Emoji') {
      this.composed += a.key
    } else {
      this.onPick(this.composed, this.disk.uri(a))
    }
  }

  private toggle(id: string): void {
    if (!this.library.installed.includes(id)) {
      if (this.change(s => setInstalled(s, id, true))) this.reset()
      return
    }
    AlertDialog.show({
      title: 'Uninstall pack?',
      message: 'Remove from keyboard. Keep the local copy and favorites for offline use.',
      primaryButton: { value: 'Cancel', action: () => { this.preview = null } },
      secondaryButton: { value: 'Uninstall', action: () => {
        if (this.change(s => setInstalled(s, id, false))) this.reset()
      } }
    })
  }

  private packs(): LocalPack[] {
    const ordered: LocalPack[] = []
    this.library.installed.forEach(id => {
      const pack = this.library.packs.find(p => p.id === id)
      if (pack) ordered.push(pack)
    })
    return this.manage ? ordered.concat(this.library.packs.filter(p => !this.library.installed.includes(p.id))) : ordered
  }

  @Builder
  packList() {
    TextInput({ placeholder: 'HTTPS media catalog endpoint', text: this.endpoint }).onChange(value => { this.endpoint = value })
    Row({ space: 6 }) {
      Button('Save endpoint').fontSize(13).onClick(() => this.saveEndpoint())
      Button('Browse packs').fontSize(13).enabled(!this.busy).onClick(() => this.loadOffers())
    }
    ForEach(this.offers, (offer: StickerOffer) => {
      Row({ space: 6 }) {
        Text(offer.title + ' · ' + offer.files.length + ' stickers').layoutWeight(1)
        Button('Download and install').fontSize(13).enabled(!this.busy).onClick(() => this.installOffer(offer))
      }.width('100%')
    }, (offer: StickerOffer) => offer.id)
    TextInput({ placeholder: 'New pack name', text: this.title }).maxLength(60)
      .onChange(t => { this.title = t })
    Button('Import and install images').enabled(!this.busy && !!this.title.trim()).onClick(() => this.add(false))
    Text('Local packs · select a name to preview').fontSize(14).fontColor('#545863')
    ForEach(this.packs(), (pack: LocalPack) => {
      Column({ space: 6 }) {
        Button(pack.title).type(ButtonType.Normal).borderRadius(10).backgroundColor('#DCE5F9')
          .fontColor('#151D2C').onClick(() => this.reset(pack.id))
        Row({ space: 6 }) {
          Button(this.library.installed.includes(pack.id) ? 'Uninstall' : 'Install').fontSize(13)
            .onClick(() => this.toggle(pack.id))
          if (this.library.installed.includes(pack.id)) {
            Button('Up').fontSize(13).enabled(this.library.installed.indexOf(pack.id) > 0)
              .onClick(() => this.change(s => movePack(s, pack.id, -1)))
            Button('Down').fontSize(13)
              .enabled(this.library.installed.indexOf(pack.id) < this.library.installed.length - 1)
              .onClick(() => this.change(s => movePack(s, pack.id, 1)))
          }
        }.justifyContent(FlexAlign.Start)
      }.alignItems(HorizontalAlign.Start).padding(8).width('100%').backgroundColor('#EDF0F6').borderRadius(12)
    }, (p: LocalPack) => p.id)
  }

  @Builder
  detail(a: LibraryAsset) {
    Image(this.disk?.uri(a)).width(164).height(164).objectFit(ImageFit.Contain)
    Text(a.name).fontSize(14)
    Row({ space: 6 }) {
      Button('Close').fontSize(13).onClick(() => { this.preview = null })
      if (a.kind === 'Stickers') {
        Button(this.library.favorites.includes(a.key) ? 'Unfavorite' : 'Favorite').fontSize(13)
          .onClick(() => this.change(s => {
            s.favorites = s.favorites.includes(a.key) ? s.favorites.filter(k => k !== a.key) : [a.key].concat(s.favorites)
          }))
      }
      if (!this.manage) {
        Button('Use').fontSize(13).onClick(() => this.choose(a))
      }
    }.justifyContent(FlexAlign.Start)
  }

  @Builder
  results() {
    TextInput({ text: this.query, placeholder: 'Search ' + this.tab.toLowerCase() })
      .onChange(q => { this.query = q; this.preview = null; if (this.tab === 'GIF') this.searchGifs(q) })
    if (this.tab === 'GIF' && this.searching) { Text('Searching GIF catalog…') }
    if (this.preview) {
      this.detail(this.preview)
    }
    if (this.tab === 'GIF' && this.section === 'All') {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.gifResults, (result: GifResult) => {
          Column() {
            Image(result.url || this.disk?.uri(this.library.assets.find(asset => asset.key === result.key) as LibraryAsset))
              .width(78).height(78).objectFit(ImageFit.Contain)
            Text(result.name).fontSize(11).maxLines(1)
          }.onClick(() => this.chooseGif(result))
        }, (result: GifResult) => result.key)
      }.width('100%')
    }
    if (filterLibrary(this.library, this.tab, this.query, this.section).length === 0 &&
      (this.tab !== 'GIF' || this.gifResults.length === 0)) {
      Text('No matches in this collection').fontColor('#545863')
    }
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(this.tab === 'GIF' && this.section === 'All' ? [] : filterLibrary(this.library, this.tab, this.query, this.section), (a: LibraryAsset) => {
        if (a.kind === 'Emoji') {
          Text(a.key).fontSize(28).padding(10).accessibilityText(a.name).onClick(() => this.choose(a))
        } else {
          Image(this.disk?.uri(a)).width(78).height(78).objectFit(ImageFit.Contain).padding(5)
            .accessibilityText(a.name).onClick(() => { this.preview = a })
        }
      }, (a: LibraryAsset) => a.key)
    }.width('100%')
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 10 }) {
        Button('Back').onClick(() => {
          if (this.preview) this.preview = null
          else if (this.manage && this.section !== 'All') this.reset()
          else if (this.manage && !this.manageOnly) { this.manage = false; this.reset() }
          else this.onBack()
        })
        Text(this.manage ? 'Sticker packs' : 'Media keyboard').fontSize(20).fontWeight(FontWeight.Medium)
      }.width('100%').justifyContent(FlexAlign.Start)
      if (this.error) { Text(this.error).fontColor('#A72926') }
      if (this.composed) {
        Text(this.composed).maxLines(2).fontSize(22)
        Row({ space: 8 }) {
          Button('Insert').onClick(() => this.onPick(this.composed, ''))
          Button('Clear').onClick(() => { this.composed = '' })
        }.justifyContent(FlexAlign.Start).enabled(!this.busy)
      }
      if (this.busy) {
        Text('Working…')
        Button('Cancel download').onClick(() => this.installer.cancel())
      }
      Scroll() {
        Column({ space: 12 }) {
          if (!this.manage) {
            Row({ space: 10 }) {
              Text('Allow GIFs').fontColor('#545863')
              Toggle({ type: ToggleType.Switch, isOn: this.library.allowGifs !== false })
                .onChange((value: boolean) => {
                  if (this.change(s => { s.allowGifs = value })) {
                    this.tab = !value && this.library.preferred === 'GIF' ? 'Emoji' : this.library.preferred
                    this.reset()
                  }
                })
            }.justifyContent(FlexAlign.Start)
            Row({ space: 5 }) {
              ForEach(this.library.allowGifs === false ? categories.slice(0, 2) : categories, (name: string) => {
                Button(name).fontSize(14).layoutWeight(1).backgroundColor(this.tab === name ? '#2558C4' : '#545863')
                  .onClick(() => {
                    if (this.change(s => { s.preferred = name })) {
                      this.tab = name; this.reset()
                    }
                  })
              })
            }.width('100%').justifyContent(FlexAlign.Center)
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.tab === 'Stickers' ? ['All', 'Recent', 'Favorites'] : ['All', 'Recent'], (name: string) => {
                Button(name).fontSize(13).margin(3).backgroundColor(this.section === name ? '#2558C4' : '#545863')
                  .onClick(() => this.reset(name))
              })
              if (this.tab === 'Stickers') {
                ForEach(this.packs(), (p: LocalPack) => {
                  Button(p.title).fontSize(13).margin(3).onClick(() => this.reset(p.id))
                }, (p: LocalPack) => p.id)
                Button('Manage').fontSize(13).margin(3).onClick(() => { this.manage = true; this.reset() })
              } else if (this.tab === 'GIF') {
                TextInput({ placeholder: 'Search tags for imported GIFs', text: this.title }).maxLength(160)
                  .onChange(value => { this.title = value })
                Button('Import GIFs').fontSize(13).margin(3).onClick(() => this.add(true))
              }
            }.width('100%')
          }
          if (this.manage && this.section === 'All') {
            this.packList()
          } else {
            this.results()
          }
        }.alignItems(HorizontalAlign.Start).width('100%').enabled(!this.busy)
      }.layoutWeight(1).width('100%')
    }.alignItems(HorizontalAlign.Start).width('100%').height('100%').padding(16).backgroundColor('#FBFCFF')
  }
}
