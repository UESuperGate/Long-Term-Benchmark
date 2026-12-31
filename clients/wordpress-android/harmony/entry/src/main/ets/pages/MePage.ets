import { MePage2 } from './MePage2';
import { MainTopAppBar } from './components/DebugSharedPreferenceFlagsPage/MainTopAppBar';

@Builder
export function MePageBuilder() { MePage() }

@ComponentV2
export struct MePage {
  private pathStack: NavPathStack = new NavPathStack();
  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.me_section_screen_title'), onNavigationIconClick: () => this.pathStack.pop() })
        MePage2({ onNavigate: (name: string) => this.pathStack.pushPathByName(name, undefined) }).layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}
