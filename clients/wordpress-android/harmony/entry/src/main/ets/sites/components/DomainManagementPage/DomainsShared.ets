@ComponentV2
export struct DomainsSearchTextField {
  @Param value: string = '';
  @Param inputEnabled: boolean = true;
  @Param placeholder: ResourceStr = '';
  @Event onValueChange: (value: string) => void = () => {};

  build() {
    TextInput({ text: this.value, placeholder: this.placeholder })
      .width('100%')
      .enabled(this.inputEnabled)
      .onChange((next: string) => this.onValueChange(next));
  }
}

@ComponentV2
export struct PendingGhostStrip {
  @Param stripWidth: number = 100;

  build() {
    Row()
      .width(this.stripWidth)
      .height(12)
      .borderRadius(4)
      .backgroundColor($r('app.color.gray_20'));
  }
}

@ComponentV2
export struct ErrorScreen {
  @Param title: ResourceStr = '';
  @Param description: ResourceStr = '';
  @Event onRefresh: () => void = () => {};

  build() {
    Column({ space: 12 }) {
      if (this.title !== '') {
        Text(this.title).fontSize(18).textAlign(TextAlign.Center);
      }
      if (this.description !== '') {
        Text(this.description).fontSize(14).textAlign(TextAlign.Center);
      }
      Button($r('app.string.retry')).onClick(() => this.onRefresh());
    }
    .width('100%')
    .padding(24)
    .justifyContent(FlexAlign.Center);
  }
}