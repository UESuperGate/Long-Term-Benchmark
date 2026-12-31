import { PrepublishingToolbar } from './components/PrepublishingAddCategoryPage/PrepublishingToolbar';
import { PrepublishingCategoryRow } from './components/PrepublishingCategoriesPage/PrepublishingCategoryRow';
import {
  PrepublishingAddCategoryParams,
  PrepublishingAddCategoryResult
} from './model/PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';
import {
  PrepublishingCategoriesListItem,
  PrepublishingCategoriesParams
} from './model/PrepublishingCategoriesPage/PrepublishingCategoriesModels';
import { PrepublishingCategoriesPageViewModel } from './viewmodel/PrepublishingCategoriesPageViewModel';

@Builder
export function PrepublishingCategoriesPageBuilder() {
  PrepublishingCategoriesPage()
}

// PrepublishingCategoriesFragment.kt, prepublishing_categories_fragment.xml
@ComponentV2
export struct PrepublishingCategoriesPage {
  @Local private vm: PrepublishingCategoriesPageViewModel = new PrepublishingCategoriesPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private observeViewModel(): void {
    this.vm.onNavigateHome = () => {
      this.pathStack.pop();
    };
    this.vm.onNavigateAddCategory = (selectedCategoryIds: number[]) => {
      const params: PrepublishingAddCategoryParams = {
        site: this.vm.getSiteId(),
        selectedCategoryIds: selectedCategoryIds
      };
      this.pathStack.pushPathByName('PrepublishingAddCategoryPage', params, (popInfo: PopInfo) => {
        const result = popInfo.result as PrepublishingAddCategoryResult | undefined;
        if (result !== undefined) {
          this.vm.onAddCategoryPageResult(result);
        }
      });
    };
    this.vm.onMessage = (message: Resource) => {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 2000 });
    };
  }

  build() {
    NavDestination() {
      Column() {
        PrepublishingToolbar({
          toolbarTitle: $r('app.string.prepublishing_nudges_toolbar_title_categories'),
          addActionVisible: this.vm.addCategoryActionVisible,
          onBack: () => this.vm.onBackButtonClick(),
          onAddAction: () => this.vm.onAddCategoryClick()
        })

        if (this.vm.progressVisible) {
          Column() {
            LoadingProgress()
              .width('100%')
          }
          .width('100%')
          .padding({
            left: $r('app.float.margin_extra_large'),
            bottom: $r('app.float.margin_medium')
          })
          .alignItems(HorizontalAlign.Start)
        }

        if (this.vm.categoryListVisible) {
          List() {
            ForEach(this.vm.items, (item: PrepublishingCategoriesListItem, index: number) => {
              ListItem() {
                PrepublishingCategoryRow({
                  item: item,
                  onToggle: () => this.vm.toggleCategory(index)
                })
              }
            }, (item: PrepublishingCategoriesListItem) =>
              `${item.categoryNode.categoryId}-${item.categoryNode.level}-${item.categoryNode.name}-${item.checked}`)
          }
          .width('100%')
          .layoutWeight(1)
          .divider({
            strokeWidth: 1,
            color: $r('app.color.chucker_color_on_surface'),
            startMargin: 0,
            endMargin: 0
          })
          .alignListItem(ListItemAlign.Start)
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.observeViewModel();
      const params = ctx.pathInfo.param as PrepublishingCategoriesParams | undefined;
      this.vm.start(params);
      this.vm.initialize(params);
    })
    .onBackPressed(() => {
      this.vm.onDeviceBackPressed();
      return true;
    })
  }
}