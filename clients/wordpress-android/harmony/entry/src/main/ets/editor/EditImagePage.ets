import { CropPagePopResult, CropPageRouteParams } from '../navigation/CommonRouteParams';
import { EditImageInput, EditImagePageParams, EditImagePageViewModel } from './viewmodel/EditImagePageViewModel';

@Builder
export function EditImagePageBuilder() {
  EditImagePage()
}

@ComponentV2
export struct EditImagePage {
  private pathStack: NavPathStack = new NavPathStack();
  private swiper: SwiperController = new SwiperController();
  @Local private vm: EditImagePageViewModel = new EditImagePageViewModel();
  @Local private cropStarted: boolean = false;

  private finish(): void {
    // PreviewImageFragment.kt:182-188 and PreviewImageViewModel.kt:286-296.
    this.pathStack.pop({ arg_edit_image_data: this.vm.outputPaths() });
  }

  private crop(): void {
    const item = this.vm.items[this.vm.selectedPosition];
    if (item === undefined || !this.vm.editActionsEnabled) { return; }
    const shouldReturnToPreviewScreen = this.vm.items.length > 1;
    // PreviewImageFragment.kt:278-298. Remote URL download still needs the image data layer.
    const cropParams: CropPageRouteParams = {
      inputFilePath: item.highResImgUrl,
      outputFileExtension: item.outputFileExtension,
      shouldReturnToPreviewScreen: shouldReturnToPreviewScreen
    };
    this.pathStack.pushPathByName('CropPage', cropParams, (popInfo) => {
      const result = popInfo.result as CropPagePopResult;
      if (result !== undefined && result.outputFilePath !== undefined) {
        if (shouldReturnToPreviewScreen) {
          this.vm.cropResult(result.outputFilePath);
        } else {
          this.pathStack.pop({ arg_edit_image_data: [{ outputFilePath: result.outputFilePath }] });
        }
      }
    });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.abc_ic_ab_back_material')).width(24).height(24)
            .onClick(() => this.pathStack.pop());
          Blank();
          Image($r('app.media.ic_crop_white_24dp'))
            .width(24).height(24)
            .opacity(this.vm.editActionsEnabled ? 1 : 0.4)
            .onClick(() => this.crop());
        }
        .height(56).width('100%').padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.dark_grey'));

        Swiper(this.swiper) {
          ForEach(this.vm.items, (item: EditImageInput, index: number) => {
            Stack({ alignContent: Alignment.TopStart }) {
              if (item.highResImgUrl.length > 0) {
                Image(this.vm.items[index].previewUrl)
                  .objectFit(ImageFit.Contain)
                  .width('100%').height('100%')
                  .onComplete(() => {
                    this.vm.imageLoaded(index);
                    if (!this.cropStarted && this.vm.items.length === 1 && this.vm.editActionsEnabled &&
                        this.vm.items[0].highResImgUrl.startsWith('file:')) {
                      this.cropStarted = true;
                      this.crop();
                    }
                  })
                  .onError(() => this.vm.imageFailed(index));
              }
              if (this.vm.items[index].progress) {
                LoadingProgress().align(Alignment.Center);
              }
              if (this.vm.items[index].retry) {
                Column() {
                  Image($r('app.media.ic_retry_white_24dp')).width(60).height(60);
                  Text($r('app.string.failed_to_load_image_tap_to_retry'))
                    .fontSize(14).fontWeight(FontWeight.Bold).fontColor($r('app.color.white'))
                    .textAlign(TextAlign.Center).margin({ top: 16 });
                }
                .width('100%').height('100%').justifyContent(FlexAlign.Center)
                .onClick(() => this.vm.retry(index));
              }
            }.width('100%').height('100%');
          }, (item: EditImageInput, index: number) => `${index}-${item.highResImgUrl}`);
        }
        .index(this.vm.selectedPosition)
        .indicator(false)
        .onChange((index: number) => this.vm.select(index))
        .width('100%').layoutWeight(1);

        if (this.vm.thumbnailVisible) {
          Row() {
            Scroll() {
              Row() {
                ForEach(this.vm.items, (item: EditImageInput, index: number) => {
                  Image(this.vm.items[index].lowResImgUrl || item.highResImgUrl)
                    .objectFit(ImageFit.Cover).width(65).height(65)
                    .border({ width: index === this.vm.selectedPosition ? 4 : 0,
                      color: $r('app.color.border_blue') })
                    .margin({ left: 2, right: 2 })
                    .onClick(() => { this.swiper.changeIndex(index); this.vm.select(index); });
                }, (item: EditImageInput, index: number) => `${index}-${item.highResImgUrl}`);
              }
            }.scrollable(ScrollDirection.Horizontal).layoutWeight(1).align(Alignment.Start);
            Button($r('app.string.insert_label_with_count', this.vm.items.length))
              .fontColor($r('app.color.white')).backgroundColor($r('app.color.transparent'))
              .onClick(() => this.finish());
          }
          .width('100%').padding({ left: 16, right: 16 });
        }
      }
      .width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.bg_default'));
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.initialize((ctx.pathInfo.param as EditImagePageParams) ?? {});
    });
  }
}
