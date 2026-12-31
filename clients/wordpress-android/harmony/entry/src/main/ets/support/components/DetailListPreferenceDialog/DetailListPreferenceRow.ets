@ComponentV2
export struct DetailListPreferenceRow {
  @Param rowIndex: number = 0;
  @Param mainLabel: string = '';
  @Param detailLabel: string = '';
  @Param showDetail: boolean = false;
  @Param isSelected: boolean = false;
  @Param radioGroup: string = 'detail-list-preference';
  @Event onSelect: (index: number) => void = (_index: number) => {};

  build() {
    Row() {
      Radio({ value: this.rowIndex.toString(), group: this.radioGroup })
        .checked(this.isSelected)
        .onChange((checked: boolean) => {
          if (checked) {
            this.onSelect(this.rowIndex);
          }
        })
      Column() {
        Text(this.mainLabel)
          .fontSize(16)
          .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
          .opacity(0.87)
          .textAlign(TextAlign.Start)
          .width('100%')
        if (this.showDetail) {
          Text(this.detailLabel)
            .fontSize($r('app.float.text_sz_small'))
            .fontColor($r('app.color.reader_improvements_recommended_section_text'))
            .opacity(0.74)
            .textAlign(TextAlign.Start)
            .width('100%')
            .margin({ top: 2 })
        }
      }
      .layoutWeight(1)
      .margin({
        left: $r('app.float.dlp_text_margin_start'),
        right: $r('app.float.dlp_text_margin_end')
      })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({
      left: $r('app.float.dlp_padding_start'),
      right: $r('app.float.dlp_padding_end'),
      top: $r('app.float.dlp_padding_top'),
      bottom: $r('app.float.dlp_padding_bottom')
    })
    .onClick(() => {
      this.onSelect(this.rowIndex);
    })
  }
}