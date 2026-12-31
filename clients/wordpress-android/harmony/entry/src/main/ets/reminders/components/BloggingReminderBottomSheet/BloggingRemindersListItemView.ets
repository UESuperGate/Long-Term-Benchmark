import { withAlphaOf } from '../../../pages/common/ThemeColor';
import { tintFilter } from '../../../pages/common/IconTint';
import {
  BloggingRemindersListItem,
  TextSpanPart
} from '../../model/BloggingReminderBottomSheet/BloggingRemindersTypes';
import { BloggingReminderBottomSheetViewModel } from '../../viewmodel/BloggingReminderBottomSheetViewModel';

@ComponentV2
export struct BloggingRemindersListItemView {
  @Param item: BloggingRemindersListItem = new BloggingRemindersListItem('TITLE');
  @Param itemIndex: number = 0;
  @Param vm: BloggingReminderBottomSheetViewModel = new BloggingReminderBottomSheetViewModel();

  build() {
    if (this.item.kind === 'ILLUSTRATION') {
      Column() {
        if (this.item.illustrationMedia !== undefined) {
          Image(this.item.illustrationMedia)
            .width(150)
            .height(150)
            .objectFit(ImageFit.Contain)
        }
      }
      .width('100%')
      .height(130)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    } else if (this.item.kind === 'TITLE') {
      Text(this.item.titleRes ?? $r('app.string.set_your_blogging_reminders_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({
          left: $r('app.float.margin_extra_extra_medium_large'),
          right: $r('app.float.margin_extra_extra_medium_large'),
          bottom: $r('app.float.margin_extra_large')
        })
    } else if (this.item.kind === 'HIGH_EMPHASIS_TEXT' || this.item.kind === 'LOW_EMPHASIS_TEXT') {
      Column() {
        if (this.item.bodySpans !== undefined && this.item.bodySpans.length > 0) {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.item.bodySpans, (part: TextSpanPart, index: number) => {
              Text(part.text)
                .fontSize(16)
                .fontColor($r('app.color.chucker_color_on_surface'))
                .fontWeight(part.bold ? FontWeight.Bold : FontWeight.Regular)
            }, (part: TextSpanPart, index: number) => `span-${index}-${part.text}-${part.bold}`)
          }
          .width('100%')
        } else if (this.item.bodyRes !== undefined) {
          Text(this.item.bodyRes)
            .fontSize(16)
            .fontColor($r('app.color.chucker_color_on_surface'))
            .width('100%')
        }
      }
      .width('100%')
      .opacity(this.item.mediumEmphasisInvisible ? 0 : 1)
      .padding({
        left: $r('app.float.margin_extra_large'),
        right: $r('app.float.margin_extra_large'),
        bottom: $r('app.float.margin_extra_large')
      })
      .alignItems(HorizontalAlign.Start)
    } else if (this.item.kind === 'CAPTION') {
      Text(this.item.captionRes ?? $r('app.string.blogging_reminders_epilogue_caption'))
        .fontSize(14)
        .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({
          left: $r('app.float.margin_extra_large'),
          right: $r('app.float.margin_extra_large'),
          bottom: $r('app.float.margin_extra_large')
        })
    } else if (this.item.kind === 'DAY_BUTTONS') {
      Column() {
        Row() {
          ForEach(this.item.dayLabels.slice(0, 4), (label: string, index: number) => {
            Text(label)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.chucker_color_on_surface'))
              .padding({
                left: $r('app.float.margin_extra_large'),
                right: $r('app.float.margin_extra_large'),
                top: $r('app.float.margin_small'),
                bottom: $r('app.float.margin_small')
              })
              .margin({ right: $r('app.float.margin_medium'), bottom: $r('app.float.margin_medium') })
              .borderRadius(999)
              .backgroundColor(this.item.daySelected[index]
                ? withAlphaOf($r('app.color.chucker_color_on_surface'), 0.12)
                : withAlphaOf($r('app.color.chucker_color_on_surface'), 0.06))
              .onClick(() => this.vm.onDayClick(index))
          }, (label: string, index: number) => `d0-${index}-${label}-${this.item.daySelected[index]}`)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        Row() {
          ForEach([0, 1, 2], (offset: number) => {
            Text(this.item.dayLabels[offset + 4])
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.chucker_color_on_surface'))
              .padding({
                left: $r('app.float.margin_extra_large'),
                right: $r('app.float.margin_extra_large'),
                top: $r('app.float.margin_small'),
                bottom: $r('app.float.margin_small')
              })
              .margin({ right: $r('app.float.margin_medium'), bottom: $r('app.float.margin_medium') })
              .borderRadius(999)
              .backgroundColor(this.item.daySelected[offset + 4]
                ? withAlphaOf($r('app.color.chucker_color_on_surface'), 0.12)
                : withAlphaOf($r('app.color.chucker_color_on_surface'), 0.06))
              .onClick(() => this.vm.onDayClick(offset + 4))
          }, (offset: number) =>
            `d1-${offset + 4}-${this.item.dayLabels[offset + 4]}-${this.item.daySelected[offset + 4]}`)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ top: $r('app.float.blogging_reminders_days_middle_margin') })
      }
      .width('100%')
      .padding({
        top: $r('app.float.blogging_reminders_days_top_margin'),
        bottom: $r('app.float.margin_extra_medium_large')
      })
    } else if (this.item.kind === 'NOTIFICATION_TIME') {
      Column() {
        Divider().color($r('app.color.gray_5')).width('100%')
        Text($r('app.string.blogging_reminders_notification_time'))
          .fontSize(14)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .width('100%')
          .margin({ top: $r('app.float.margin_large') })
        Text(this.item.timeLabel)
          .fontSize(16)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .width('100%')
        Divider()
          .color($r('app.color.gray_5'))
          .width('100%')
          .margin({ top: $r('app.float.margin_large') })
      }
      .width('100%')
      .padding({
        left: $r('app.float.margin_extra_large'),
        right: $r('app.float.margin_extra_large')
      })
      .margin({ top: $r('app.float.margin_extra_large') })
      .alignItems(HorizontalAlign.Start)
      .onClick(() => this.vm.onTimeRowClick())
    } else if (this.item.kind === 'PROMPT_SWITCH') {
      Column() {
        Row() {
          Column({ space: 4 }) {
            Row() {
              Text($r('app.string.blogging_reminders_prompt_title'))
                .fontSize(14)
                .fontColor($r('app.color.chucker_color_on_surface'))
              Row() {
                Image($r('app.media.ic_help_outline_white_24dp'))
                  .width($r('app.float.blogging_reminders_prompt_help_buttons_size'))
                  .height($r('app.float.blogging_reminders_prompt_help_buttons_size'))
                  .supportSvg2(true)
                  .colorFilter(tintFilter($r('app.color.m3_sys_color_light_on_surface_variant')))
              }
              .padding($r('app.float.margin_small'))
              .margin({ left: $r('app.float.margin_small_medium') })
              .onClick(() => this.vm.onPromptHelpClick())
            }
            Text($r('app.string.blogging_reminders_prompt_subtitle'))
              .fontSize(14)
              .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
              .width('100%')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          Toggle({ type: ToggleType.Switch, isOn: this.item.promptToggled })
            .margin({
              left: $r('app.float.margin_extra_large'),
              right: $r('app.float.margin_extra_large')
            })
            .onChange((on: boolean) => {
              if (on !== this.item.promptToggled) {
                this.vm.onPromptSwitchClick();
              }
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: $r('app.float.margin_large') })
        Divider()
          .color($r('app.color.gray_5'))
          .width('100%')
          .margin({ top: $r('app.float.margin_large') })
      }
      .width('100%')
      .margin({ bottom: $r('app.float.margin_extra_extra_medium_large') })
    } else if (this.item.kind === 'TIP') {
      Column() {
        Row() {
          Image($r('app.media.ic_trophy_white_24dp'))
            .width(24)
            .height(24)
            .supportSvg2(true)
            .colorFilter(tintFilter($r('app.color.m3_sys_color_light_on_surface_variant')))
          Column({ space: 8 }) {
            Text(this.item.tipTitleRes ?? $r('app.string.blogging_reminders_tip'))
              .fontSize(14)
              .fontColor($r('app.color.chucker_color_on_surface'))
            Text(this.item.tipMessageRes ?? $r('app.string.blogging_reminders_tip_message'))
              .fontSize(14)
              .fontColor($r('app.color.chucker_color_on_surface'))
          }
          .layoutWeight(1)
          .margin({ left: $r('app.float.margin_large') })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding($r('app.float.margin_large'))
        .borderRadius(12)
        .backgroundColor(withAlphaOf($r('app.color.chucker_color_on_surface'), 0.06))
        .alignItems(VerticalAlign.Top)
      }
      .width('100%')
      .padding({
        left: $r('app.float.margin_extra_large'),
        right: $r('app.float.margin_extra_large')
      })
      .margin({
        top: $r('app.float.margin_extra_large'),
        bottom: $r('app.float.margin_extra_extra_medium_large')
      })
    }
  }
}