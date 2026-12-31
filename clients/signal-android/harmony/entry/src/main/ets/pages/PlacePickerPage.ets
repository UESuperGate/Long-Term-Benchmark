import { PlacePickerPageViewModel } from './viewmodel/PlacePickerPageViewModel';

@Builder
export function PlacePickerPageBuilder() {
  PlacePickerPage();
}

@ComponentV2
export struct PlacePickerPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private model: PlacePickerPageViewModel = new PlacePickerPageViewModel();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        // TODO(data-layer): replace with the interactive map and camera callbacks.
        Column().width('100%').height('100%').backgroundColor($r('app.color.signal_colorBackground'))
        Image($r('app.media.ic_map_marker'))
          .height(47)
          .objectFit(ImageFit.Contain)
          .accessibilityText($r('app.string.PlacePickerActivity_drop_pin'))
          .accessibilityDescription($r('app.string.PlacePickerActivity_drop_pin'))
          .hitTestBehavior(HitTestMode.None)
        if (this.model.sheetVisible) {
          Column() {
            Stack({ alignContent: Alignment.End }) {
              Column() {
                if (this.model.loading) {
                  LoadingProgress()
                } else {
                  Text(this.model.shortAddress).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontColor($r('app.color.signal_text_primary'))
                  Text(this.model.fullAddress).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontColor($r('app.color.signal_text_secondary'))
                }
              }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 16, right: 70, top: 16, bottom: 12 })
              Image($r('app.media.ic_check_24'))
                .width(40).height(40).padding(8).margin(16)
                .backgroundColor($r('app.color.signal_colorPrimary')).borderRadius(20)
                .accessibilityText($r('app.string.PlacePickerActivity_accept_address'))
                .accessibilityDescription($r('app.string.PlacePickerActivity_accept_address'))
                .onClick(() => {
                  // UNWIRED: PlacePickerActivity.java:212 — snapshot and address return need map integration.
                })
            }.width('100%').backgroundColor($r('app.color.signal_colorBackground'))
          }.width('100%').align(Alignment.Bottom)
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
