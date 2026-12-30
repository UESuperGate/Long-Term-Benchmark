import { ElementMigrationEntryPoint } from '../MigrationEntryPoint/MigrationEntryPoint'
import { MigrationState } from './DefaultMigrationEntryPointModels'
// Implementation: HomePage
// features/migration/impl/src/main/kotlin/io/element/android/features/migration/impl/DefaultMigrationEntryPoint.kt
@ComponentV2
export struct ElementDefaultMigrationEntryPoint {
  @Param state?: MigrationState = undefined

  build() {
    ElementMigrationEntryPoint({ state: this.state })
  }
}
