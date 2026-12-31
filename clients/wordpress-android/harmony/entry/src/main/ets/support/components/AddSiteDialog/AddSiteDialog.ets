// AddSiteDialog.kt:18-40 MaterialAlertDialogBuilder list adapter (add_new_site_dialog_item.xml).

@ComponentV2
struct AddSiteOptionRow {
  @Param label: Resource = $r('app.string.site_picker_create_wpcom');
  @Event onTap: () => void = () => {};

  build() {
    Row() {
      Image($r('app.media.ic_add_outline_grey_dark_24dp'))
        .width(24)
        .height(24)
        .fillColor($r('app.color.gray_60'))
      Text(this.label)
        .fontSize(16)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .layoutWeight(1)
        .margin({ left: $r('app.float.margin_extra_large') })
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .constraintSize({ minHeight: 48 })
    .padding({
      left: $r('app.float.margin_extra_medium_large'),
      right: $r('app.float.margin_extra_large')
    })
    .onClick(() => { this.onTap(); })
  }
}

/** Lists WordPress.com site creation and self-hosted login choices (signed-in users). */
@ComponentV2
export struct AddSiteDialog {
  /** Android ChooseSiteActivity.KEY_ARG_SITE_CREATION_SOURCE / SiteCreationSource label for analytics and site creation. */
  @Param siteCreationSource: string = '';
  @Event onCreateWpCom: () => void = () => {};
  @Event onAddSelfHosted: () => void = () => {};

  build() {
    Column() {
      Text($r('app.string.site_picker_add_a_site'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 20, bottom: 12 })
      AddSiteOptionRow({
        label: $r('app.string.site_picker_create_wpcom'),
        onTap: () => { this.onCreateWpCom(); }
      })
      AddSiteOptionRow({
        label: $r('app.string.site_picker_add_self_hosted'),
        onTap: () => { this.onAddSelfHosted(); }
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}