import { LinkedDevice } from '../../model/LinkDevicePage/LinkedDevice'

@ComponentV2
export struct LinkDeviceRow {
  @Param device: LinkedDevice = { id: 0, name: '', createdLabel: '', lastActiveLabel: '' }
  @Param onEdit: (device: LinkedDevice) => void = () => {}
  @Param onRemove: (device: LinkedDevice) => void = () => {}

  build() {
    Row() {
      Image($r('app.media.symbol_devices_24'))
        .width(24)
        .height(24)
        .fillColor($r('app.color.signal_colorOnSurface'))
        .padding(8)
        .constraintSize({ minWidth: 40, minHeight: 40 })
        .borderRadius(20)
        .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
        .margin({ left: 24, top: 28, bottom: 28 })

      Column() {
        Text(this.device.name.length > 0 ? this.device.name : $r('app.string.DeviceListItem_unnamed_device'))
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
        if (this.device.createdLabel.length > 0) {
          Text(this.device.createdLabel)
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ top: 2 })
        }
        Text(this.device.lastActiveLabel)
          .fontSize(14)
          .fontColor($r('app.color.signal_text_secondary'))
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 16 })
      .layoutWeight(1)

      Text('⋮')
        .fontSize(20)
        .fontColor($r('app.color.signal_colorOnSurface'))
        .padding({ left: 12, right: 24 })
        .onClick(() => this.onRemove(this.device))
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .onClick(() => this.onEdit(this.device))
  }
}