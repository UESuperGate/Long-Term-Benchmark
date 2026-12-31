import { TagSuggestionRow } from './components/PostSettingsTagsPage2/TagSuggestionRow';
import { TagsInputField } from './components/PostSettingsTagsPage2/TagsInputField';
import { SiteTagItem, PostSettingsTagsContentParams } from './model/PostSettingsTagsPage2/PostSettingsTagsModels';
import { PostSettingsTagsPage2ViewModel } from './viewmodel/PostSettingsTagsPage2ViewModel';

const TAGS_EDIT_INPUT_ID: string = 'post_settings_tags_edit_text';

// PostSettingsTagsFragment.kt + TagsFragment.java + fragment_post_settings_tags.xml
@ComponentV2
export struct PostSettingsTagsContent {
  @Param initialTags: string = '';
  @Param inputController: TextInputController = new TextInputController();
  @Event onTagsSelected: (value: string) => void = () => {};
  @Local private vm: PostSettingsTagsPage2ViewModel = new PostSettingsTagsPage2ViewModel();
  private initialSeedDone: boolean = false;
  private initialFocusDone: boolean = false;

  aboutToAppear(): void {
    this.vm.onTagsSelected = (value: string) => {
      this.onTagsSelected(value);
    };
    if (this.initialTags.length > 0) {
      this.seedFromInitialTags();
    }
    this.focusTagsField();
  }

  @Monitor('initialTags')
  onInitialTagsChanged(): void {
    if (!this.initialSeedDone) {
      this.applyInitialTagsFromParent();
    } else if (this.initialTags.length > 0) {
      this.vm.setTagsFromArguments(this.initialTags);
    }
  }

  private seedFromInitialTags(): void {
    if (this.initialSeedDone) {
      return;
    }
    if (this.initialTags.length === 0) {
      return;
    }
    this.initialSeedDone = true;
    this.vm.setTagsFromArguments(this.initialTags);
  }

  private applyInitialTagsFromParent(): void {
    this.vm.setTagsFromArguments(this.initialTags.length > 0 ? this.initialTags : null);
    this.initialSeedDone = true;
  }

  // TagsFragment.java:94-96 — requestFocus + showKeyboard
  private focusTagsField(): void {
    if (this.initialFocusDone) {
      return;
    }
    this.initialFocusDone = true;
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus(TAGS_EDIT_INPUT_ID);
      } catch (error) {
        console.warn('PostSettingsTagsContent: tags field could not take focus');
      }
    }, 0);
  }

  dismissKeyboard(): void {
    this.inputController.stopEditing();
  }

  build() {
    Column() {
      Column() {
        TagsInputField({
          value: this.vm.tagsText,
          inputId: TAGS_EDIT_INPUT_ID,
          controller: this.inputController,
          onValueChange: (value: string) => {
            this.vm.handleTextChange(value);
          },
          onEnter: () => {
            this.vm.appendCommaOnEnter();
          }
        })
      }.width('100%').padding($r('app.float.margin_large'))

      List() {
        ForEach(this.vm.filteredTags, (item: SiteTagItem) => {
          ListItem() {
            TagSuggestionRow({
              label: item.name,
              onRowClick: () => {
                this.vm.onSuggestionSelected(item.name);
              }
            })
          }
        }, (item: SiteTagItem) => this.vm.suggestionKey(item) + ':' + this.vm.tagsText)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: $r('app.float.margin_medium') })
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
      .alignListItem(ListItemAlign.Start)
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.design_default_color_surface'))
  }
}

@Builder
export function PostSettingsTagsPage2Builder() {
  PostSettingsTagsPage2()
}

@ComponentV2
export struct PostSettingsTagsPage2 {
  @Local private tags: string = '';
  private pathStack: NavPathStack = new NavPathStack();
  private inputController: TextInputController = new TextInputController();

  build() {
    NavDestination() {
      PostSettingsTagsContent({
        initialTags: this.tags,
        inputController: this.inputController,
        onTagsSelected: (value: string) => {
          this.tags = value;
        }
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.design_default_color_surface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as PostSettingsTagsContentParams;
      if (params !== undefined && params !== null && params.KEY_TAGS !== undefined) {
        this.tags = params.KEY_TAGS as string;
      }
    })
    .onBackPressed(() => {
      this.inputController.stopEditing();
      this.pathStack.pop({ keySelectedTags: this.tags });
      return true;
    })
  }
}