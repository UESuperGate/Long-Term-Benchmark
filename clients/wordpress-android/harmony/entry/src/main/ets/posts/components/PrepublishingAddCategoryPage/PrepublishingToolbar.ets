// Shared toolbar of the prepublishing screens: res/layout/prepublishing_toolbar.xml.
// Callers: PrepublishingAddCategoryPage, PrepublishingCategoriesPage, PrepublishingPublishSettingsPage,
// PrepublishingSocialPage, PrepublishingTagsPage. Only PrepublishingCategoriesPage shows the add button
// (PrepublishingCategoriesFragment.kt:156), the others keep the layout default (gone).
@ComponentV2
export struct PrepublishingToolbar {
  // @id/toolbar_title
  @Param toolbarTitle: ResourceStr = '';
  // @id/add_action_button, android:visibility="gone" by default
  @Param addActionVisible: boolean = false;
  // @id/back_button
  @Event onBack: () => void = () => {};
  @Event onAddAction: () => void = () => {};

  build() {
    // ?actionBarSize = 56dp
    Stack({ alignContent: Alignment.Top }) {
      // @id/bottom_sheet_handle: bg_bottom_sheet_handle is colorOnSurface with 4dp corners
      Column()
        .width($r('app.float.bottom_sheet_handle_width'))
        .height($r('app.float.bottom_sheet_handle_height'))
        .margin({ top: $r('app.float.bottom_sheet_handle_margin_top') })
        .borderRadius($r('app.float.bottom_sheet_handle_radius'))
        .backgroundColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.12)
        .hitTestBehavior(HitTestMode.None)

      // Title and buttons share the 48dp band below the handle (8dp..56dp)
      Stack({ alignContent: Alignment.Center }) {
        // textAppearanceHeadline6: 20sp medium, textColorPrimary (colorOnSurface at 87%)
        Text(this.toolbarTitle)
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .letterSpacing(0.15)
          .textAlign(TextAlign.Center)
          .fontColor($r('app.color.chucker_color_on_surface'))
          .opacity(0.87)

        Row() {
          this.actionButton($r('app.media.ic_arrow_left_white_24dp'),
            $r('app.string.prepublishing_nudges_back_button'), () => this.onBack())
          Blank()
          if (this.addActionVisible) {
            this.actionButton($r('app.media.ic_plus_white_24dp'),
              $r('app.string.prepublishing_nudges_add_category_button'), () => this.onAddAction())
          }
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height($r('app.float.min_touch_target_sz'))
      .margin({ top: 8 })

      // @id/top_divider: ?android:attr/listDivider is colorOnSurface at 12%
      Column()
        .width('100%')
        .height(1)
        .margin({ top: 55 })
        .backgroundColor($r('app.color.chucker_color_on_surface'))
        .opacity(0.12)
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .height(56)
  }

  @Builder
  actionButton(icon: Resource, description: Resource, action: () => void) {
    Stack({ alignContent: Alignment.Center }) {
      Image(icon)
        .width(24)
        .height(24)
        .fillColor($r('app.color.prepublishing_toolbar_icon_color'))
    }
    .width($r('app.float.min_touch_target_sz'))
    .height($r('app.float.min_touch_target_sz'))
    .accessibilityGroup(true)
    .accessibilityText(description)
    .accessibilityDescription(description)
    .accessibilityRole(AccessibilityRoleType.BUTTON)
    .onClick(() => action())
  }
}
