import {
  ContentItemType,
  PostResolutionContentItemModel,
  PostResolutionOverlayUiState
} from '../../model/PostResolutionOverlayDialog/PostResolutionTypes';

@ComponentV2
struct PostResolutionDeviceRow {
  @Param item: PostResolutionContentItemModel = new PostResolutionContentItemModel(
    ContentItemType.LOCAL_DEVICE,
    $r('app.string.dialog_post_conflict_current_device'),
    '',
    false
  );
  @Event onSelected: (item: PostResolutionContentItemModel) => void = () => {};

  build() {
    Row() {
      Stack() {
        Column()
          .width(48)
          .height(48)
          .borderRadius(24)
          .backgroundColor($r('app.color.black'))
        Image(this.item.iconRes)
          .width(24)
          .height(24)
          .fillColor($r('app.color.white'))
      }
      .width(48)
      .height(48)
      .alignContent(Alignment.Center)

      Column() {
        Text(this.item.headerRes)
          .fontSize(16)
          .lineHeight(22)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .margin({ bottom: 4 })
        Text(this.item.dateLine)
          .fontSize(14)
          .lineHeight(20)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .opacity(0.6)
      }
      .layoutWeight(1)
      .margin({
        left: $r('app.float.margin_extra_large'),
        right: $r('app.float.margin_medium'),
        top: $r('app.float.margin_extra_large'),
        bottom: $r('app.float.margin_extra_large')
      })
      .alignItems(HorizontalAlign.Start)

      Checkbox({ name: this.item.id, group: 'post-resolution-device' })
        .select(this.item.isSelected)
        .onChange((checked: boolean) => {
          const next = this.item.copyWithSelected(checked);
          this.onSelected(next);
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}

@ComponentV2
export struct PostResolutionOverlayPanel {
  @Param uiState: PostResolutionOverlayUiState = new PostResolutionOverlayUiState(
    $r('app.string.dialog_post_conflict_title'),
    $r('app.string.dialog_post_conflict_body'),
    []
  );
  @Event onClose: () => void = () => {};
  @Event onCancel: () => void = () => {};
  @Event onConfirm: () => void = () => {};
  @Event onItemSelected: (item: PostResolutionContentItemModel) => void = () => {};

  build() {
    Column() {
      Row() {
        Blank().layoutWeight(1)
        Button({ type: ButtonType.Normal }) {
          Image($r('app.media.ic_close_round'))
            .width(24)
            .height(24)
            .fillColor($r('app.color.chucker_color_on_surface'))
        }
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.onClose();
        })
      }
      .width('100%')
      .padding({ right: $r('app.float.margin_small') })

      Column() {
        Scroll() {
          Column() {
            Text(this.uiState.titleRes)
              .fontSize(32)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.chucker_color_on_surface'))
              .textAlign(TextAlign.Center)
              .width('100%')

            Text(this.uiState.bodyRes)
              .fontSize(14)
              .lineHeight(20)
              .fontColor($r('app.color.chucker_color_on_surface'))
              .textAlign(TextAlign.Center)
              .width('100%')
              .margin({
                top: $r('app.float.margin_extra_large'),
                left: $r('app.float.margin_extra_medium_large'),
                right: $r('app.float.margin_extra_medium_large')
              })

            Column() {
              // FOREACH-KEY: device row id stable per overlay content snapshot
              ForEach(this.uiState.content, (row: PostResolutionContentItemModel) => {
                PostResolutionDeviceRow({
                  item: row,
                  onSelected: (item: PostResolutionContentItemModel) => {
                    this.onItemSelected(item);
                  }
                })
                  .margin({ top: $r('app.float.margin_extra_medium_large') })
              }, (row: PostResolutionContentItemModel) => row.id)
            }
            .width('100%')
            .constraintSize({ maxWidth: 400 })
            .margin({
              top: $r('app.float.margin_extra_extra_medium_large'),
              left: $r('app.float.margin_extra_medium_large'),
              right: $r('app.float.margin_extra_medium_large')
            })
          }
          .width('100%')
          .padding({
            left: $r('app.float.margin_extra_medium_large'),
            right: $r('app.float.margin_extra_medium_large'),
            bottom: $r('app.float.margin_extra_large')
          })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .layoutWeight(1)
      .width('100%')

      Divider()
        .color($r('app.color.neutral_30'))
        .strokeWidth(1)

      Row() {
        Button($r('app.string.cancel'), { type: ButtonType.Normal })
          .layoutWeight(1)
          .fontSize(16)
          .fontColor($r('app.color.bottom_bar_notification_badge'))
          .backgroundColor($r('app.color.chucker_color_on_surface'))
          .margin($r('app.float.margin_extra_medium_large'))
          .padding({ top: $r('app.float.margin_large'), bottom: $r('app.float.margin_large') })
          .onClick(() => {
            this.onCancel();
          })
        Button($r('app.string.confirm'), { type: ButtonType.Normal })
          .layoutWeight(1)
          .enabled(this.uiState.actionEnabled)
          .fontSize(16)
          .fontColor($r('app.color.bottom_bar_notification_badge'))
          .backgroundColor($r('app.color.chucker_color_on_surface'))
          .margin($r('app.float.margin_extra_medium_large'))
          .padding({ top: $r('app.float.margin_large'), bottom: $r('app.float.margin_large') })
          .onClick(() => {
            this.onConfirm();
          })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
  }
}