import { ActionableEmptyView } from '../../../siteSettings/components/SiteSettingsTagListPage/ActionableEmptyView';
import { BottomSheetHandleView } from '../../../pages/components/MainBottomSheet/BottomSheetHandleView';
import { ModalLayoutPickerCategoriesSkeleton } from '../../../sites/components/HomePagePickerPage/ModalLayoutPickerCategoriesSkeleton';
import { ModalLayoutPickerLayoutsSkeleton } from '../../../sites/components/HomePagePickerPage/ModalLayoutPickerLayoutsSkeleton';
import { WindowOrientation } from '../../../sites/components/SiteCreationSiteNamePage/WindowOrientation';
import { LayoutCategoryUi } from '../../../sites/model/HomePagePickerPage/LayoutPickerTypes';
import { PreviewThumbnailMode } from '../../model/ModalLayoutPickerDialog/MlpTypes';
import { MlpCategoryChipUi } from '../../model/ModalLayoutPickerDialog/MlpTypes';
import { ModalLayoutPickerDialogViewModel } from '../../viewmodel/ModalLayoutPickerDialogViewModel';
import { MlpCategoryChip } from './MlpCategoryChip';
import { MlpLayoutCategoryRow } from './MlpLayoutCategoryRow';
import { ModalLayoutPickerBottomToolbar } from './ModalLayoutPickerBottomToolbar';
import { ModalLayoutPickerHeaderSection } from './ModalLayoutPickerHeaderSection';
import { ModalLayoutPickerTitlebar } from './ModalLayoutPickerTitlebar';

/**
 * Full-screen bottom sheet from ModalLayoutPickerFragment + modal_layout_picker_fragment.xml.
 * Mount via bindSheet(SheetSize.LARGE) on PagesPage and PagesRsListPage hosts.
 */
@ComponentV2
export struct ModalLayoutPickerDialog {
  @Event onDismiss: () => void = () => {};
  /** template slug, or null for blank page (PageRequest.Blank). */
  @Event onCreatePage: (template: string | null, title: string) => void =
    (_template: string | null, _title: string) => {};
  @Local private vm: ModalLayoutPickerDialogViewModel = new ModalLayoutPickerDialogViewModel();
  @Local private orientation: WindowOrientation = new WindowOrientation();
  @Local private showPreviewModeMenu: boolean = false;

  aboutToAppear(): void {
    this.orientation.start(this.getUIContext());
    this.vm.start(this.orientation.phoneLandscape);
  }

  aboutToDisappear(): void {
    this.orientation.stop();
  }

  private close(): void {
    this.vm.resetAfterDismiss();
    this.onDismiss();
  }

  private createBlankPage(): void {
    this.onCreatePage(null, '');
    this.close();
  }

  private createSelectedPage(): void {
    const template: string | null = this.vm.createPageTemplate();
    const title: string = this.vm.selectedLayoutTitle();
    this.onCreatePage(template, title);
    this.close();
  }

  private selectPreviewMode(mode: PreviewThumbnailMode): void {
    this.showPreviewModeMenu = false;
    this.vm.onPreviewModeChanged(mode);
  }

  @Builder
  private previewModeMenu() {
    Column() {
      Row() {
        Text($r('app.string.web_preview_mobile'))
          .width('100%')
          .padding(16)
          .onClick(() => this.selectPreviewMode('MOBILE'))
      }
      Row() {
        Text($r('app.string.web_preview_tablet'))
          .width('100%')
          .padding(16)
          .onClick(() => this.selectPreviewMode('TABLET'))
      }
    }
    .width($r('app.float.web_preview_mode_popup_width'))
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.layout_picker_background'))
  }

  @Builder
  private blockLayoutPreviewSheet() {
    Column({ space: 12 }) {
      Text($r('app.string.mlp_preview_page'))
        .fontSize($r('app.float.text_sz_large'))
        .fontColor($r('app.color.layout_picker_on_surface'))
        .width('100%')
        .textAlign(TextAlign.Center)
      Text(this.vm.selectedLayoutTitle())
        .fontSize($r('app.float.text_sz_medium'))
        .fontColor($r('app.color.layout_picker_on_surface'))
        .width('100%')
        .textAlign(TextAlign.Center)
      Button($r('app.string.cancel'))
        .width('100%')
        .onClick(() => this.vm.dismissBlockLayoutPreview())
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding($r('app.float.margin_extra_large'))
  }

  build() {
    Column() {
      Column() {
        BottomSheetHandleView()
          .margin({ right: $r('app.float.margin_extra_large') })

        ModalLayoutPickerTitlebar({
          titleVisible: this.vm.isHeaderVisible,
          onBack: () => this.close(),
          onPreviewMode: () => {
            this.vm.onThumbnailModePressed();
            this.showPreviewModeMenu = true;
          }
        })
          .bindMenu(this.showPreviewModeMenu, this.previewModeMenu(), {
            onDisappear: () => {
              this.showPreviewModeMenu = false;
            }
          })

        ModalLayoutPickerHeaderSection({
          titleVisible: !this.vm.isHeaderVisible,
          descriptionVisible: this.vm.isDescriptionVisible
        })

        if (this.vm.phase === 'loading') {
          ModalLayoutPickerCategoriesSkeleton()
        } else if (this.vm.phase === 'content') {
          List() {
            ForEach(this.vm.categoryChips, (chip: MlpCategoryChipUi) => {
              ListItem() {
                MlpCategoryChip({
                  chip: chip,
                  onTap: (slug: string) => this.vm.onCategoryTapped(slug)
                })
              }
            }, (chip: MlpCategoryChipUi) => `${chip.slug}-${chip.selected}`)
          }
          .listDirection(Axis.Horizontal)
          .width('100%')
          .height($r('app.float.mlp_categories_bar_height'))
          .scrollBar(BarState.Off)
          .padding({
            left: $r('app.float.mlp_layout_card_margin_start'),
            right: $r('app.float.mlp_layout_card_margin_end')
          })
        }
      }
      .width('100%')
      .backgroundColor($r('app.color.layout_picker_background'))

      if (this.vm.phase === 'loading') {
        ModalLayoutPickerLayoutsSkeleton()
          .layoutWeight(1)
      } else if (this.vm.phase === 'error') {
        Column() {
          ActionableEmptyView({
            title: this.vm.errorTitleRes,
            subtitle: this.vm.errorSubtitleRes,
            button: $r('app.string.retry'),
            onAction: () => this.vm.onRetryClicked()
          })
        }
        .width('100%')
        .height($r('app.float.mlp_layouts_row_height'))
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.layout_picker_background'))
      } else {
        List() {
          // FOREACH-KEY: layout category slug stable per picker fetch
          ForEach(this.vm.layoutCategories, (category: LayoutCategoryUi) => {
            ListItem() {
              MlpLayoutCategoryRow({
                category: category,
                onLayoutTap: (slug: string) => this.vm.onLayoutTapped(slug)
              })
            }
          }, (category: LayoutCategoryUi) => category.slug)
        }
        .layoutWeight(1)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.Spring)
        .padding({ bottom: $r('app.float.toolbar_content_offset') })
      }

      Column() {
        Image($r('app.media.modal_layout_picker_bottom_shadow'))
          .width('100%')
          .height($r('app.float.mlp_bottom_shadow_height'))
          .objectFit(ImageFit.Fill)
          .hitTestBehavior(HitTestMode.None)

        ModalLayoutPickerBottomToolbar({
          buttons: this.vm.buttons,
          onCreateBlank: () => this.createBlankPage(),
          onCreatePage: () => this.createSelectedPage(),
          onPreview: () => this.vm.onPreviewTapped(),
          onRetry: () => this.vm.onRetryClicked()
        })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.layout_picker_background'))
    .hitTestBehavior(HitTestMode.Transparent)
    // OVERLAY: KtDialog — popup:PreviewModeSelectorPopup.kt@14 (thumbnail preview mode menu partially via bindMenu)
    // OVERLAY: BlockLayoutPreviewDialog — sheet:BlockLayoutPreviewFragment
    .bindSheet(this.vm.showBlockLayoutPreview, this.blockLayoutPreviewSheet(), {
      height: SheetSize.FIT_CONTENT,
      dragBar: true,
      showClose: false,
      backgroundColor: $r('app.color.layout_picker_background'),
      onDisappear: () => {
        this.vm.dismissBlockLayoutPreview();
      }
    })
  }
}