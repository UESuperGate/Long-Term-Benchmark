import { TagInputChip } from './TagInputChip';

// PrepublishingTagsScreen.kt — TagsChipInputField + FlowRow + BasicTextField
const TAGS_FIELD_SENTINEL: string = '\u200B';

@ComponentV2
export struct TagsChipInputField {
  @Param tags: string[] = [];
  @Param input: string = '';
  @Param inputId: string = '';
  @Param controller: TextInputController = new TextInputController();
  @Event onInputChange: (value: string) => void = () => {};
  @Event onImeAdd: () => void = () => {};
  @Event onChipRemove: (tag: string) => void = () => {};
  @Event onBackspaceWhenEmpty: () => void = () => {};

  @Local private fieldText: string = TAGS_FIELD_SENTINEL;

  aboutToAppear(): void {
    this.syncFieldFromInput();
  }

  @Monitor('input')
  syncWhenInputChanges(): void {
    this.syncFieldFromInput();
  }

  private syncFieldFromInput(): void {
    const withoutSentinel: string = this.stripSentinel(this.fieldText);
    if (withoutSentinel !== this.input) {
      this.fieldText = TAGS_FIELD_SENTINEL + this.input;
    }
  }

  private stripSentinel(text: string): string {
    if (text.startsWith(TAGS_FIELD_SENTINEL)) {
      return text.substring(TAGS_FIELD_SENTINEL.length);
    }
    return text;
  }

  private handleTextChange(newValue: string): void {
    if (newValue.startsWith(TAGS_FIELD_SENTINEL)) {
      this.fieldText = newValue;
      this.onInputChange(this.stripSentinel(newValue));
      return;
    }
    if (newValue.length === 0) {
      if (this.fieldText === TAGS_FIELD_SENTINEL) {
        this.onBackspaceWhenEmpty();
      } else {
        this.onInputChange('');
      }
      this.fieldText = TAGS_FIELD_SENTINEL;
      return;
    }
    const restored: string = TAGS_FIELD_SENTINEL + newValue;
    this.fieldText = restored;
    this.onInputChange(newValue);
  }

  build() {
    Column() {
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
        ForEach(this.tags, (tag: string) => {
          TagInputChip({
            tag: tag,
            onRemove: () => {
              this.onChipRemove(tag);
            }
          })
            .margin({ right: $r('app.float.margin_medium'), bottom: $r('app.float.margin_small') })
        }, (tag: string) => tag)

        Stack({ alignContent: Alignment.Start }) {
          if (this.input.length === 0 && this.tags.length === 0) {
            Text($r('app.string.prepublishing_tags_add_hint'))
              .fontSize(16)
              .lineHeight(24)
              .fontColor($r('app.color.chucker_color_on_surface'))
              .opacity(0.6)
              .hitTestBehavior(HitTestMode.None)
          }
          TextInput({ text: this.fieldText, controller: this.controller })
            .id(this.inputId)
            .constraintSize({ minWidth: 120 })
            .height(32)
            .padding(0)
            .margin(0)
            .backgroundColor(Color.Transparent)
            .fontSize(16)
            .lineHeight(24)
            .fontColor($r('app.color.chucker_color_on_surface'))
            .opacity(0.87)
            .caretColor($r('app.color.colorPrimary'))
            .enterKeyType(EnterKeyType.Done)
            .onChange((value: string) => {
              this.handleTextChange(value);
            })
            .onSubmit(() => {
              this.onImeAdd();
            })
        }
        .margin({ bottom: $r('app.float.margin_small') })
      }
      .width('100%')
    }
    .width('100%')
    .padding($r('app.float.margin_medium'))
    .alignItems(HorizontalAlign.Start)
    .borderRadius(4)
    .borderWidth(1)
    .borderColor($r('app.color.chucker_color_on_surface'))
    .onClick(() => {
      try {
        this.getUIContext().getFocusController().requestFocus(this.inputId);
      } catch (error) {
        console.warn('TagsChipInputField: focus request failed');
      }
    })
  }
}