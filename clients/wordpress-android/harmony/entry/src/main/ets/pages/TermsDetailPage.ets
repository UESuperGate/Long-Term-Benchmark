import { TermDetailsCard } from './components/TermsDetailPage/TermDetailsCard';
import { DeleteTermButton } from './components/TermsDetailPage/DeleteTermButton';
import { TermDeleteConfirmDialog } from './components/TermsDetailPage/TermDeleteConfirmDialog';
import { TermsDetailParams } from './model/TermsDetailPage/TermsDetailModels';
import { TermsDetailPageViewModel } from './viewmodel/TermsDetailPageViewModel';

@Builder
export function TermsDetailPageBuilder() {
  TermsDetailPage()
}

// TermsDataViewActivity.kt:184-190, 244-286 ShowTermDetailScreen (activity TopAppBar on TermsDataViewPage host)
@ComponentV2
export struct TermsDetailPage {
  private pathStack: NavPathStack = new NavPathStack();
  private dialogId: number = -1;
  @Local private vm: TermsDetailPageViewModel = new TermsDetailPageViewModel();
  @Local private pageWidth: number = 0;
  @Local private paramsReady: boolean = false;

  private closeDialog(): void {
    if (this.dialogId >= 0) {
      this.getUIContext().getPromptAction().closeCustomDialog(this.dialogId);
      this.dialogId = -1;
    }
  }

  private openDeleteDialog(): void {
    if (this.vm.isDeleting) {
      return;
    }
    this.getUIContext().getPromptAction().openCustomDialog({
      builder: () => { this.deleteDialogContent(); },
      alignment: DialogAlignment.Center,
      autoCancel: true,
      width: Math.min(this.pageWidth - 48, 560),
      cornerRadius: 4,
      backgroundColor: $r('app.color.m3_sys_color_light_surface'),
      backgroundBlurStyle: BlurStyle.NONE
    }).then((id: number) => { this.dialogId = id; }).catch(() => {});
  }

  private confirmDelete(): void {
    this.closeDialog();
    this.vm.deleteTerm();
  }

  @Builder
  private deleteDialogContent() {
    TermDeleteConfirmDialog({
      termName: this.vm.name,
      onCancel: () => { this.closeDialog(); },
      onConfirm: () => { this.confirmDelete(); }
    })
  }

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
              showParent: this.vm.showParentField(),
              onNameChange: (value: string) => { this.vm.name = value; },
              onSlugChange: (value: string) => { this.vm.slug = value; },
              onDescriptionChange: (value: string) => { this.vm.description = value; },
              onParentChange: (id: number) => { this.vm.parentId = id; }
            })
            Button() {
              if (this.vm.isSaving) {
                LoadingProgress()
                  .width(24)
                  .height(24)
                  .color($r('app.color.m3_sys_color_light_on_primary'))
              } else {
                Text($r('app.string.save'))
                  .fontColor($r('app.color.m3_sys_color_light_on_primary'))
              }
            }
            .width('100%')
            .height(40)
            .enabled(!this.vm.isSaving && !this.vm.isDeleting)
            .backgroundColor($r('app.color.m3_sys_color_light_primary'))
            .onClick(() => { this.vm.saveTerm(); })
            if (this.vm.termId !== 0) {
              DeleteTermButton({
                deleteInProgress: this.vm.isDeleting,
                onDeleteTap: () => { this.openDeleteDialog(); }
              })
            }
            if (this.vm.saveError) {
              Text($r('app.string.error_saving_term'))
                .fontSize(14)
                .fontColor($r('app.color.m3_sys_color_light_error'))
            }
            if (this.vm.deleteError) {
              Text($r('app.string.error_deleting_term'))
                .fontSize(14)
                .fontColor($r('app.color.m3_sys_color_light_error'))
            }
          }
        }
        .width('100%')
        .padding(16)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .align(Alignment.TopStart)
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.pageWidth = newValue.width as number;
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.onPopAfterSuccess = () => { this.pathStack.pop(); };
      const ok: boolean = this.vm.start(ctx.pathInfo.param as TermsDetailParams);
      if (!ok) {
        this.pathStack.pop();
      } else {
        this.paramsReady = true;
      }
    })
  }
}