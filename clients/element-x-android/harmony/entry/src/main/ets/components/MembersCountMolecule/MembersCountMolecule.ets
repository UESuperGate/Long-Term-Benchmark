import { tintFilter } from '../IconTint'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/molecules/MembersCountMolecule.kt
@ComponentV2
export struct ElementMembersCountMolecule {
  @Param memberCount?: number = undefined

  build() {
    Row({ space: 4 }) {
      Image($r('app.media.ic_compound_user_profile')).width(16).height(16).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
      Text(String(this.memberCount ?? 0)).fontColor($r('app.color.compound_text_secondary')).fontSize(14)
    }.padding({ top: 2, bottom: 2, left: 8, right: 8 }).backgroundColor($r('app.color.compound_bg_subtle_secondary')).borderRadius(12)
  }
}
