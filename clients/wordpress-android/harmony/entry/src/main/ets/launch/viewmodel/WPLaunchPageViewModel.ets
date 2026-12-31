import { common } from '@kit.AbilityKit';

@ObservedV2
export class WPLaunchPageViewModel {
  @Trace missingRequiredResources: boolean = false;
  @Trace isTaskRoot: boolean = true;
  @Trace launchAction: string = '';
  @Trace launchUri: string = '';

  async probeRequiredResources(context: common.Context): Promise<void> {
    try {
      await context.resourceManager.getMediaContent($r('app.media.brush_stroke').id);
      this.missingRequiredResources = false;
    } catch (_e) {
      this.missingRequiredResources = true;
    }
  }

  setLaunchContext(isTaskRoot: boolean, action?: string, uri?: string): void {
    this.isTaskRoot = isTaskRoot;
    this.launchAction = action ?? '';
    this.launchUri = uri ?? '';
  }
}