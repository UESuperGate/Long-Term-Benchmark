import { ElementAvatar } from '../Avatar/Avatar'
import { ReactionSummaryState } from './ReactionSummaryViewModels'

export interface Summary { key: string; names: string[] }
// Implementation: MessagesPage
// features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/reactionsummary/ReactionSummaryView.kt
@ComponentV2
export struct ElementReactionSummaryView {
  @Param state?: ReactionSummaryState = undefined

  @Local page: number = 0
  private items(): Summary[] { return Array.isArray(this.state?.target) ? this.state?.target as Summary[] : [] }
  build() {
    Column({ space: 12 }) {
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.items(), (entry: Summary, index: number) => {
            Text(entry.key + (entry.names.length > 1 ? ' ' + entry.names.length : '')).fontSize(16)
              .padding({ top: 8, bottom: 8, left: 12, right: 12 }).borderRadius(20)
              .backgroundColor(index === this.page ? $r('app.color.compound_bg_action_primary_rest') : $r('app.color.compound_bg_subtle_secondary'))
              .fontColor(index === this.page ? $r('app.color.compound_text_on_solid_primary') : $r('app.color.compound_text_primary'))
              .onClick(() => { this.page = index })
          }, (entry: Summary) => JSON.stringify(entry))
        }
      }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).padding(12)
      Swiper() {
        ForEach(this.items(), (entry: Summary) => {
          List() {
            ForEach(entry.names, (name: string) => {
              ListItem() {
                Row({ space: 12 }) {
                  ElementAvatar({ avatarData: { id: name, name: name, size: 32 } })
                  Text(name).fontSize(16).fontColor($r('app.color.compound_text_primary'))
                }.height(56).padding({ left: 16, right: 16 })
              }
            }, (name: string) => name)
          }
        }, (entry: Summary) => JSON.stringify(entry))
      }.index(this.page).loop(false).indicator(false).onChange((index) => { this.page = index }).layoutWeight(1)
    }.width('100%').height('100%')
  }
}
