import { AvatarColorPickerItem } from './components/VectorAvatarCreationPage/AvatarColorPickerItem';
import { AvatarColorItemModel, VectorAvatarCreationPageParams } from './model/VectorAvatarCreationPage/AvatarTypes';
import {
  GRID_DIVIDER_SPACE_VP,
  gridDividerColumnsTemplate,
} from './components/GridDividerDecoration/GridDividerDecoration';
import {
  backgroundColorResourceForCode,
  resolveVectorDrawableMedia,
} from './model/VectorAvatarCreationPage/AvatarsCatalog';
import { VectorAvatarCreationPageViewModel } from './viewmodel/VectorAvatarCreationPageViewModel';

@Builder
export function VectorAvatarCreationPageBuilder() {
  VectorAvatarCreationPage();
}

@ComponentV2
export struct VectorAvatarCreationPage {
  @Local private model: VectorAvatarCreationPageViewModel = new VectorAvatarCreationPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder
  colorGridItem(item: AvatarColorItemModel) {
    GridItem() {
      AvatarColorPickerItem({
        color: item.color,
        selected: item.selected,
        onSelect: (color) => {
          this.model.setColor(color);
        },
      });
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Row() {
            Image($r('app.media.symbol_arrow_start_24'))
              .width(24)
              .height(24)
              .onClick(() => {
                this.pathStack.pop();
              });
            Text($r('app.string.TextAvatarCreationFragment__preview'))
              .fontSize(20)
              .fontColor($r('app.color.signal_colorOnSurface'))
              .margin({ left: 16 })
              .layoutWeight(1);
          }
          .width('100%')
          .height(56)
          .padding({ left: 16, right: 16 })
          .justifyContent(FlexAlign.Start)
          .alignItems(VerticalAlign.Center);

          Scroll() {
            Column() {
              Column() {
                Stack({ alignContent: Alignment.Center }) {
                  Column()
                    .width($r('app.float.avatar_picker_image_width'))
                    .height($r('app.float.avatar_picker_image_width'))
                    .borderRadius('50%')
                    .backgroundColor(backgroundColorResourceForCode(this.model.currentAvatar.color.code))
                    .accessibilityDescription($r('app.string.AvatarPickerFragment__avatar_preview'));
                  if (resolveVectorDrawableMedia(this.model.currentAvatar.key) !== null) {
                    Image(resolveVectorDrawableMedia(this.model.currentAvatar.key)!)
                      .width($r('app.float.avatar_picker_image_width'))
                      .height($r('app.float.avatar_picker_image_width'))
                      .objectFit(ImageFit.Contain)
                      .hitTestBehavior(HitTestMode.None);
                  }
                }
                .width('100%')
                .margin({ top: 24 });
              }
              .width('100%')
              .height(240)
              .justifyContent(FlexAlign.Center);

              Divider()
                .width('100%')
                .height(2)
                .color($r('app.color.signal_inverse_transparent_05'))
                .margin({ top: 32, bottom: 16 });

              Text($r('app.string.VectorAvatarCreationFragment__select_a_color'))
                .width('100%')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.signal_colorOnSurface'))
                .constraintSize({ minHeight: 56 })
                .padding({
                  left: $r('app.float.dsl_settings_gutter'),
                  right: $r('app.float.dsl_settings_gutter'),
                  top: 24,
                  bottom: 12,
                });

              Grid() {
                ForEach(
                  this.model.colorItems(),
                  (item: AvatarColorItemModel) => {
                    this.colorGridItem(item);
                  },
                  (item: AvatarColorItemModel) => `${item.color.code}:${item.selected}`,
                );
              }
              .columnsTemplate(gridDividerColumnsTemplate())
              .columnsGap(GRID_DIVIDER_SPACE_VP)
              .rowsGap(GRID_DIVIDER_SPACE_VP)
              .width('100%')
              .padding({
                left: $r('app.float.dsl_settings_gutter'),
                right: $r('app.float.dsl_settings_gutter'),
                bottom: 80,
              })
              .constraintSize({ minHeight: 160, maxHeight: 326 });
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start);
          }
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.TopStart);
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Start);

        Row() {
          Button($r('app.string.TextAvatarCreationFragment__done'))
            .type(ButtonType.Normal)
            .backgroundColor($r('app.color.signal_colorSecondaryContainer'))
            .fontColor($r('app.color.signal_colorOnSecondaryContainer'))
            .constraintSize({ minHeight: 44 })
            .onClick(() => {
              this.pathStack.pop({ VECTOR: this.model.resultBundle() });
            });
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.End)
        .alignItems(VerticalAlign.Bottom)
        .padding({ right: 16, bottom: 16 })
        .hitTestBehavior(HitTestMode.Transparent);
      }
      .width('100%')
      .height('100%');
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as VectorAvatarCreationPageParams | undefined;
      this.model.initFromParams(params);
    });
  }
}