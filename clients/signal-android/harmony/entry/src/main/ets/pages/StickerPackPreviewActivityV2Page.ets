import { StickerPackPreviewActivityV2PageViewModel } from './viewmodel/StickerPackPreviewActivityV2PageViewModel';

@Builder
export function StickerPackPreviewActivityV2PageBuilder() {
  StickerPackPreviewActivityV2Page();
}

@ComponentV2
export struct StickerPackPreviewActivityV2Page {
  @Local private vm: StickerPackPreviewActivityV2PageViewModel = new StickerPackPreviewActivityV2PageViewModel();
  @Local private showForward: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => { this.pathStack.pop(); });
          Text(this.vm.title).layoutWeight(1);
        }.width('100%');
        if (this.vm.loading) {
          Column() { LoadingProgress().width(40).height(40); }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center);
        } else {
          Scroll() {
            Column({ space: 8 }) {
              Text(this.vm.title).fontSize(28);
              Text(this.vm.author);
              Row({ space: 16 }) {
                Button($r('app.string.StickerManagement_menu_send_pack')).onClick(() => {
                  // OVERLAY: MultiselectForwardBottomSheet
                  this.showForward = true;
                });
                Button($r('app.string.StickerManagement_menu_link_pack'));
              }
              Grid() {
                ForEach(this.vm.stickerIds, (id: string) => {
                  GridItem() { Text(id).width(96).height(96); }
                }, (id: string) => id);
              }.columnsTemplate('1fr 1fr 1fr').columnsGap(8).rowsGap(8);
            }.width('100%').padding({ left: 16, right: 16, bottom: 12 });
          }.layoutWeight(1).width('100%').align(Alignment.TopStart);
          if (!this.vm.installed) {
            Button($r('app.string.StickerManagement__add_stickers')).width('100%').margin(16)
              .onClick(() => { this.vm.installed = true; });
          }
        }
        if (this.showForward) {
          // Integration mounts MultiselectForwardBottomSheet here.
          Blank().visibility(Visibility.None);
        }
      }.width('100%').height('100%');
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; });
  }
}
