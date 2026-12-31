import { MainPage } from './MainPage'
import { OverlayCatalog } from './integration/OverlayCatalog'
import { UI_ROUTE_LITERALS } from './integration/UiRouteLiterals'

@Entry
@ComponentV2
struct Index {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private routeCatalogHold: number = UI_ROUTE_LITERALS.length

  build() {
    Navigation(this.pathStack) {
      Stack({ alignContent: Alignment.TopStart }) {
        MainPage({ onNavigate: (name: string) => this.pathStack.pushPathByName(name, null) })
        OverlayCatalog()
      }
      .width('100%')
      .height('100%')
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .hideToolBar(true)
  }
}
