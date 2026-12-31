import { PluginListItemModel } from '../model/PluginRecords';

@ComponentV2
export struct PluginRow {
  @Param item: PluginListItemModel = new PluginListItemModel();
  @Param onSelect: () => void = () => {
  };

  build() {
    Row() {
      Image(this.item.iconUrl.length > 0 ? this.item.iconUrl : $r('app.media.plugin_placeholder'))
        .width(48).height(48).borderRadius(4).margin({ right: 12 })
      Column() {
        Text(this.item.displayName.length > 0 ? this.item.displayName : this.item.name)
          .fontSize(16).fontWeight(FontWeight.Medium)
        Text(this.item.authorName).fontSize(13).opacity(0.7)
        if (this.item.isInstalled) {
          Text(this.item.isActive ? $r('app.string.plugin_active') : $r('app.string.plugin_inactive'))
            .fontSize(12).margin({ top: 4 })
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }
    .width('100%')
    .padding(12)
    .onClick(() => this.onSelect())
  }
}