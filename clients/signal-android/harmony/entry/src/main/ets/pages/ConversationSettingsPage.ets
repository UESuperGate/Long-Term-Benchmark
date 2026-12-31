import {
  ConversationSettingsKindMock,
  ConversationSettingsPageViewModel
} from './viewmodel/ConversationSettingsPageViewModel'

interface ConversationSettingsArgs {
  recipientId?: string
  groupId?: string
  kind?: string
}

@Builder
export function ConversationSettingsPageBuilder() {
  ConversationSettingsPage()
}

@ComponentV2
export struct ConversationSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: ConversationSettingsPageViewModel = new ConversationSettingsPageViewModel()

  @Builder
  settingsRow(label: Resource, subtitle?: Resource, onTap?: () => void) {
    Row() {
      Column() {
        Text(label)
          .fontSize(16)
          .fontColor($r('app.color.signal_text_primary'))
        if (subtitle !== undefined) {
          Text(subtitle)
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Image($r('app.media.symbol_chevron_right_24'))
        .width(20)
        .height(20)
        .fillColor($r('app.color.signal_text_secondary'))
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => {
      if (onTap) {
        onTap()
      }
    })
  }

  @Builder
  disappearingSettingsRow() {
    Row() {
      Column() {
        Text($r('app.string.ConversationSettingsFragment__disappearing_messages'))
          .fontSize(16)
          .fontColor($r('app.color.signal_text_primary'))
        if (!this.model.disappearingEnabled) {
          Text($r('app.string.ExpireTimerSettingsFragment__off'))
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Image($r('app.media.symbol_chevron_right_24'))
        .width(20)
        .height(20)
        .fillColor($r('app.color.signal_text_secondary'))
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => {
      this.pathStack.pushPathByName('DisappearingMessagesSettingsPage', null)
    })
  }

  @Builder
  soundsSettingsRow() {
    Row() {
      Column() {
        Text($r('app.string.ConversationSettingsFragment__sounds_and_notifications'))
          .fontSize(16)
          .fontColor($r('app.color.signal_text_primary'))
        if (this.model.muted) {
          Text($r('app.string.ConversationSettingsFragment__muted'))
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Image($r('app.media.symbol_chevron_right_24'))
        .width(20)
        .height(20)
        .fillColor($r('app.color.signal_text_secondary'))
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => {
      this.pathStack.pushPathByName('SoundsAndNotificationsSettingsPage', null)
    })
  }

  @Builder
  blockSettingsRow() {
    Row() {
      Text(this.model.isBlocked ?
        $r('app.string.ConversationSettingsFragment__unblock') :
        (this.model.kind === ConversationSettingsKindMock.GROUP ?
          $r('app.string.ConversationSettingsFragment__block_group') :
          $r('app.string.ConversationSettingsFragment__block')))
        .fontSize(16)
        .layoutWeight(1)
      Image($r('app.media.symbol_chevron_right_24'))
        .width(20)
        .height(20)
        .fillColor($r('app.color.signal_text_secondary'))
    }
    .width('100%')
    .constraintSize({ minHeight: 56 })
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }

  @Builder
  callAction(icon: Resource, label: Resource) {
    Column() {
      Image(icon)
        .width(24)
        .height(24)
        .fillColor($r('app.color.signal_colorPrimary'))
      Text(label)
        .fontSize(12)
        .fontColor($r('app.color.signal_text_secondary'))
        .margin({ top: 6 })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      // UNWIRED: ConversationSettingsFragment.kt call bar — WebRTC and recipient data not migrated.
      return
    })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.pathStack.pop()
            })
          Text(this.model.displayName)
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
            .margin({ left: 32, right: 16 })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            Column() {
              Image($r('app.media.ic_avatar_abstract_02'))
                .width(80)
                .height(80)
                .borderRadius(40)
              Text(this.model.displayName)
                .fontSize(22)
                .fontWeight(FontWeight.Medium)
                .margin({ top: 12 })
              if (this.model.kind === ConversationSettingsKindMock.GROUP) {
                Text($r('app.string.ConversationSettingsFragment__see_all'))
                  .fontSize(14)
                  .fontColor($r('app.color.signal_colorPrimary'))
                  .margin({ top: 4 })
              }
            }
            .width('100%')
            .padding({ top: 24, bottom: 16 })
            .alignItems(HorizontalAlign.Center)

            Row() {
              this.callAction($r('app.media.symbol_chat_24'), $r('app.string.ConversationSettingsFragment__message'))
              this.callAction($r('app.media.symbol_phone_24'), $r('app.string.ConversationSettingsFragment__audio'))
              this.callAction($r('app.media.symbol_video_24'), $r('app.string.ConversationSettingsFragment__video'))
              this.callAction($r('app.media.symbol_phone_24'), $r('app.string.ConversationSettingsFragment__call'))
            }
            .width('100%')
            .padding({ left: 8, right: 8, bottom: 16 })

            Divider().color($r('app.color.signal_divider_minor'))

            this.disappearingSettingsRow()
            this.soundsSettingsRow()
            this.settingsRow($r('app.string.ConversationSettingsFragment__contact_details'), undefined, () => {
              // UNWIRED: open system contacts when recipient is a contact.
            })
            this.settingsRow($r('app.string.ConversationSettingsFragment__view_safety_number'), undefined, () => {
              this.pathStack.pushPathByName('VerifyDisplayPage', null)
            })
            if (this.model.kind === ConversationSettingsKindMock.GROUP) {
              this.settingsRow($r('app.string.ConversationSettingsFragment__add_members'))
              this.settingsRow($r('app.string.ConversationSettingsFragment__permissions'))
            }
            this.blockSettingsRow()
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.signal_colorSurface2'))
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const args = ctx.pathInfo.param as ConversationSettingsArgs | undefined
      if (args?.kind === 'group' || args?.groupId) {
        this.model.kind = ConversationSettingsKindMock.GROUP
      } else if (args?.kind === 'note_to_self') {
        this.model.kind = ConversationSettingsKindMock.NOTE_TO_SELF
      }
    })
  }
}