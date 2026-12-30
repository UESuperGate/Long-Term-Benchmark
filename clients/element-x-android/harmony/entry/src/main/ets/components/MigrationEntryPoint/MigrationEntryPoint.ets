import { MigrationState } from './MigrationEntryPointModels'
// Implementation: HomePage
// features/migration/api/src/main/kotlin/io/element/android/features/api/MigrationEntryPoint.kt
@ComponentV2
export struct ElementMigrationEntryPoint {
  @Param state?: MigrationState = undefined

  build() {
    Column({ space: 8 }) {
      LoadingProgress().width(40).height(40).color($r('app.color.compound_icon_primary'))
      if (this.state?.migrationAction === 'Loading') {
        Text($r('app.string.common_please_wait')).fontColor($r('app.color.compound_text_primary'))
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center)
  }
}
