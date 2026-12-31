@ComponentV2
export struct UsernameChangerRecyclerViewAdapter {
  @Param items: string[] = [];
  @Param selected: string = '';
  @Event onSelect: (name: string) => void = (_name: string) => {};

  build() {
    List() {
      ForEach(this.items, (name: string) => {
        ListItem() {
          Row() {
            Text(name)
              .layoutWeight(1)
              .fontSize(16)
            if (name === this.selected) {
              Image($r('app.media.ic_checkmark_white_24dp'))
                .width(24)
                .height(24)
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .onClick(() => this.onSelect(name))
        }
      }, (name: string) => name)
    }
    .width('100%')
    .layoutWeight(1)
  }
}