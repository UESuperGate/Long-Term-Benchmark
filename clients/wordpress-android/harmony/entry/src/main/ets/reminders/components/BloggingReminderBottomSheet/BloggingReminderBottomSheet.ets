import { BottomSheetHandleView } from '../../../pages/components/MainBottomSheet/BottomSheetHandleView';
import {
  BloggingReminderBottomSheetParams,
  BloggingRemindersListItem
} from '../../model/BloggingReminderBottomSheet/BloggingRemindersTypes';
import { BloggingReminderBottomSheetViewModel } from '../../viewmodel/BloggingReminderBottomSheetViewModel';
import { BloggingReminderTimePickerDialog } from './BloggingReminderTimePickerDialog';
import { BloggingRemindersListItemView } from './BloggingRemindersListItemView';

// recycler_view_primary_button_bottom_sheet.xml, BloggingReminderBottomSheetFragment.kt:30
@ComponentV2
export struct BloggingReminderBottomSheet {
  @Param sheetParams: BloggingReminderBottomSheetParams | undefined = undefined;
  @Event onDismiss: () => void = () => {};
  @Event onShowBloggingPromptHelp: () => void = () => {};

  @Local private vm: BloggingReminderBottomSheetViewModel = new BloggingReminderBottomSheetViewModel();

  aboutToAppear(): void {
    this.vm.onDismiss = () => this.onDismiss();
    this.vm.onShowBloggingPromptHelp = () => this.onShowBloggingPromptHelp();
    const ctx = this.getUIContext();
    const rm = ctx.getHostContext()?.resourceManager;
    if (rm !== undefined) {
      this.vm.start(this.sheetParams, rm);
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        BottomSheetHandleView()
          .margin({ bottom: $r('app.float.margin_small') })

        Stack({ alignContent: Alignment.Bottom }) {
          List() {
            ForEach(this.vm.uiItems, (item: BloggingRemindersListItem, index: number) => {
              ListItem() {
                BloggingRemindersListItemView({ item: item, itemIndex: index, vm: this.vm })
              }
            }, (item: BloggingRemindersListItem, index: number) => {
              return `${item.kind}-${index}-${item.timeLabel}-${item.promptToggled}-${item.daySelected.join()}`;
            })
          }
          .width('100%')
          .height('100%')
          .scrollBar(BarState.Auto)
          .edgeEffect(EdgeEffect.Spring)
          .alignListItem(ListItemAlign.Start)
          .onScrollIndex((_first: number, _last: number) => {
            this.vm.showBottomShadow = _last < this.vm.uiItems.length - 1;
          })

          if (this.vm.showBottomShadow) {
            Column()
              .width('100%')
              .height($r('app.float.button_container_shadow_height'))
              .linearGradient({
                angle: 180,
                colors: [[$r('app.color.black_translucent_50'), 0], ['#00000000', 1]]
              })
              .hitTestBehavior(HitTestMode.None)
          }
        }
        .width('100%')
        .layoutWeight(1)

        if (this.vm.primaryButton !== null) {
          Column() {
            Button(this.vm.primaryButton.labelRes, { type: ButtonType.Capsule })
              .width('100%')
              .enabled(this.vm.primaryButton.enabled)
              .onClick(() => this.vm.onPrimaryButtonClick())
          }
          .width('100%')
          .padding({
            left: $r('app.float.margin_extra_large'),
            right: $r('app.float.margin_extra_large'),
            top: $r('app.float.margin_extra_large'),
            bottom: $r('app.float.margin_extra_large')
          })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      if (this.vm.timePickerVisible) {
        BloggingReminderTimePickerDialog({ vm: this.vm })
      }
    }
    .width('100%')
  }
}