import { ReaderBlogPage } from '../reader/ReaderBlogPage';
import { ReaderTagPage } from '../reader/ReaderTagPage';

let readerSubsShellSwitch: ((name: string) => void) | undefined;
export function switchReaderSubsShell(name: string): void { readerSubsShellSwitch?.(name); }

@Builder
export function ReaderSubsShellBuilder() {
  ReaderSubsShell()
}

@ComponentV2
export struct ReaderSubsShell {
  @Local active: string = 'ReaderBlogPage';
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    readerSubsShellSwitch = (next: string) => this.switchTo(next);
    
  }

  aboutToDisappear(): void {
    readerSubsShellSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (["ReaderBlogPage","ReaderTagPage"].includes(next)) {
      this.active = next;
    } else {
      this.pathStack.pushPathByName(next, null);
    }
  }

  build() {
    NavDestination() {
      Column() {
      Column() {
        if (this.active === 'ReaderBlogPage') {
          ReaderBlogPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'ReaderTagPage') {
          ReaderTagPage({ onNavigate: (next: string) => this.switchTo(next) })
        }
      }
      .layoutWeight(1)
      .width('100%')
      }
      .width("100%")
      .height("100%")
    }
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const requested: string = String(ctx.pathInfo.param ?? "");
      if (requested) this.switchTo(requested);
    })
    .hideTitleBar(true)
    .backgroundColor($r('app.color.start_window_background'))
  }
}
