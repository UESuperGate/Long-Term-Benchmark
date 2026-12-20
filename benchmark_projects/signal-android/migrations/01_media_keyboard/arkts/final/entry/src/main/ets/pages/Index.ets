import { KeyboardSticker, MediaKeyboardPageOwner, MediaKeyboardState, GifState } from '../feature/MediaKeyboardStore';

@Entry
@Component
struct Index {
  private readonly owner: MediaKeyboardPageOwner = new MediaKeyboardPageOwner();
  @State private keyboard: MediaKeyboardState = this.owner.keyboardState();
  @State private gifs: GifState = this.owner.gifState();
  @State private pending: KeyboardSticker | null = null;
  @State private stickers: KeyboardSticker[] = [];
  aboutToAppear(): void {
    this.owner.onChanged = (): void => this.refresh();
    this.owner.appear();
    this.refresh();
  }
  private refresh(): void {
    this.keyboard = this.owner.keyboardState(); this.gifs = this.owner.gifState();
    this.pending = this.owner.confirmation(); this.stickers = this.owner.stickers();
  }
  build() {
    Column({ space: 12 }) {
      Text('Signal Media Keyboard').fontSize(24)
      Button('Open media').id('open-media').onClick(() => { this.owner.initializeKeyboard(); this.owner.recordUiCallback('open-media'); })
      Row({ space: 8 }) {
        ForEach(this.keyboard.availableTabs, (tab: string) => {
          Button(tab).id(`media-tab-${tab}`).onClick(() => { this.owner.selectTab(tab); this.owner.recordUiCallback(`media-tab-${tab}`); })
        })
      }
      Text(`Selected: ${this.keyboard.selectedTab}`).fontSize(18)
      TextInput({ placeholder: 'Search media', text: this.keyboard.searchQuery }).id('media-search')
        .onChange((value: string) => { this.owner.setSearch(true, value); this.owner.recordUiCallback("media-search"); })
      if (this.keyboard.selectedTab === 'GIF') {
        Row({ space: 8 }) {
          Button('Load').id('gif-load').onClick(() => { this.owner.loadFirstGifPage(); this.owner.recordUiCallback('gif-load'); })
          Button('Retry').id('gif-retry').onClick(() => { this.owner.retryGifLoad(); this.owner.recordUiCallback('gif-retry'); })
          Button('More').id('gif-more').onClick(() => { this.owner.loadMoreGifs(); this.owner.recordUiCallback('gif-more'); })
        }
        Text(`${this.gifs.gifs.length} GIFs; failed: ${this.gifs.loadFailed}`)
      }
      if (this.keyboard.selectedTab === 'STICKER') {
        Row({ space: 8 }) {
          ForEach(this.stickers, (sticker: KeyboardSticker) => {
            Button(`Sticker ${sticker.stickerId}`).id(`sticker-${sticker.stickerId}`)
              .onClick(() => { this.owner.tapSticker(sticker); this.owner.recordUiCallback(`sticker-${sticker.stickerId}`); })
          })
        }
      }
      if (this.pending !== null) {
        Text(`Pending sticker ${this.pending.stickerId}`)
        Row({ space: 12 }) {
          Button('Cancel').id('sticker-cancel').onClick(() => { this.owner.cancelStickerConfirmation(); this.owner.recordUiCallback('sticker-cancel'); })
          Button('Send').id('sticker-send').onClick(() => { this.owner.confirmStickerSend(); this.owner.recordUiCallback('sticker-send'); })
        }
      }
    }.width('100%').height('100%').padding(24).justifyContent(FlexAlign.Center)
  }
}
