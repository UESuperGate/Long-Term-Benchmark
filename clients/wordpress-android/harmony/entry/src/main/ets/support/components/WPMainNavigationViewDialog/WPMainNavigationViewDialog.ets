@ComponentV2
struct ReaderDebugResetDialogButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimary'))
        .textCase(TextCase.UpperCase)
        .width('100%')
        .textAlign(TextAlign.Start)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minHeight: 48 })
    .padding({ left: 8, right: 8 })
    .layoutWeight(1)
    .onClick(() => { this.onTap(); })
  }
}

/**
 * Debug-only reader DB reset (WPMainNavigationView.kt:282-291 MaterialAlertDialogBuilder).
 * Trigger: five quick re-taps on Reader tab within 2s when BuildConfig.DEBUG.
 */
@ComponentV2
export struct WPMainNavigationViewDialog {
  @Event onDismiss: () => void = () => {};
  /** Positive: ReaderDatabase.reset(false) + recreate Reader fragment — host wires data layer. */
  @Event onConfirm: () => void = () => {};

  build() {
    Column() {
      Text($r('app.string.reader_debug_reset_reader_database_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 18 })
      Text($r('app.string.reader_debug_reset_reader_database_message'))
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
        .padding({ left: 24, right: 24, top: 16, bottom: 18 })
      Row() {
        ReaderDebugResetDialogButton({
          label: $r('app.string.cancel'),
          onTap: () => { this.onDismiss(); }
        })
        ReaderDebugResetDialogButton({
          label: $r('app.string.ok'),
          onTap: () => {
            // TODO(data-layer): ReaderDatabase.reset(false); recreateReaderFragment() — WPMainNavigationView.kt:288-299
            this.onConfirm();
          }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
      .padding({ top: 2, bottom: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}