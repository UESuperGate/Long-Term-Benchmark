import { TagsChipInputField } from './TagsChipInputField';
import { TagSuggestionsList } from './TagSuggestionsList';
import { PrepublishingTagsUiState } from '../../model/PrepublishingTagsPage/PrepublishingTagsModels';

// PrepublishingTagsScreen.kt inside AppThemeM3 { … }
@ComponentV2
export struct PrepublishingTagsContent {
  @Param uiState: PrepublishingTagsUiState = new PrepublishingTagsUiState();
  @Param draftInput: string = '';
  @Param tagsInputId: string = '';
  @Param tagsInputController: TextInputController = new TextInputController();
  @Event onInputChange: (value: string) => void = () => {};
  @Event onImeAdd: () => void = () => {};
  @Event onChipRemove: (tag: string) => void = () => {};
  @Event onBackspaceWhenEmpty: () => void = () => {};
  @Event onSuggestionClick: (suggestion: string) => void = () => {};

  build() {
    Column() {
      Text($r('app.string.prepublishing_tags_description'))
        .width('100%')
        .fontSize(14)
        .lineHeight(20)
        .fontColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.6)

      TagsChipInputField({
        tags: this.uiState.selectedTags,
        input: this.draftInput,
        inputId: this.tagsInputId,
        controller: this.tagsInputController,
        onInputChange: (value: string) => {
          this.onInputChange(value);
        },
        onImeAdd: () => {
          this.onImeAdd();
        },
        onChipRemove: (tag: string) => {
          this.onChipRemove(tag);
        },
        onBackspaceWhenEmpty: () => {
          this.onBackspaceWhenEmpty();
        }
      })
        .margin({ top: $r('app.float.margin_extra_large') })

      if (this.uiState.suggestions.length > 0) {
        TagSuggestionsList({
          suggestions: this.uiState.suggestions,
          onSuggestionClick: (suggestion: string) => {
            this.onSuggestionClick(suggestion);
          }
        })
          .margin({ top: $r('app.float.margin_extra_large') })
      }
    }
    .width('100%')
    .padding($r('app.float.margin_extra_large'))
    .alignItems(HorizontalAlign.Start)
  }
}