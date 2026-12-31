import { RecordingPanelUIModel } from '../../../support/model/VoiceToContentDialog/VoiceToContentTypes';

/** MicToStopIcon.kt — 100dp circle, mic/stop swap while recording. */
@ComponentV2
export struct MicToStopIcon {
  @Param panel: RecordingPanelUIModel = new RecordingPanelUIModel();
  @Param isRecording: boolean = false;

  private circleColor(): ResourceColor {
    if (!this.panel.isEnabled) {
      return $r('app.color.m3_sys_color_light_on_surface_variant');
    }
    if (!this.isRecording) {
      return $r('app.color.design_default_color_primary');
    }
    return $r('app.color.black');
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width(100)
        .height(100)
        .borderRadius(50)
        .backgroundColor(this.circleColor())
      if (this.isRecording) {
        Image($r('app.media.v2c_stop'))
          .width(48)
          .height(48)
          .fillColor($r('app.color.white'))
      } else {
        Image($r('app.media.ic_mic_none_24'))
          .width(48)
          .height(48)
          .fillColor($r('app.color.white'))
      }
    }
    .width(100)
    .height(100)
    .enabled(this.panel.isEnabled)
    .onClick(() => this.onTap())
  }

  private onTap(): void {
    if (!this.panel.isEnabled) {
      return;
    }
    if (this.panel.hasPermission) {
      if (this.isRecording) {
        this.panel.onStopTap?.();
      } else {
        this.panel.onMicTap?.();
      }
    } else {
      this.panel.onRequestPermission?.();
    }
  }
}