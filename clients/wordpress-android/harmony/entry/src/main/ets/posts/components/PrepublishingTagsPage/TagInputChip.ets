// PrepublishingTagsScreen.kt — InputChip
@ComponentV2
export struct TagInputChip {
  @Param tag: string = '';
  @Event onRemove: () => void = () => {};

  private removeDescription(): string {
    const host = this.getUIContext().getHostContext();
    if (host === undefined) {
      return this.tag;
    }
    return host.resourceManager.getStringSync($r('app.string.prepublishing_tags_remove_tag_desc').id, this.tag);
  }

  build() {
    Row({ space: 0 }) {
      Text(this.tag)
        .fontSize(16)
        .lineHeight(24)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.87)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Image($r('app.media.ic_m3_chip_close'))
        .width(18)
        .height(18)
        .margin({ left: 4 })
        .fillColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.6)
    }
    .padding({ left: 8, right: 6, top: 6, bottom: 6 })
    .borderRadius(8)
    .backgroundColor($r('app.color.m3_sys_color_light_surface_container_highest'))
    .accessibilityGroup(true)
    .accessibilityText(this.removeDescription())
    .accessibilityDescription(this.removeDescription())
    .accessibilityRole(AccessibilityRoleType.BUTTON)
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .onClick(() => this.onRemove())
  }
}