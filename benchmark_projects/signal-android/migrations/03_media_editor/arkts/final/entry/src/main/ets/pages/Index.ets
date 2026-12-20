import { MediaEditorPageOwner } from '../feature/MediaEditorStore';
@Entry
@Component
struct Index {
  private readonly owner: MediaEditorPageOwner = new MediaEditorPageOwner();
  @State private selected: string[] = [];
  @State private focused: string = '';
  @State private screen: string = '';
  @State private canMute: boolean = false;
  @State private detail: string = '';
  aboutToAppear(): void { this.owner.onChanged = (): void => this.refresh(); this.owner.appear(); this.refresh(); }
  private refresh(): void {
    const state = this.owner.state(); this.selected = state['selectedItemIds'] as string[];
    this.focused = String(state['focusedItemId']); this.screen = String(state['screen']);
    this.canMute = (this.owner.eligibility()['muteControlByItem'] as Record<string,Object>)[this.focused] === true;
    this.detail = JSON.stringify(state['focusedEditorState']);
  }
  build() {
    Column({space: 8}) {
      Text('Media editor').fontSize(24)
      Button('Open media editor').id('open-editor').onClick(() => this.owner.openEditor())
      Text(`Focused: ${this.focused}`)
      Text(this.detail)
      if (this.canMute) { Button('Mute / unmute').id('toggle-audio').onClick(() => this.owner.toggleVideoMuted()) }
      ForEach(this.selected, (id: string) => {
        Button(`Show ${id}`).id(`focus-${id}`).onClick(() => this.owner.setFocusedItem(id))
      })
      Button('Move first item to end').id('reorder-media').onClick(() => this.owner.reorderSelectedMedia(0,this.selected.length-1))
      Button('Prepare video').id('prepare-video').onClick(() => this.owner.prepareVideo())
      Button('Close').id('close-editor').onClick(() => this.owner.requestClose())
      if (this.screen === 'discard_confirmation') {
        Text('Discard media?')
        Button('Cancel').id('cancel-discard').onClick(() => this.owner.cancelDiscard())
      }
      Text(`Screen: ${this.screen}`)
    }.width('100%').height('100%').padding(20)
  }
}
