import { tintFilter } from '../../common/IconTint';
import { CreateActionItem, MainActionType } from '../../model/MainBottomSheet/MainBottomSheetModels';

@ComponentV2
export struct MainActionListItemRow {
  @Param item: CreateActionItem = {
    kind: 'create',
    actionType: MainActionType.CREATE_NEW_POST,
    label: $r('app.string.my_site_bottom_sheet_add_post'),
    clickable: true
  };
  @Event onRowClick: (actionType: MainActionType) => void = () => {};

  build() {
    Row() {
      if (this.item.icon !== undefined) {
        Image(this.item.icon)
          .width($r('app.float.main_bottom_sheet_list_row_icon_size'))
          .height($r('app.float.main_bottom_sheet_list_row_icon_size'))
          .margin({
            top: $r('app.float.margin_large'),
            bottom: $r('app.float.margin_large'),
            right: $r('app.float.my_site_list_row_icon_margin_right')
          })
          .supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.chucker_color_on_surface')))
          .opacity(0.6)
      }

      Text(this.item.label)
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontSize(16)
        .fontWeight(this.item.actionType === MainActionType.NO_ACTION ? FontWeight.Medium : FontWeight.Normal)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.87)
        .padding({
          top: $r('app.float.margin_large'),
          bottom: $r('app.float.margin_large')
        })
    }
    .width('100%')
    .constraintSize({ minHeight: $r('app.float.main_bottom_sheet_list_row_min_height') })
    .padding({
      left: $r('app.float.margin_extra_large'),
      right: $r('app.float.margin_extra_large')
    })
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      if (this.item.clickable) {
        this.onRowClick(this.item.actionType);
      }
    })
  }
}