import { ApplicationMigrationPageViewModel } from './viewmodel/ApplicationMigrationPageViewModel';

@Builder
export function ApplicationMigrationPageBuilder() {
  ApplicationMigrationPage()
}

@ComponentV2
export struct ApplicationMigrationPage {
  @Local private model: ApplicationMigrationPageViewModel = new ApplicationMigrationPageViewModel();

  build() {
    NavDestination() {
      if (this.model.running) {
        RelativeContainer() {
          Text($r('app.string.ApplicationMigrationActivity__signal_is_updating'))
            .id('migrationText')
            .width('100%')
            .textAlign(TextAlign.Center)
            .fontSize(22)
            .fontColor($r('app.color.signal_colorOnBackground'))
            .alignRules({ center: { anchor: '__container__', align: VerticalAlign.Center } })

          LoadingProgress()
            .margin({ top: 16 })
            .alignRules({
              top: { anchor: 'migrationText', align: VerticalAlign.Bottom },
              middle: { anchor: '__container__', align: HorizontalAlign.Center }
            })
        }
        .width('100%')
        .height('100%')
        .padding(16)
      }
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
  }
}
