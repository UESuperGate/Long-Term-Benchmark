import { StatsWidgetConfigureViewModel } from '../viewmodel/StatsWidgetConfigureViewModel';

@ComponentV2
export struct StatsWidgetColorSelectionDialog {
  @Param vm: StatsWidgetConfigureViewModel = new StatsWidgetConfigureViewModel();
  @Event onPick: (color: string) => void = () => {};

  build() {
    Column({ space: 8 }) {
      Text($r('app.string.stats_widget_select_color')).fontWeight(FontWeight.Bold).padding(16)
      Text($r('app.string.stats_widget_color_light')).padding(12).onClick(() => this.onPick('light'))
      Text($r('app.string.stats_widget_color_dark')).padding(12).onClick(() => this.onPick('dark'))
    }.width('100%')
  }
}