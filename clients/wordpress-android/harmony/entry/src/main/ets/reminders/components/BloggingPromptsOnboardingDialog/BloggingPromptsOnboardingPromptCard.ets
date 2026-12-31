/**
 * my_site_blogging_prompt_card.xml subset for onboarding dialog (menu / answer / attribution omitted).
 */
@ComponentV2
export struct BloggingPromptsOnboardingPromptCard {
  @Param promptText: Resource = $r('app.string.blogging_prompts_onboarding_card_prompt');
  @Param showRespondentsRow: boolean = true;

  @Builder
  private cardCoverOverlay() {
    Column()
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
      .hitTestBehavior(HitTestMode.Transparent)
      // CLICK-SINK: card_cover_view — absorb taps on demo prompt card (BloggingPromptsOnboardingDialogFragment.kt:117)
      .onClick(() => {
      })
  }

  @Builder
  private avatarPlaceholder(index: number) {
    Image($r('app.media.bg_oval_placeholder_user_32dp'))
      .width($r('app.float.avatar_sz_extra_small'))
      .height($r('app.float.avatar_sz_extra_small'))
      .borderRadius($r('app.float.avatar_sz_extra_small'))
      .margin({ left: index > 0 ? -8 : 0 })
  }

  build() {
    Column() {
      Text($r('app.string.my_site_blogging_prompt_card_title'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontSize(14)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.87)
        .textAlign(TextAlign.Start)

      Text(this.promptText)
        .width('100%')
        .margin({ top: $r('app.float.margin_extra_large') })
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.87)
        .textAlign(TextAlign.Center)

      if (this.showRespondentsRow) {
        Row() {
          Row() {
            this.avatarPlaceholder(0)
            this.avatarPlaceholder(1)
            this.avatarPlaceholder(2)
          }
          .margin({ top: $r('app.float.margin_small') })

          Text($r('app.string.my_site_blogging_prompt_card_view_answers'))
            .margin({
              left: $r('app.float.margin_large'),
              top: $r('app.float.margin_medium'),
              bottom: $r('app.float.margin_medium')
            })
            .maxLines(4)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontSize(12)
            .fontColor($r('app.color.colorPrimary'))
            .opacity(0.74)
            .layoutWeight(1)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: $r('app.float.my_site_card_row_padding'),
      top: $r('app.float.my_site_card_row_top_padding'),
      right: $r('app.float.my_site_card_row_padding'),
      bottom: $r('app.float.margin_small')
    })
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
    .borderRadius(8)
    .overlay(this.cardCoverOverlay(), { align: Alignment.TopStart })
  }
}