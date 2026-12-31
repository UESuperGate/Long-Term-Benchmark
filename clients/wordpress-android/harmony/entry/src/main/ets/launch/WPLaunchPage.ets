import { common } from '@kit.AbilityKit';
import { WPLaunchPageViewModel } from './viewmodel/WPLaunchPageViewModel';

interface LaunchParameters {
  missingRequiredResources?: boolean;
  isTaskRoot?: boolean;
  action?: string;
  uri?: string;
}

@Builder
export function WPLaunchPageBuilder() {
  WPLaunchPage()
}

@ComponentV2
export struct WPLaunchPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private viewModel: WPLaunchPageViewModel = new WPLaunchPageViewModel();
  @Local private showMissingDialog: boolean = false;

  private uiContext(): common.UIAbilityContext {
    return getContext(this) as common.UIAbilityContext;
  }

  private async start(params: LaunchParameters | undefined): Promise<void> {
    await this.viewModel.probeRequiredResources(this.uiContext());
    this.viewModel.setLaunchContext(
      params?.isTaskRoot !== false,
      params?.action,
      params?.uri
    );
    if (this.viewModel.missingRequiredResources) {
      this.showMissingDialog = true;
      return;
    }
    if (!this.viewModel.isTaskRoot) {
      this.pathStack.pop();
      return;
    }
    // Expose existing root MainShell task (WPLaunchActivity.kt:30-38 / launchWPMainActivity).
    this.pathStack.clear();
  }

  private closeLaunch(): void {
    this.showMissingDialog = false;
    if (this.pathStack.size() > 0) {
      this.pathStack.pop();
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        // Transparent launch surface — WPLaunchActivity NoDisplay theme.
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const params: LaunchParameters | undefined = context.pathInfo.param as LaunchParameters | undefined;
      this.start(params);
    })
    .bindContentCover(this.showMissingDialog, this.missingSplitsDialog(), {
      modalTransition: ModalTransition.DEFAULT,
      onDisappear: () => this.closeLaunch()
    })
  }

  @Builder
  private missingSplitsDialog() {
    Column({ space: 12 }) {
      Text($r('app.string.missing_splits_dialog_title')).fontSize(20).fontWeight(FontWeight.Medium)
      Text($r('app.string.missing_splits_dialog_message')).fontSize(16)
      Button($r('app.string.missing_splits_dialog_button'))
        .onClick(() => this.closeLaunch())
    }
    .padding(24)
    .backgroundColor($r('app.color.white'))
    .borderRadius(12)
    .width('88%')
  }
}