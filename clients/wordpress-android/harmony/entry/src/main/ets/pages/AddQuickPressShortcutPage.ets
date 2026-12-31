import { MainTopAppBar } from './components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { AddQuickPressShortcutPageViewModel, QuickPressSite } from './viewmodel/AddQuickPressShortcutPageViewModel';
import { AddQuickPressShortcutActivityDialog } from '../support/components/AddQuickPressShortcutActivityDialog/AddQuickPressShortcutActivityDialog';

interface QuickPressArguments {
  sites?: QuickPressSite[];
}

@Builder
export function AddQuickPressShortcutPageBuilder() {
  AddQuickPressShortcutPage();
}

@ComponentV2
export struct AddQuickPressShortcutPage {
  @Local private viewModel: AddQuickPressShortcutPageViewModel = new AddQuickPressShortcutPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack() {
      Column() {
        MainTopAppBar({
          title: $r('app.string.quickpress_shortcut_activity_label'),
          onNavigationIconClick: () => this.pathStack.pop()
        })
        List() {
          ForEach(this.viewModel.sites, (site: QuickPressSite, index: number) => {
            ListItem() {
              Row() {
                Image(site.iconUrl.length > 0 ? site.iconUrl : $r('app.media.ic_placeholder_blavatar_grey_lighten_20_40dp'))
                  .width(40).height(40).objectFit(ImageFit.Cover)
                Column() {
                  Text(site.name).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(site.url).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontSize(12).fontColor($r('app.color.gray_50'))
                }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 8, right: 8 })
              }.padding(8).width('100%')
              .onClick(() => this.viewModel.selectSite(index))
            }
          }, (site: QuickPressSite) => `${site.id}:${site.name}:${site.url}:${site.iconUrl}`)
        }.width('100%').layoutWeight(1).divider({ strokeWidth: 1 })
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      if (this.viewModel.showShortcutDialog && this.viewModel.selectedIndex >= 0) {
        AddQuickPressShortcutActivityDialog({
          siteName: this.viewModel.sites[this.viewModel.selectedIndex].name,
          onCancel: () => this.viewModel.dismissDialog(),
          onInvalid: () => {
            this.getUIContext().getPromptAction().showToast({ message: $r('app.string.quickpress_add_error') });
          },
          onConfirm: (_name: string) => {
            // TODO(data-layer): persist and pin the shortcut before finishing.
            this.viewModel.dismissDialog();
            this.pathStack.pop();
          }
        }).width('90%')
      }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const args = context.pathInfo.param as QuickPressArguments | undefined;
      // TODO(data-layer): load sites from SiteStore rather than route arguments.
      this.viewModel.setSites(args?.sites ?? []);
      if (this.viewModel.sites.length === 0) {
        this.pathStack.pushPathByName('LoginShell', undefined, () => {
          // TODO(data-layer): reload sites after successful login before deciding whether to finish.
          this.pathStack.pop();
        });
      }
    })
  }
}
