import { CropPageParams, CropPageViewModel } from './viewmodel/CropPageViewModel';

@Builder
export function CropPageBuilder() { CropPage() }

@ComponentV2
export struct CropPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: CropPageViewModel = new CropPageViewModel();

  @Builder
  private controlTab(label: Resource, index: number) {
    Text(label).fontColor(index === this.vm.tab ? $r('app.color.ucrop_color_active_controls_color') :
      $r('app.color.ucrop_color_inactive_controls_color'))
      .layoutWeight(1).textAlign(TextAlign.Center)
      .onClick(() => { this.vm.tab = index; });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.abc_ic_ab_back_material')).width(24).height(24)
            .onClick(() => this.pathStack.pop());
          Text($r('app.string.ucrop_label_edit_photo')).fontSize(20)
            .fontColor($r('app.color.ucrop_color_toolbar_widget')).layoutWeight(1).margin({ left: 16 });
          if (!this.vm.loading && !this.vm.loadFailed) {
            Text($r('app.string.done')).fontColor($r('app.color.ucrop_color_toolbar_widget'))
              .onClick(() => this.vm.save());
          }
        }.height(56).width('100%').padding({ left: 16, right: 16 })
          .backgroundColor($r('app.color.ucrop_color_toolbar'));

        Stack({ alignContent: Alignment.Center }) {
          if (this.vm.inputFilePath.length > 0) {
            Image(this.vm.inputFilePath).objectFit(ImageFit.Contain).width('100%').height('100%')
              .rotate({ angle: this.vm.rotation }).scale({ x: this.vm.scale, y: this.vm.scale })
              .onComplete(() => this.vm.loaded()).onError(() => this.vm.failed());
          }
          if (!this.vm.loading && !this.vm.loadFailed) {
            Column() {
              Row() { Blank().layoutWeight(1); Blank().layoutWeight(1); Blank().layoutWeight(1); }
                .width('100%').layoutWeight(1).border({ width: { bottom: 1 }, color: $r('app.color.ucrop_color_default_crop_grid') });
              Row() { Blank().layoutWeight(1); Blank().layoutWeight(1); Blank().layoutWeight(1); }
                .width('100%').layoutWeight(1).border({ width: { bottom: 1 }, color: $r('app.color.ucrop_color_default_crop_grid') });
              Blank().layoutWeight(1);
            }.width('80%').aspectRatio(this.vm.ratio === 0 ? 1 : this.vm.ratio === 1 ? 3 / 4 :
              this.vm.ratio === 3 ? 3 / 2 : this.vm.ratio === 4 ? 16 / 9 : 1)
              .border({ width: 1, color: $r('app.color.ucrop_color_default_crop_frame') })
              .hitTestBehavior(HitTestMode.None);
          }
          if (this.vm.loading) { LoadingProgress(); }
          if (this.vm.loadFailed) {
            Text($r('app.string.error_cropping_image')).fontColor($r('app.color.ucrop_color_white'))
              .onClick(() => this.vm.retry());
          }
        }.width('100%').layoutWeight(1).backgroundColor($r('app.color.ucrop_color_crop_background'));

        if (!this.vm.loading && !this.vm.loadFailed) {
          Column() {
            if (this.vm.tab === 0) {
              Row() {
                ForEach(['1:1', '3:4', 'ORIGINAL', '3:2', '16:9'], (label: string, index: number) => {
                  Text(label).layoutWeight(1).textAlign(TextAlign.Center)
                    .fontColor(index === this.vm.ratio ? $r('app.color.ucrop_color_active_aspect_ratio') :
                      $r('app.color.ucrop_color_inactive_aspect_ratio'))
                    .onClick(() => { this.vm.ratio = index; });
                }, (label: string) => label);
              }.width('100%').layoutWeight(1);
            } else if (this.vm.tab === 1) {
              Text(`${Math.round(this.vm.rotation)}°`).fontColor($r('app.color.ucrop_color_widget_text'));
              Row() {
                Text('↺').fontSize(24).fontColor($r('app.color.ucrop_color_widget_text'))
                  .onClick(() => { this.vm.rotation = 0; });
                Slider({ value: this.vm.rotation, min: -45, max: 45, step: 1 })
                  .layoutWeight(1).onChange((value: number) => { this.vm.rotation = value; });
                Text('90°').fontColor($r('app.color.ucrop_color_widget_text'))
                  .onClick(() => { this.vm.rotation += 90; });
              }.width('100%').layoutWeight(1);
            } else {
              Text(`${Math.round(this.vm.scale * 100)}%`).fontColor($r('app.color.ucrop_color_widget_text'));
              Slider({ value: this.vm.scale, min: 1, max: 3, step: 0.05 })
                .onChange((value: number) => { this.vm.scale = value; }).layoutWeight(1);
            }
          }.width('100%').height(100).padding({ left: 16, right: 16 })
            .backgroundColor($r('app.color.ucrop_color_widget_background'));
          Row() {
            this.controlTab($r('app.string.ucrop_crop'), 0);
            this.controlTab($r('app.string.ucrop_rotate'), 1);
            this.controlTab($r('app.string.ucrop_scale'), 2);
          }.width('100%').height(56).backgroundColor($r('app.color.ucrop_color_widget_background'));
        }
        if (this.vm.saveFailed) {
          Text($r('app.string.error_failed_to_crop_and_save_image'))
            .fontColor($r('app.color.ucrop_color_white')).onClick(() => { this.vm.saveFailed = false; });
        }
      }.width('100%').height('100%').backgroundColor($r('app.color.ucrop_color_crop_background'));
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.initialize((ctx.pathInfo.param as CropPageParams) ?? {});
    });
  }
}
