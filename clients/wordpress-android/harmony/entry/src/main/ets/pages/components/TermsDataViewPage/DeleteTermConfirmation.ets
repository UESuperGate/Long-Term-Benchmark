@ComponentV2
export struct DeleteTermConfirmation {
  @Param termName: string = '';
  @Event onCancel: () => void = () => {};
  @Event onDelete: () => void = () => {};

  build() {
    Column() {
      Text($r('app.string.term_delete_confirmation_title')).fontSize(20)
      // TODO(data-layer): format term_delete_confirmation_message with termName.
      Text(this.termName).fontSize(16).margin({ top: 16, bottom: 24 })
      Row({ space: 16 }) {
        Button($r('app.string.cancel')).onClick(() => { this.onCancel() })
        Button($r('app.string.delete')).onClick(() => { this.onDelete() })
      }
    }.padding(24).width('100%')
  }
}
