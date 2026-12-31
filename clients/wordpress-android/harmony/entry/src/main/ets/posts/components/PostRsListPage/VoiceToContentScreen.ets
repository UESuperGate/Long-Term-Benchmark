import { VoiceToContentDialogViewModel } from '../../../support/viewmodel/VoiceToContentDialogViewModel';
import {
  ErrorUiModel,
  HeaderUIModel,
  RecordingPanelUIModel,
  RecordingUpdate,
  SecondaryHeaderUIModel,
  VoiceToContentUiState
} from '../../../support/model/VoiceToContentDialog/VoiceToContentTypes';
import { MicToStopIcon } from './MicToStopIcon';
import { VoiceToContentWaveform } from './VoiceToContentWaveform';

/**
 * VoiceToContentScreen.kt — scrollable bottom sheet content; shared by PostRsListPage and VoiceToContentDialog.
 */
@ComponentV2
export struct VoiceToContentScreen {
  @Require @Param vm: VoiceToContentDialogViewModel;
  /** Integrate: bindSheet dismissOnOutsideTouch when false during recording (fragment isCancelableOutsideTouch). */
  @Param outsideTouchCancelable: boolean = true;

  build() {
    Scroll() {
      Column() {
        VoiceToContentView({
          state: this.vm.state,
          recordingUpdate: this.vm.recordingUpdate,
          isRecording: this.vm.isRecording
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .align(Alignment.TopStart)
    .backgroundColor($r('app.color.background_color'))
    .opacity(this.outsideTouchCancelable ? 1.0 : 0.999)
  }
}

@ComponentV2
struct VoiceToContentView {
  @Param state: VoiceToContentUiState = new VoiceToContentUiState();
  @Param recordingUpdate: RecordingUpdate = new RecordingUpdate();
  @Param isRecording: boolean = false;

  build() {
    Column() {
      if (this.state.uiStateType === 'processing') {
        VtcProcessingView({ state: this.state })
      } else if (this.state.uiStateType === 'error') {
        VtcErrorView({ state: this.state })
      } else {
        VtcHeader({ header: this.state.header })
        if (this.state.secondaryHeader !== null) {
          VtcSecondaryHeader({
            model: this.state.secondaryHeader as SecondaryHeaderUIModel,
            recordingUpdate: this.recordingUpdate
          })
        }
        VtcRecordingPanel({
          state: this.state,
          recordingUpdate: this.recordingUpdate,
          isRecording: this.isRecording
        })
      }
    }
    .width('100%')
    .padding(16)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.background_color'))
  }
}

@ComponentV2
struct VtcHeader {
  @Param header: HeaderUIModel = new HeaderUIModel();

  build() {
    Row() {
      Text(this.header.labelRes)
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .layoutWeight(1)
        .textAlign(TextAlign.Start)
      Image($r('app.media.ic_close_filled'))
        .width(48)
        .height(48)
        .padding(12)
        .onClick(() => this.header.onClose())
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
  }
}

@ComponentV2
struct VtcSecondaryHeader {
  @Param model: SecondaryHeaderUIModel = new SecondaryHeaderUIModel();
  @Param recordingUpdate: RecordingUpdate = new RecordingUpdate();

  build() {
    Row() {
      if (this.model.isLabelVisible) {
        Text(this.model.labelRes)
          .fontSize(16)
          .margin({ right: 8 })
      }
      if (this.model.isProgressIndicatorVisible) {
        LoadingProgress().width(20).height(20)
      } else if (this.model.isTimeElapsedVisible) {
        Text(this.formatTime())
          .fontSize(16)
      } else {
        Text(this.model.requestsAvailable)
          .fontSize(16)
      }
    }
    .width('100%')
    .margin({ bottom: 16 })
    .alignItems(VerticalAlign.Center)
  }

  private formatTime(): string {
    const remaining = this.recordingUpdate.remainingTimeInSeconds;
    if (remaining < 0) {
      return this.defaultTime(this.model.timeMaxDurationInSeconds);
    }
    const minutes = Math.floor(remaining / 60);
    const seconds = remaining % 60;
    return `${this.pad(minutes)}:${this.pad(seconds)}`;
  }

  private defaultTime(maxSec: number): string {
    if (maxSec <= 0) {
      return '00:00';
    }
    const total = maxSec - 1;
    return `${this.pad(Math.floor(total / 60))}:${this.pad(total % 60)}`;
  }

  private pad(n: number): string {
    return n < 10 ? `0${n}` : `${n}`;
  }
}

@ComponentV2
struct VtcProcessingView {
  @Param state: VoiceToContentUiState = new VoiceToContentUiState();

  build() {
    Column() {
      VtcHeader({ header: this.state.header })
      LoadingProgress()
        .width(100)
        .height(100)
        .margin({ top: 16 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }
}

@ComponentV2
struct VtcErrorView {
  @Param state: VoiceToContentUiState = new VoiceToContentUiState();

  build() {
    Column() {
      VtcHeader({ header: this.state.header })
      Text((this.state.errorPanel ?? new ErrorUiModel()).errorMessageRes)
        .fontSize(16)
        .margin({ top: 16 })
      if ((this.state.errorPanel ?? new ErrorUiModel()).allowRetry) {
        Image($r('app.media.ic_refresh_filled'))
          .width(48)
          .height(48)
          .padding(12)
          .onClick(() => {
            this.state.errorPanel?.onRetryTap?.();
          })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }
}

@ComponentV2
struct VtcRecordingPanel {
  @Param state: VoiceToContentUiState = new VoiceToContentUiState();
  @Param recordingUpdate: RecordingUpdate = new RecordingUpdate();
  @Param isRecording: boolean = false;

  build() {
    if (this.state.recordingPanel !== null) {
      Column() {
        Row() {
          Column() {
            if (this.state.recordingPanel.isEligibleForFeature) {
              VoiceToContentWaveform({ recordingUpdate: this.recordingUpdate })
                .padding(24)
            } else if (this.state.uiStateType === 'ineligible_for_feature') {
              VtcIneligible({ panel: this.state.recordingPanel })
            }
            MicToStopIcon({ panel: this.state.recordingPanel, isRecording: this.isRecording })
            Text(this.state.recordingPanel.actionLabelRes)
              .fontSize(16)
              .fontColor(this.state.recordingPanel.isEnabled ?
                $r('app.color.design_default_color_on_surface') :
                $r('app.color.m3_sys_color_light_on_surface_variant'))
              .margin({ top: 16 })
            Blank().height(16)
          }
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
    }
  }
}

@ComponentV2
struct VtcIneligible {
  @Param panel: RecordingPanelUIModel = new RecordingPanelUIModel();

  build() {
    Column() {
      Text(this.panel.ineligibleMessageRes)
        .fontSize(16)
        .textAlign(TextAlign.Center)
      if (this.panel.upgradeUrl !== null && (this.panel.upgradeUrl ?? '').length > 0) {
        Row() {
          Text(this.panel.upgradeMessageRes)
            .fontSize(16)
            .fontColor($r('app.color.design_default_color_primary'))
          Image($r('app.media.ic_external_white_24dp'))
            .width(16)
            .height(16)
            .margin({ left: 4 })
            .fillColor($r('app.color.design_default_color_primary'))
        }
        .justifyContent(FlexAlign.Start)
        .margin({ top: 8 })
        .onClick(() => {
          if (this.panel.upgradeUrl !== null) {
            this.panel.onLinkTap?.(this.panel.upgradeUrl as string);
          }
        })
      }
      Blank().height(8)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }
}