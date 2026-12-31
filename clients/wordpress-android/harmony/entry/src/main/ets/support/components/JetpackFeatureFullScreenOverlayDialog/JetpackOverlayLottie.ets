import lottie, { AnimationItem } from '@ohos/lottie';
import { util } from '@kit.ArkTS';

@ComponentV2
export struct JetpackOverlayLottie {
  @Param rawName: string = 'wp2jp_left';
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private item: AnimationItem | null = null;
  private animName: string = 'JetpackFeatureFullScreenOverlayDialog_lottie';

  private loadJson(): object {
    const path = `lottie/${this.rawName}.json`;
    const bytes: Uint8Array = this.getUIContext().getHostContext()!.resourceManager.getRawFileContentSync(path);
    const text: string = new util.TextDecoder('utf-8', { ignoreBOM: true }).decodeToString(bytes);
    return JSON.parse(text) as object;
  }

  private release(): void {
    lottie.destroy(this.animName);
    this.item = null;
  }

  aboutToDisappear(): void {
    this.release();
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(220)
      .onReady(() => {
        this.release();
        this.animName = `JetpackFeatureFullScreenOverlay_${this.rawName}`;
        this.item = lottie.loadAnimation({
          container: this.ctx,
          renderer: 'canvas',
          loop: false,
          autoplay: true,
          animationData: this.loadJson(),
          name: this.animName,
        });
      })
      .onDisAppear(() => this.release())
  }
}