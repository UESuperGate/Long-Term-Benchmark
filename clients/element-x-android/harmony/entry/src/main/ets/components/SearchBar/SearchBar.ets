import { ElementBackButton } from '../BackButton/BackButton'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/SearchBar.kt
@ComponentV2
export struct ElementSearchBar {
  @Param queryState?: Object = undefined
  @Param active?: boolean = undefined
  @Event onActiveChange?: (arg0: boolean) => void
  @Param placeHolderTitle?: string = undefined
  @Param uiEnabled: boolean = true
  @Param showBackButton: boolean = true
  @Param resultState?: Object = undefined
  @Param shape?: Object = undefined
  @Param tonalElevation?: number = undefined
  @Param windowInsets?: Object = undefined
  @Param interactionSource?: Object = undefined
  @Param inactiveBarColors?: Object = undefined
  @Param activeBarColors?: Object = undefined
  @BuilderParam contentPrefix?: () => void
  @BuilderParam contentSuffix?: () => void
  @BuilderParam resultHandler?: () => void

  @Local query: string = ''
  @Event onQueryChange?: (value: string) => void
  build() {
    Column() {
      Row() {
        if (this.showBackButton && this.active) { ElementBackButton({ uiOnClick: () => this.onActiveChange?.(false) }) }
        if (this.contentPrefix) { this.contentPrefix() }
        Search({ value: typeof this.queryState === 'string' ? this.queryState : this.query, placeholder: this.placeHolderTitle ?? $r('app.string.action_search') })
          .layoutWeight(1).enabled(this.uiEnabled).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
          .onFocus(() => this.onActiveChange?.(true)).onChange((value: string) => {
            this.query = value
            this.onQueryChange?.(value)
          })
        if (this.contentSuffix) { this.contentSuffix() }
      }.width('100%').padding({ right: 16 })
      if (this.active && this.resultHandler) { this.resultHandler() }
    }.width('100%')
  }
}
