import { AvatarColorPickerItem } from './components/VectorAvatarCreationPage/AvatarColorPickerItem';
import { AvatarColorItemModel } from './model/VectorAvatarCreationPage/AvatarTypes';
import { backgroundColorStringForCode, foregroundColorStringForCode } from './model/VectorAvatarCreationPage/AvatarsCatalog';
import { TextAvatarCreationPageParams } from './model/TextAvatarCreationPage/TextAvatarTypes';
import { TextAvatarCreationPageViewModel } from './viewmodel/TextAvatarCreationPageViewModel';

@Builder
export function TextAvatarCreationPageBuilder() {
  TextAvatarCreationPage();
}

@ComponentV2
export struct TextAvatarCreationPage {
  @Local private model: TextAvatarCreationPageViewModel = new TextAvatarCreationPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  private textInputController: TextInputController = new TextInputController();
  private colorGridRevealTimer: number = -1;

  private revealColorGridAfterKeyboard(): void {
    if (this.colorGridRevealTimer >= 0) {
      clearTimeout(this.colorGridRevealTimer);
    }
    this.colorGridRevealTimer = setTimeout(() => {
      this.model.onKeyboardHiddenWhileOnColorTab();
      this.colorGridRevealTimer = -1;
    }, 250);
  }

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

  @Builder
  tabLabel(index: number, label: Resource) {
    Column({ space: 0 }) {
      Text(label)
        .fontSize(14)
        .fontColor(this.model.selectedTabIndex === index ?
          $r('app.color.signal_colorOnSurface') : $r('app.color.signal_colorOnSurfaceVariant'))
        .fontWeight(this.model.selectedTabIndex === index ? FontWeight.Bold : FontWeight.Regular)
        .textAlign(TextAlign.Center)
        .width('100%')
        .padding({ top: 12, bottom: 12 });
      if (this.model.selectedTabIndex === index) {
        Column()
          .width(48)
          .height(2)
          .backgroundColor($r('app.color.signal_inverse_primary'));
      } else {
        Blank().height(2);
      }
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      if (index === 0) {
        this.model.selectTextTab();
        this.textInputController.caretPosition(this.model.currentAvatar.text.length);
      } else {
        this.model.selectColorTab();
        this.getUIContext().getFocusController().clearFocus();
        this.revealColorGridAfterKeyboard();
      }
    });
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Row() {
            Image($r('app.media.symbol_arrow_start_24'))
              .width(24)
              .height(24)
              .accessibilityDescription($r('app.string.DefaultTopAppBar__navigate_up_content_description'))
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

          Row() {
            this.tabLabel(0, $r('app.string.TextAvatarCreationFragment__text'));
            this.tabLabel(1, $r('app.string.TextAvatarCreationFragment__color'));
          }
          .width('100%')
          .alignItems(VerticalAlign.Top);

          Divider()
            .width('100%')
            .height(2)
            .color($r('app.color.transparent_black_05'))
            .margin({ top: -1 });

          Scroll() {
            Column() {
              Column() {
                Stack({ alignContent: Alignment.Center }) {
                  Column()
                    .width($r('app.float.avatar_picker_image_width'))
                    .height($r('app.float.avatar_picker_image_width'))
                    .borderRadius('50%')
                    .backgroundColor(backgroundColorStringForCode(this.model.currentAvatar.color.code))
                    .accessibilityDescription($r('app.string.AvatarPickerFragment__avatar_preview'));
                  TextInput({
                    text: this.model.currentAvatar.text,
                    controller: this.textInputController,
                  })
                    .width($r('app.float.avatar_picker_image_width'))
                    .height($r('app.float.avatar_picker_image_width'))
                    .backgroundColor(Color.Transparent)
                    .fontSize(this.model.previewTextSize())
                    .fontWeight(FontWeight.Medium)
                    .fontColor(foregroundColorStringForCode(this.model.currentAvatar.color.code))
                    .caretColor(foregroundColorStringForCode(this.model.currentAvatar.color.code))
                    .textAlign(TextAlign.Center)
                    .maxLength(3)
                    .enabled(this.model.textInputEnabled)
                    .enterKeyType(EnterKeyType.Next)
                    .onChange((value: string) => {
                      if (this.model.hasBoundFromViewModel) {
                        this.model.setText(value.toUpperCase());
                      }
                    })
                    .onSubmit(() => {
                      this.model.selectColorTab();
                      this.getUIContext().getFocusController().clearFocus();
                      this.revealColorGridAfterKeyboard();
                    });
                }
                .width('100%')
                .margin({ top: 24 });
              }
              .width('100%')
              .height(240)
              .justifyContent(FlexAlign.Center);

              if (this.model.showColorGrid) {
                Grid() {
                  ForEach(
                    this.model.colorItems(),
                    (item: AvatarColorItemModel) => {
                      this.colorGridItem(item);
                    },
                    (item: AvatarColorItemModel) => `${item.color.code}:${item.selected}`,
                  );
                }
                .columnsTemplate('1fr 1fr 1fr 1fr')
                .columnsGap(16)
                .rowsGap(16)
                .width('100%')
                .margin({ top: 24 })
                .padding({
                  left: $r('app.float.dsl_settings_gutter'),
                  right: $r('app.float.dsl_settings_gutter'),
                  bottom: 80,
                })
                .constraintSize({ minHeight: 160, maxHeight: 326 });
              } else {
                Blank().height(80);
              }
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

        Stack({ alignContent: Alignment.BottomEnd }) {
          Button($r('app.string.TextAvatarCreationFragment__done'))
            .type(ButtonType.Capsule)
            .backgroundColor($r('app.color.signal_colorPrimary'))
            .fontColor($r('app.color.signal_colorOnPrimary'))
            .constraintSize({ minHeight: 48 })
            .margin({ right: 16, bottom: 16 })
            .onClick(() => {
              this.pathStack.pop({ text: this.model.resultBundle() });
            });
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.Transparent);
      }
      .width('100%')
      .height('100%');
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as TextAvatarCreationPageParams | undefined;
      this.model.initFromParams(params);
      this.textInputController.caretPosition(this.model.currentAvatar.text.length);
    });
  }
}