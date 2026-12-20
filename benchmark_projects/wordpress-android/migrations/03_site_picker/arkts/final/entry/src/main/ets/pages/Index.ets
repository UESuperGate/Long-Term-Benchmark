import { MountedSitePickerPageOwner, SitePickerPageRuntime } from './SitePickerPageOwner';

@Entry
@Component
struct Index {
  private owner: MountedSitePickerPageOwner = SitePickerPageRuntime.createOwner();
  @State rows: number[] = [];
  @State query: string = '';
  @State pinned: number[] = [];
  @State pinMode: boolean = false;
  @State open: boolean = true;
  @State management: boolean = true;
  aboutToAppear(): void { this.owner.waitUntilReady().then(() => this.sync()); }
  private sync(): void {
    const state = this.owner.currentState();
    this.rows = (state['orderedRows'] ?? state['visibleLocalIds'] ?? state['rows'] ?? []) as number[];
    this.query = (state['searchQuery'] ?? state['activeSearchQuery'] ?? '') as string;
    this.pinned = (state['persistedPinnedLocalIds'] ?? []) as number[];
    this.pinMode = state['actionMode'] === 'pin';
    this.open = state['pickerOpen'] !== false;
    this.management = state['mode'] !== 'simple';
  }
  private async action(name: string, event: Record<string, Object> = {}): Promise<void> {
    await this.owner.invoke(name, event); this.sync();
  }
  build() {
    Column({ space: 12 }) {
      Text('Choose a site').fontSize(26).fontWeight(FontWeight.Bold)
      Button('Open sites').id('open-picker').onClick(() => this.action('openSitePicker'))
      if (this.open) {
        Row({ space: 8 }) {
          if (this.management) { Button('Edit pins').id('edit-pins').onClick(() => this.action('enterPinMode')) }
          Button('Refresh').id('refresh-sites').onClick(() => this.action(this.owner.currentState()['refreshFailed'] === true ? 'retryManualRefresh' : 'manualRefresh'))
          Button('Close').id('close-picker').onClick(() => this.action('closePicker'))
        }
        Row() {
          TextInput({ text: this.query, placeholder: 'Search sites' }).id('search-sites').layoutWeight(1)
            .onChange((value: string) => this.action('enterSearchQuery', { 'query': value }))
          Button('Clear').id('clear-search').onClick(() => this.action('clearSearch'))
        }
        List({ space: 8 }) {
          ForEach(this.rows, (id: number) => {
            ListItem() {
              Row({ space: 12 }) {
                Button(`Site ${id}`).id(`site-${id}`).layoutWeight(1)
                  .onClick(() => this.action(this.pinMode ? 'tapSiteRow' : 'selectSite', { 'localId': id }))
                  .gesture(LongPressGesture().onAction(() => this.action('longPressSite', { 'localId': id })))
                if (this.pinMode && this.management) {
                  Button(this.pinned.includes(id) ? 'Unpin' : 'Pin').id(`pin-${id}`)
                    .onClick(() => this.action(this.pinned.includes(id) ? 'unpinSite' : 'togglePin', { 'localId': id }))
                }
              }.width('100%')
            }
          }, (id: number) => id.toString())
        }.layoutWeight(1).width('100%')
      }
    }.width('100%').height('100%').padding(20)
  }
}
