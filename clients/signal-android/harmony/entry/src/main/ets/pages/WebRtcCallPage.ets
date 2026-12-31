import { WebRtcCallPageViewModel } from './viewmodel/WebRtcCallPageViewModel'

interface CallPageParams {
  phase?: string
  recipientName?: string
  callStatus?: string
  videoCall?: boolean
  isGroupCall?: boolean
  isCallLink?: boolean
}

@Builder
export function WebRtcCallPageBuilder() {
  WebRtcCallPage()
}

@ComponentV2
export struct WebRtcCallPage {
  @Local vm: WebRtcCallPageViewModel = new WebRtcCallPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  @Builder
  private roundControl(icon: Resource, action: () => void, background: Resource) {
    Button() {
      Image(icon).width(24).height(24).fillColor($r('app.color.white'))
    }
    .width(56).height(56).borderRadius(28)
    .backgroundColor(background)
    .onClick(action)
  }

  @Builder
  private topBar() {
    Row() {
      Image($r('app.media.symbol_arrow_start_24')).width(24).height(24).fillColor($r('app.color.white'))
        .onClick(() => this.pathStack.pop())
      Column() {
        Text(this.vm.recipientName).fontColor($r('app.color.white')).fontSize(18)
        if (this.vm.callStatus.length > 0) {
          Text(this.vm.callStatus).fontColor($r('app.color.white')).fontSize(14).margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 16 })
      Image($r('app.media.symbol_information_24')).width(24).height(24).fillColor($r('app.color.white'))
        .onClick(() => this.vm.infoExpanded = !this.vm.infoExpanded)
    }
    .width('100%').height(64).padding({ left: 16, right: 32 })
  }

  @Builder
  private preJoinContent() {
    Column() {
      this.topBar()
      Column() {
        // TODO(data-layer) Render the recipient's actual avatar.
        Text(this.vm.recipientName.length > 0 ? this.vm.recipientName.substring(0, 1) : '')
          .fontSize(40).fontColor($r('app.color.white'))
      }.width(96).height(96).borderRadius(48).backgroundColor($r('app.color.signal_colorPrimary'))
        .justifyContent(FlexAlign.Center).margin({ top: 8 })
      Text(this.vm.recipientName).fontColor($r('app.color.white')).fontSize(28).margin({ top: 16 })
      if (this.vm.callStatus.length > 0) {
        Text(this.vm.callStatus).fontColor($r('app.color.white')).fontSize(14)
          .margin({ top: 8, left: 16, right: 16 })
      }
      Blank().layoutWeight(1)
      if (!this.vm.cameraEnabled) {
        Column() {
          Image($r('app.media.symbol_video_slash_24')).width(24).height(24).fillColor($r('app.color.white'))
          Text($r('app.string.CallScreenPreJoinOverlay__your_camera_is_off'))
            .fontColor($r('app.color.white')).margin({ top: 8 })
        }.margin({ bottom: 32 })
      }
      if (this.vm.isCallLink) {
        Text($r('app.string.WebRtcCallView__anyone_who_joins_pnp_enabled'))
          .fontColor($r('app.color.signal_colorOnSurface')).textAlign(TextAlign.Center)
          .backgroundColor($r('app.color.signal_colorSurface1'))
          .padding({ left: 16, right: 16, top: 13, bottom: 13 })
          .margin({ left: 16, right: 16, bottom: 16 })
      }
      this.controls()
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private incomingContent() {
    Column() {
      this.topBar()
      Text(this.vm.videoCall ? $r('app.string.WebRtcCallView__signal_video_call') : $r('app.string.WebRtcCallView__signal_call'))
        .fontColor($r('app.color.white')).margin({ top: 22, bottom: 30 })
      Column() {
        Text(this.vm.recipientName.length > 0 ? this.vm.recipientName.substring(0, 1) : '')
          .fontColor($r('app.color.white')).fontSize(34)
      }.width(80).height(80).borderRadius(40).backgroundColor($r('app.color.signal_colorPrimary'))
        .justifyContent(FlexAlign.Center)
      Text(this.vm.recipientName).fontColor($r('app.color.white')).fontSize(28).margin({ top: 16 })
      if (this.vm.callStatus.length > 0) {
        Text(this.vm.callStatus).fontColor($r('app.color.white')).fontSize(14).margin({ top: 8 })
      }
      Blank().layoutWeight(1)
      if (this.vm.videoCall) {
        this.roundControl($r('app.media.symbol_phone_24'), () => this.vm.acceptCall(false), $r('app.color.signal_colorPrimary'))
        Text($r('app.string.WebRtcCallScreen__answer_without_video'))
          .fontColor($r('app.color.white')).margin({ top: 6, bottom: 16 })
      }
      Row() {
        Column() {
          this.roundControl($r('app.media.symbol_phone_down_fill_24'), () => this.vm.endCall(), $r('app.color.signal_colorPrimary'))
          Text($r('app.string.WebRtcCallScreen__decline')).fontColor($r('app.color.white')).margin({ top: 6 })
        }
        Blank().layoutWeight(1)
        Column() {
          this.roundControl($r('app.media.symbol_phone_24'), () => this.vm.acceptCall(this.vm.videoCall), $r('app.color.signal_colorPrimary'))
          Text($r('app.string.WebRtcCallScreen__answer')).fontColor($r('app.color.white')).margin({ top: 6 })
        }
      }.width('100%').padding({ left: 64, right: 64, bottom: 24 })
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private participants() {
    Column() {
      if (this.vm.participantNames.length > 0) {
        ForEach(this.vm.participantNames, (name: string) => {
          Column() {
            Text(name).fontColor($r('app.color.white')).fontSize(22)
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
            .backgroundColor($r('app.color.signal_colorPrimary'))
        }, (name: string) => name)
      } else if (this.vm.cameraEnabled) {
        // TODO(data-layer) The local camera preview replaces this surface.
        Image($r('app.media.symbol_video_24')).width(48).height(48).fillColor($r('app.color.white'))
      } else {
        Image($r('app.media.symbol_video_slash_24')).width(48).height(48).fillColor($r('app.color.white'))
      }
    }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
  }

  @Builder
  private controls() {
    Column() {
      if (this.vm.controlsVisible) {
        Row() {
          this.roundControl($r('app.media.symbol_speaker_24'), () => this.vm.toggleSpeaker(), $r('app.color.signal_colorPrimary'))
          if (this.vm.cameraEnabled) {
            this.roundControl($r('app.media.symbol_video_24'), () => this.vm.toggleCamera(), $r('app.color.signal_colorPrimary'))
          } else {
            this.roundControl($r('app.media.symbol_video_slash_24'), () => this.vm.toggleCamera(), $r('app.color.signal_colorPrimary'))
          }
          if (this.vm.microphoneEnabled) {
            this.roundControl($r('app.media.symbol_mic_24'), () => this.vm.toggleMicrophone(), $r('app.color.signal_colorPrimary'))
          } else {
            this.roundControl($r('app.media.symbol_mic_slash_24'), () => this.vm.toggleMicrophone(), $r('app.color.signal_colorPrimary'))
          }
          if (this.vm.phase === 'connected') {
            this.roundControl($r('app.media.symbol_more_vertical_24'), () => this.vm.overflowVisible = !this.vm.overflowVisible,
              $r('app.color.signal_colorPrimary'))
            this.roundControl($r('app.media.symbol_phone_down_fill_24'), () => this.vm.endCall(), $r('app.color.signal_colorPrimary'))
          }
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
          .padding({ left: 16, right: 16 })
        if (this.vm.phase === 'preJoin') {
          Button($r('app.string.WebRtcCallView__start_call'))
            .onClick(() => this.vm.startCall()).margin({ top: 30 })
        }
      }
    }.width('100%').backgroundColor($r('app.color.signal_colorSurface1'))
      .padding({ top: 16, bottom: 16 })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.vm.phase === 'incoming') {
          this.incomingContent()
        } else if (this.vm.phase === 'preJoin') {
          this.preJoinContent()
        } else {
          Column() {
            this.topBar()
            this.participants()
            if (this.vm.waitingToBeLetIn) {
              Text($r('app.string.WebRtcCallView__waiting_to_be_let_in'))
                .fontColor($r('app.color.signal_colorOnSurface'))
                .backgroundColor($r('app.color.signal_colorSurface1'))
                .padding(16).margin({ bottom: 16 })
            }
            this.controls()
          }
          .width('100%')
          .height('100%')
        }
        if (this.vm.infoExpanded) {
          Column() {
            Text(this.vm.recipientName).fontColor($r('app.color.signal_colorOnSurface'))
            Text(this.vm.callStatus).fontColor($r('app.color.signal_colorOnSurface'))
            Button($r('app.string.CallParticipantSheet__contact_details'))
              .onClick(() => this.pathStack.pushPathByName('ConversationSettingsPage', null))
          }.width('100%').backgroundColor($r('app.color.signal_colorSurface1')).padding(16)
            .margin({ top: 64 })
        }
        if (this.vm.overflowVisible) {
          Column() {
            Button($r('app.string.CallParticipantSheet__contact_details'))
              .onClick(() => this.pathStack.pushPathByName('ConversationSettingsPage', null))
            Button($r('app.string.ConversationSettingsFragment__view_safety_number'))
              .onClick(() => this.pathStack.pushPathByName('VerifyIdentityPage', null))
            Button($r('app.string.CallContextMenu__go_to_chat')).onClick(() => this.pathStack.pop())
          }.width('100%').alignItems(HorizontalAlign.End)
            .backgroundColor($r('app.color.signal_colorSurface1')).padding(16).margin({ top: 64 })
        }
        // OVERLAY: RecaptchaProofBottomSheet, SafetyNumberChangeDialog,
        // EditCallLinkNameDialog and VerifyIdentityActivityDialog are mounted by integration.
      }.width('100%').height('100%').backgroundColor($r('app.color.black'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.black'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as CallPageParams | undefined
      this.vm.phase = params?.phase ?? 'preJoin'
      this.vm.recipientName = params?.recipientName ?? ''
      this.vm.callStatus = params?.callStatus ?? ''
      this.vm.videoCall = params?.videoCall ?? false
      this.vm.isGroupCall = params?.isGroupCall ?? false
      this.vm.isCallLink = params?.isCallLink ?? false
    })
  }
}
