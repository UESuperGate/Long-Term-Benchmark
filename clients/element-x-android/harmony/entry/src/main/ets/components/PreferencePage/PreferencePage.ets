import { ElementBackButton } from '../BackButton/BackButton'
import { ElementTopAppBar } from '../TopAppBar/TopAppBar'
import { elementTheme } from '../ElementTheme'

@ComponentV2
export struct ElementPreferencePage {
  @Param title?: string = undefined
  @Event onBackClick?: () => void
  @BuilderParam content: () => void

  @LocalBuilder
  backIcon() {
    ElementBackButton({ uiOnClick: () => this.onBackClick?.() })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        ElementTopAppBar({ titleStr: this.title, navigationIcon: this.backIcon })
        Scroll() {
          Column() {
            this.content()
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.align(Alignment.TopStart).layoutWeight(1).width('100%')
      }.width('100%').height('100%')
    }.width('100%').height('100%').backgroundColor(elementTheme.canvas())
  }
}
