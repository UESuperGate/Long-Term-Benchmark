import {
  PrepublishingBottomSheetParams,
  PublishPost
} from '../../model/PrepublishingBottomSheet/PrepublishingBottomSheetModels';
import { PrepublishingBottomSheetViewModel } from '../../viewmodel/PrepublishingBottomSheetViewModel';

/**
 * post_prepublishing_bottom_sheet.xml — hosts prepublishing child screens in a nested Navigation stack.
 * PrepublishingBottomSheetFragment.kt:62
 */
@ComponentV2
export struct PrepublishingBottomSheet {
  @Param sheetParams: PrepublishingBottomSheetParams | undefined = undefined;
  @Event onDismiss: () => void = () => {};
  @Event onSubmitButtonClicked: (publishPost: PublishPost) => void = () => {};
  @Event onOpenBlogSharing: (siteId: number) => void = () => {};

  @Local private vm: PrepublishingBottomSheetViewModel = new PrepublishingBottomSheetViewModel();
  private sheetPathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.vm.bindPathStack(this.sheetPathStack);
    this.vm.onDismissSheet = () => this.onDismiss();
    this.vm.onSubmitButtonClicked = (publishPost: PublishPost) => this.onSubmitButtonClicked(publishPost);
    this.vm.onOpenBlogSharing = (siteId: number) => this.onOpenBlogSharing(siteId);
    this.vm.start(this.sheetParams);
  }

  /** Call from host bindSheet onWillDismiss / back when stack depth is 1. */
  handleDeviceBack(): boolean {
    return this.vm.handleSheetBackPressed(this.sheetPathStack.size());
  }

  build() {
    Navigation(this.sheetPathStack) {
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .hideToolBar(true)
    .width('100%')
    .constraintSize({ minHeight: this.vm.contentMinHeightRes })
    .visibility(this.vm.sheetVisible ? Visibility.Visible : Visibility.None)
  }
}