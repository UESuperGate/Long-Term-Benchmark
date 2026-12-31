import { GiphyPageViewModel } from './viewmodel/GiphyPageViewModel';

@Builder
export function GiphyPageBuilder() {
  GiphyPage()
}

@ComponentV2
export struct GiphyPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private viewModel: GiphyPageViewModel = new GiphyPageViewModel();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => this.pathStack.pop())
          TextInput({ placeholder: $r('app.string.KeyboardPagerFragment_search_giphy'), text: this.viewModel.query })
            .layoutWeight(1)
            .onChange((value: string) => this.viewModel.updateQuery(value))
        }
        .width('100%')
        .backgroundColor($r('app.color.signal_background_primary'))

        Stack({ alignContent: Alignment.Center }) {
          if (this.viewModel.loading) {
            LoadingProgress()
          } else if (this.viewModel.empty) {
            Text($r('app.string.giphy_fragment__nothing_found'))
          }
        }
        .width('100%')
        .layoutWeight(1)
        .padding(5)

        // TODO(data-layer): Supply the converted poweredby_giphy drawable.
        Row().width('100%').height(20).backgroundColor($r('app.color.black'))
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.signal_background_primary'))
    }
    .hideTitleBar(true)
    .onReady((context: NavDestinationContext) => { this.pathStack = context.pathStack; })
  }
}
