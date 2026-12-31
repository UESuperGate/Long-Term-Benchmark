import { TermDetailsCard } from './components/TermsDetailPage/TermDetailsCard';
import { TermsCreateParams } from './model/TermsCreatePage/TermsCreateModels';
import { TermsCreatePageViewModel } from './viewmodel/TermsCreatePageViewModel';

@Builder
export function TermsCreatePageBuilder() {
  TermsCreatePage()
}

// TermsDataViewActivity.kt:193-199, 244-285 ShowTermDetailScreen for new term (termId == 0, no delete)
@ComponentV2
export struct TermsCreatePage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: TermsCreatePageViewModel = new TermsCreatePageViewModel();
  @Local private paramsReady: boolean = false;

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 16 }) {
          if (this.paramsReady) {
            TermDetailsCard({
              name: this.vm.name,
              slug: this.vm.slug,
              description: this.vm.description,
              parentId: this.vm.parentId,
              availableParents: this.vm.availableParents,
              showParentField: this.vm.showParentField(),
              onNameChange: (value: string) => { this.vm.updateName(value); },
              onSlugChange: (value: string) => { this.vm.updateSlug(value); },
              onDescriptionChange: (value: string) => { this.vm.updateDescription(value); },
              onParentChange: (parentId: number) => { this.vm.updateParent(parentId); }
            })
            Button({ type: ButtonType.Capsule }) {
              if (this.vm.isSaving) {
                LoadingProgress()
                  .width(24)
                  .height(24)
                  .color($r('app.color.white'))
              } else {
                Text($r('app.string.save'))
                  .fontSize(16)
              }
            }
            .width('100%')
            .height(48)
            .enabled(!this.vm.isSaving)
            .onClick(() => { this.vm.saveTerm(); })
          }
        }
        // INSET-STACKED: TermsDataViewActivity.kt:252-254 screen padding outside card; card inner padding at TermDetailsCard
        .width('100%')
        .padding(16)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .align(Alignment.TopStart)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.onPopAfterSuccess = () => { this.pathStack.pop(); };
      const ok: boolean = this.vm.start(ctx.pathInfo.param as TermsCreateParams);
      if (!ok) {
        this.pathStack.pop();
      } else {
        this.paramsReady = true;
      }
    })
  }
}