import { MainShell } from './MainShell';
import { INTEGRATION_ROUTE_NAMES } from './NavRouteCatalog';

@Entry
@ComponentV2
struct Index {
  private pathStack: NavPathStack = new NavPathStack();
  private readonly routeCatalog: readonly string[] = INTEGRATION_ROUTE_NAMES;

  build() {
    Navigation(this.pathStack) {
      MainShell()
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .hideToolBar(true)
  }
}
