import { PrepublishingToolbar } from './components/PrepublishingAddCategoryPage/PrepublishingToolbar';
import { PrepublishingTagsContent } from './components/PrepublishingTagsPage/PrepublishingTagsContent';
import { PrepublishingTagsParams } from './model/PrepublishingTagsPage/PrepublishingTagsModels';
import { PrepublishingTagsPageViewModel } from './viewmodel/PrepublishingTagsPageViewModel';

const PREPUBLISHING_TAGS_INPUT_ID: string = 'prepublishing_tags_input';

@Builder
export function PrepublishingTagsPageBuilder() {
  PrepublishingTagsPage()
}

// PrepublishingTagsFragment.kt, prepublishing_tags_fragment.xml, PrepublishingTagsScreen.kt
@ComponentV2
export struct PrepublishingTagsPage {
  @Local private vm: PrepublishingTagsPageViewModel = new PrepublishingTagsPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  private tagsInputController: TextInputController = new TextInputController();
  private initialFocusDone: boolean = false;

  private observeViewModel(): void {
    this.vm.onDismissKeyboard = () => {
      this.tagsInputController.stopEditing();
    };
    this.vm.onNavigateHome = () => {
      this.pathStack.pop();
    };
  }

  private commitDraftInput(): void {
    this.vm.onTagAdded(this.vm.draftInput.trim());
  }

  private focusTagInput(): void {
    if (this.initialFocusDone) {
      return;
    }
    this.initialFocusDone = true;
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus(PREPUBLISHING_TAGS_INPUT_ID);
      } catch (error) {
        console.warn('PrepublishingTagsPage: the tags field could not take focus');
      }
    }, 0);
  }

  build() {
    NavDestination() {
      Column() {
        PrepublishingToolbar({
          toolbarTitle: $r('app.string.prepublishing_nudges_toolbar_title_tags'),
          onBack: () => {
            this.vm.handleBackNavigation();
          }
        })

        Scroll() {
          PrepublishingTagsContent({
            uiState: this.vm.uiState,
            draftInput: this.vm.draftInput,
            tagsInputId: PREPUBLISHING_TAGS_INPUT_ID,
            tagsInputController: this.tagsInputController,
            onInputChange: (value: string) => {
              this.vm.onRawTextInput(value);
            },
            onImeAdd: () => {
              this.commitDraftInput();
            },
            onChipRemove: (tag: string) => {
              this.vm.onTagRemoved(tag);
            },
            onBackspaceWhenEmpty: () => {
              this.vm.onLastTagRemoved();
            },
            onSuggestionClick: (suggestion: string) => {
              this.vm.onTagAdded(suggestion);
            }
          })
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
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.observeViewModel();
      this.vm.start(ctx.pathInfo.param as PrepublishingTagsParams | undefined);
    })
    .onShown(() => {
      this.focusTagInput();
    })
    .onBackPressed(() => {
      this.vm.handleBackNavigation();
      return true;
    })
    .onDisAppear(() => {
      this.vm.onPageDisappear();
    })
  }
}