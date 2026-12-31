import {
  PrepublishingHomeActionModel,
  PrepublishingNavScreen
} from '../../model/PrepublishingHomePage/PrepublishingHomeModels';

// prepublishing_action_list_item.xml
@ComponentV2
export struct PrepublishingHomeActionRow {
  @Param action: PrepublishingHomeActionModel = {
    rowKind: 1,
    rowId: '',
    actionTitle: $r('app.string.prepublishing_nudges_publish_action'),
    actionResult: '',
    actionTypeEnabledColor: true,
    actionResultEnabledColor: true,
    clickable: true,
    navScreen: PrepublishingNavScreen.PUBLISH
  };
  @Param onTap: (screen: PrepublishingNavScreen) => void = () => {};

  build() {
    Column() {
      Text(this.action.actionTitle)
        .width('100%')
        .margin({ top: $r('app.float.margin_extra_large') })
        .fontSize(16)
        .letterSpacing(0.15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.action.actionTypeEnabledColor ? $r('app.color.prepublishing_action_type_enabled_color') :
          $r('app.color.prepublishing_action_type_disabled_color'))
        .textAlign(TextAlign.Start)
      Text(this.action.actionResult)
        .width('100%')
        .margin({
          top: $r('app.float.margin_extra_small'),
          bottom: $r('app.float.margin_extra_large')
        })
        .fontSize(14)
        .letterSpacing(0.25)
        .fontColor(this.action.actionResultEnabledColor ?
          $r('app.color.prepublishing_action_result_enabled_color') :
          $r('app.color.prepublishing_action_result_disabled_color'))
        .textAlign(TextAlign.Start)
      Divider()
        .strokeWidth(1)
        .color($r('app.color.neutral_30'))
        .opacity(0.2)
    }
    .width('100%')
    .padding({
      left: $r('app.float.margin_extra_large'),
      right: $r('app.float.margin_extra_large')
    })
    .alignItems(HorizontalAlign.Start)
    .opacity(this.action.clickable ? 1 : 0.87)
    .onClick(() => {
      if (this.action.clickable) {
        this.onTap(this.action.navScreen);
      }
    })
  }
}