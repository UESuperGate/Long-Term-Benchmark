import { ElementBackButton } from '../BackButton/BackButton'
import { ElementTopAppBar } from '../TopAppBar/TopAppBar'
import { ElementIconTitleSubtitleMolecule } from '../IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementHeaderFooterPage } from '../HeaderFooterPage/HeaderFooterPage'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/pages/FlowStepPage.kt
@ComponentV2
export struct ElementFlowStepPage {
  @Param iconStyle?: Object = undefined
  @Param title?: string = undefined
  @Param isScrollable: boolean = false
  @Event onBackClick?: () => void
  @Param subTitle?: string = undefined
  @BuilderParam buttons?: () => void
  @BuilderParam content?: () => void

  @LocalBuilder
  back() { ElementBackButton({ uiOnClick: () => this.onBackClick?.() }) }
  @LocalBuilder
  bar() { ElementTopAppBar({ navigationIcon: this.back }) }
  @LocalBuilder
  heading() { ElementIconTitleSubtitleMolecule({ title: this.title, subTitle: this.subTitle, iconStyle: this.iconStyle }).margin({ top: 16, bottom: 8 }) }
  @LocalBuilder
  actions() { Column({ space: 8 }) { if (this.buttons) { this.buttons() } }.width('100%').padding({ top: 20 }) }
  build() {
    ElementHeaderFooterPage({ isScrollable: this.isScrollable, topBar: this.bar, header: this.heading, footer: this.actions, content: this.content })
  }
}
