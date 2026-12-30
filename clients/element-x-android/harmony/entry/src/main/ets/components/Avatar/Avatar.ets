import { AvatarData } from './AvatarModels'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/avatar/Avatar.kt
@ComponentV2
export struct ElementAvatar {
  @Param avatarData?: AvatarData = undefined
  @Param avatarType?: Object = undefined
  @Param contentDescription?: string = undefined
  @Param forcedAvatarSize?: number = undefined
  @Param hideImage: boolean = false

  private diameter(): number { return this.forcedAvatarSize ?? this.avatarData?.size ?? 40 }
  build() {
    Stack() {
      Text((this.avatarData?.name || this.avatarData?.id || '?').replace(/^[@#!]/, '').slice(0,1).toUpperCase())
        .fontSize(this.diameter() / 2).fontWeight(FontWeight.Medium).fontColor($r('app.color.compound_text_primary'))
      if (!this.hideImage && this.avatarData?.url) {
        Image(this.avatarData.url).width('100%').height('100%').objectFit(ImageFit.Cover)
      }
    }.width(this.diameter()).height(this.diameter()).backgroundColor($r('app.color.compound_bg_subtle_secondary'))
    .borderRadius(this.avatarType === 'Space' ? this.diameter()/4 : this.diameter()/2).clip(true)
    .accessibilityText(this.contentDescription ?? this.avatarData?.name ?? '').accessibilityDescription(this.contentDescription ?? this.avatarData?.name ?? '')
  }
}
