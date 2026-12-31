import { PrepublishingToolbar } from './components/PrepublishingAddCategoryPage/PrepublishingToolbar';
import { CategoryNameField } from './components/PrepublishingAddCategoryPage/CategoryNameField';
import { ParentCategorySpinner } from './components/PrepublishingAddCategoryPage/ParentCategorySpinner';
import {
  PrepublishingAddCategoryParams,
  PrepublishingAddCategoryResult
} from './model/PrepublishingAddCategoryPage/PrepublishingAddCategoryModels';
import { PrepublishingAddCategoryPageViewModel } from './viewmodel/PrepublishingAddCategoryPageViewModel';

const CATEGORY_NAME_INPUT_ID: string = 'prepublishing_add_category_name';

@Builder
export function PrepublishingAddCategoryPageBuilder() {
  PrepublishingAddCategoryPage()
}

// PrepublishingAddCategoryFragment.kt, prepublishing_add_category_fragment.xml, add_category.xml
@ComponentV2
export struct PrepublishingAddCategoryPage {
  @Local private vm: PrepublishingAddCategoryPageViewModel = new PrepublishingAddCategoryPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  private nameController: TextInputController = new TextInputController();
  private initialFocusDone: boolean = false;

  private observeViewModel(): void {
    this.vm.onDismissKeyboard = () => this.nameController.stopEditing();
    this.vm.onNavigateBack = (result: PrepublishingAddCategoryResult) => {
      this.pathStack.pop(result);
    };
    this.vm.onMessage = (message: Resource) => {
      // ToastUtils.Duration.SHORT
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 2000 });
    };
  }

  // categoryName.requestFocus() + ActivityUtils.showKeyboard (Fragment.kt:84, 97)
  private focusCategoryName(): void {
    if (this.initialFocusDone) {
      return;
    }
    this.initialFocusDone = true;
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus(CATEGORY_NAME_INPUT_ID);
      } catch (error) {
        console.warn('PrepublishingAddCategoryPage: the category name field could not take focus');
      }
    }, 0);
  }

  // WordPress.PrepubPrimaryButton: 48dp tall with 6dp vertical insets, 4dp corners, all caps
  @Builder
  submitButton() {
    Stack({ alignContent: Alignment.Center }) {
      // Disabled container: colorOnSurface at 12% (secondary_disabled_selector.xml)
      Column()
        .width('100%')
        .height('100%')
        .borderRadius(4)
        .backgroundColor(this.vm.submitButtonEnabled ? $r('app.color.colorPrimary') :
          $r('app.color.chucker_color_on_surface'))
        .opacity(this.vm.submitButtonEnabled ? 1 : 0.12)
        .hitTestBehavior(HitTestMode.None)
      Text($r('app.string.prepublishing_nudges_add_category_button'))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .letterSpacing(1.25)
        .textCase(TextCase.UpperCase)
        .fontColor(this.vm.submitButtonEnabled ? $r('app.color.white') : $r('app.color.chucker_color_on_surface'))
        .opacity(this.vm.submitButtonEnabled ? 1 : 0.38)
    }
    .width('100%')
    .height(36)
    .borderRadius(4)
    // margin_medium (8dp) plus the 6dp button inset
    .margin({ top: 14, bottom: 14 })
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .accessibilityGroup(true)
    .accessibilityText($r('app.string.prepublishing_nudges_add_category_button'))
    .accessibilityDescription($r('app.string.prepublishing_nudges_add_category_button'))
    .accessibilityRole(AccessibilityRoleType.BUTTON)
    .enabled(this.vm.submitButtonEnabled)
    .onClick(() => this.vm.onSubmitButtonClick())
  }

  build() {
    NavDestination() {
      Column() {
        PrepublishingToolbar({
          toolbarTitle: $r('app.string.prepublishing_nudges_toolbar_title_add_categories'),
          onBack: () => this.vm.onBackButtonClick()
        })

        Scroll() {
          // 24dp page padding = 20dp here + 4dp per block; the spinner has -4dp side margins in add_category.xml:47-48
          Column() {
            Column() {
              CategoryNameField({
                value: this.vm.categoryName,
                inputId: CATEGORY_NAME_INPUT_ID,
                controller: this.nameController,
                onValueChange: (value: string) => this.vm.categoryNameUpdated(value)
              })
              // textAppearanceSubtitle1, textColorPrimary
              Text($r('app.string.category_parent'))
                .margin({ top: $r('app.float.margin_large') })
                .fontSize(16)
                .letterSpacing(0.15)
                .fontColor($r('app.color.chucker_color_on_surface'))
                .opacity(0.87)
            }
            .width('100%')
            .padding({ left: 4, right: 4 })
            .alignItems(HorizontalAlign.Start)

            ParentCategorySpinner({
              categories: this.vm.categories,
              selectedPosition: this.vm.selectedParentCategoryPosition,
              onSelect: (position: number) => this.vm.parentCategorySelected(position)
            })

            if (this.vm.submitButtonVisible) {
              Column() {
                this.submitButton()
              }
              .width('100%')
              .padding({ left: 4, right: 4 })
            }
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: $r('app.float.margin_extra_medium_large') })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.TopStart)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    // Bottom sheet surface: white, #2E2E2E in dark mode (colorSurface plus the 8dp elevation overlay)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.observeViewModel();
      this.vm.start(ctx.pathInfo.param as PrepublishingAddCategoryParams | undefined);
    })
    .onShown(() => this.focusCategoryName())
    .onBackPressed(() => {
      this.vm.onDeviceBackPressed();
      return true;
    })
  }
}
