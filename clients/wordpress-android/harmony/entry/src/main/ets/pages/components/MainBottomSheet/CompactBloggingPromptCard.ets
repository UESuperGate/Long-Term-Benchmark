import { tintFilter } from '../../common/IconTint';
import {
  AnswerBloggingPromptItem,
  BloggingPromptAttributionKind,
  MainActionType
} from '../../model/MainBottomSheet/MainBottomSheetModels';

@ComponentV2
export struct CompactBloggingPromptCard {
  @Param item: AnswerBloggingPromptItem = {
    kind: 'prompt',
    actionType: MainActionType.ANSWER_BLOGGING_PROMPT,
    promptTitle: '',
    isAnswered: false,
    promptId: 0,
    attribution: BloggingPromptAttributionKind.NONE
  };
  @Event onAnswer: () => void = () => {};
  @Event onHelp: () => void = () => {};

  build() {
    Column() {
      Column() {
        Row() {
          Image($r('app.media.ic_outline_lightbulb_white_24dp'))
            .width(24).height(24).margin({ right: $r('app.float.margin_small_medium') })
            .supportSvg2(true).colorFilter(tintFilter($r('app.color.chucker_color_on_surface'))).opacity(0.87)
          Text($r('app.string.my_site_blogging_prompt_card_title'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(14)
            .fontColor($r('app.color.chucker_color_on_surface')).opacity(0.87)
        }.width('100%').justifyContent(FlexAlign.Center)
        Text(this.item.promptTitle).width('100%').margin({ top: $r('app.float.margin_large') })
          .maxLines(3).fontSize(16).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
        if (!this.item.isAnswered) {
          Text($r('app.string.my_site_blogging_prompt_card_answer_prompt'))
            .margin({ top: $r('app.float.margin_large') }).fontSize(16).fontColor($r('app.color.colorPrimary'))
            .onClick(() => this.onAnswer())
        }
      }.width('100%').padding($r('app.float.margin_extra_large'))
    }.width('100%')
  }
}