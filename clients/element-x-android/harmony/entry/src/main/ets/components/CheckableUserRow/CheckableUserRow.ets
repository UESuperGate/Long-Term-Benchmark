import { ElementMatrixUserRow } from '../MatrixUserRow/MatrixUserRow'
import { MatrixUser } from '../MatrixUserRow/MatrixUserRowModels'
// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/CheckableUserRow.kt
@ComponentV2
export struct ElementCheckableUserRow {
  @Param checked?: boolean = undefined
  @Event onCheckedChange?: (arg0: boolean) => void
  @Param data?: Object = undefined
  @Param uiEnabled: boolean = true

  build() {
    Row({ space: 4 }) {
      Checkbox().select(this.checked ?? false).onChange((flag: boolean) => this.onCheckedChange?.(flag))
      ElementMatrixUserRow({ matrixUser: this.data as MatrixUser }).layoutWeight(1)
    }.width('100%').enabled(this.uiEnabled).onClick(() => this.onCheckedChange?.(!this.checked))
  }
}
