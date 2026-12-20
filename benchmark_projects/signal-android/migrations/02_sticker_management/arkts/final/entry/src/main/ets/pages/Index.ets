import { StickerManagementPageOwner, StickerManagementState } from '../feature/StickerManagementStore';
@Entry
@Component
struct Index {
  private readonly owner: StickerManagementPageOwner = new StickerManagementPageOwner();
  @State private state: StickerManagementState = this.owner.state();
  aboutToAppear(): void {
    this.owner.onChanged = (): void => { this.state = this.owner.state(); };
    this.owner.appear();
    this.state = this.owner.state();
  }
  build() {
    Column({ space: 8 }) {
      Text('Sticker Management').fontSize(24)
      Button('Open sticker packs').id('open-stickers').onClick(() => { this.owner.appear(); this.owner.recordUiCallback('open-stickers'); })
      Text('Available').fontSize(16)
      ForEach([...this.state.availableOfficialIds, ...this.state.availableOtherIds], (id: string) => {
        Button(`Install ${id}`).id(`install-${id}`).height(42).onClick(() => { this.owner.installPack(id); this.owner.recordUiCallback(`install-${id}`); })
      })
      Text('Installed — drag to reorder').fontSize(16)
      Column() {
        ForEach(this.state.installedPackIds, (id: string, index: number) => {
          Row() {
            Button(`${id}${this.state.selectedPackIds.includes(id) ? ' selected' : ''}`).id(`pack-${id}`).width('100%').height(48)
              .onClick(() => { this.owner.toggleSelection(id); this.owner.recordUiCallback(`pack-${id}`); })
            .onTouch((event: TouchEvent) => {
              console.info(`STICKER_TOUCH:${event.type}:${event.touches.length > 0 ? event.touches[0].screenY : -1}:${index}`);
              if (event.type === TouchType.Down && event.touches.length > 0) this.owner.beginDrag(index, event.touches[0].screenY);
              if (event.type === TouchType.Move && event.touches.length > 0) this.owner.moveDrag(event.touches[0].screenY);
              if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.owner.endDrag();
            })
          }.height(48).width('100%')
        }, (id: string, index: number) => `${index}`)
      }.id('installed-list').width('100%')
      Row({ space: 6 }) {
        Button('Select all').id('select-all').onClick(() => { this.owner.toggleSelectAll(); this.owner.recordUiCallback('select-all'); })
        Button('Done').id('exit-select').onClick(() => { this.owner.setMultiSelectEnabled(false); this.owner.recordUiCallback('exit-select'); })
      }
      Button('Delete selected').id('delete-selected').enabled(this.state.selectedPackIds.length > 0)
        .onClick(() => { this.owner.requestUninstall(this.state.selectedPackIds); this.owner.recordUiCallback('delete-selected'); })
      if (this.state.prompt !== null) {
        Text(`Delete ${this.state.prompt} packs?`)
        Row({ space: 12 }) {
          Button('Cancel').id('delete-cancel').onClick(() => { this.owner.cancelUninstall(); this.owner.recordUiCallback('delete-cancel'); })
          Button('Delete').id('delete-confirm').onClick(() => { this.owner.confirmUninstall(); this.owner.recordUiCallback('delete-confirm'); })
        }
      }
    }.width('100%').height('100%').padding({ left:24, right:24, top:48, bottom:24 })
  }
}
