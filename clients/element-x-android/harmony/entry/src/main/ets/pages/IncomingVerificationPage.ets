import { ElementHeaderFooterPage } from '../components/HeaderFooterPage/HeaderFooterPage'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementButton } from '../components/Button/Button'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { tintFilter } from '../components/IconTint'
import { elementTheme } from '../components/ElementTheme'
import { IncomingVerificationPageViewModel, IncomingVerificationService } from './viewmodel/IncomingVerificationPageViewModel'
import { IncomingVerificationData } from './model/IncomingVerificationPage/IncomingVerificationData'
import { VERIFICATION_EMOJI_MEDIA, VERIFICATION_EMOJI_NAMES } from './model/IncomingVerificationPage/EmojiResources'

@Builder
export function IncomingVerificationPageBuilder() { IncomingVerificationPage() }

interface IncomingVerificationParams extends IncomingVerificationData {
  verificationService?: IncomingVerificationService
}

@ComponentV2
export struct IncomingVerificationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: IncomingVerificationPageViewModel = new IncomingVerificationPageViewModel()

  aboutToDisappear(): void { void this.vm.dispose() }

  private title(): Resource {
    if (this.vm.step === 'Initial') return $r('app.string.screen_session_verification_request_title')
    if (this.vm.step === 'Verifying') return this.vm.decimals.length > 0 ?
      $r('app.string.screen_session_verification_compare_numbers_title') :
      $r('app.string.screen_session_verification_compare_emojis_title')
    if (this.vm.step === 'Completed') return $r('app.string.common_verification_complete')
    if (this.vm.step === 'Canceled') return $r('app.string.common_verification_failed')
    return $r('app.string.screen_session_verification_request_failure_title')
  }
  private subtitle(): Resource {
    if (this.vm.step === 'Initial') return this.vm.requestType === 'User' ?
      $r('app.string.screen_session_verification_user_responder_subtitle') :
      $r('app.string.screen_session_verification_request_subtitle')
    if (this.vm.step === 'Verifying') {
      if (this.vm.decimals.length > 0) return $r('app.string.screen_session_verification_compare_numbers_subtitle')
      return this.vm.requestType === 'User' ? $r('app.string.screen_session_verification_compare_emojis_user_subtitle') :
        $r('app.string.screen_session_verification_compare_emojis_subtitle')
    }
    if (this.vm.step === 'Completed') return this.vm.requestType === 'User' ?
      $r('app.string.screen_session_verification_complete_user_subtitle') :
      $r('app.string.screen_session_verification_complete_subtitle')
    return $r('app.string.screen_session_verification_request_failure_subtitle')
  }
  private icon(): Resource {
    if (this.vm.step === 'Initial') return this.vm.requestType === 'User' ?
      $r('app.media.ic_compound_user_profile_solid') : $r('app.media.ic_compound_devices')
    if (this.vm.step === 'Verifying') return $r('app.media.ic_compound_reaction_solid')
    if (this.vm.step === 'Completed') return $r('app.media.ic_compound_check_circle_solid')
    return $r('app.media.ic_compound_warning')
  }
  private goBack(): void {
    if (this.vm.step === 'Initial' && this.vm.isWaiting) this.vm.cancel()
    else if (this.vm.step === 'Verifying' && !this.vm.isWaiting) this.vm.decline()
    else if (this.vm.step !== 'Verifying') this.pathStack.pop()
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.goBack() }) }

  @Builder
  private topBar() {
    ElementTopAppBar({ navigationIcon: () => { this.backButton() } })
  }

  @Builder
  private header() {
    Column({ space: 16 }) {
      Image(this.icon()).width(64).height(64).supportSvg2(true)
        .colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      Text(this.title()).fontSize(24).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.compound_text_primary')).textAlign(TextAlign.Center)
      Text(this.subtitle()).fontSize(16).fontColor($r('app.color.compound_text_secondary'))
        .textAlign(TextAlign.Center)
    }.width('100%').alignItems(HorizontalAlign.Center).padding({ bottom: 16 })
  }

  @Builder
  private sessionDetails() {
    Column({ space: 12 }) {
      Row({ space: 16 }) {
        Image($r('app.media.ic_compound_devices')).width(48).height(48).supportSvg2(true)
        Text(this.vm.deviceDisplayName || this.vm.deviceId)
          .fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
      }.alignItems(VerticalAlign.Center)
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text($r('app.string.screen_session_verification_request_details_timestamp'))
            .fontSize(12).fontColor($r('app.color.compound_text_secondary'))
          Text(this.vm.signInTime).fontSize(14).fontColor($r('app.color.compound_text_primary'))
        }.layoutWeight(2).alignItems(HorizontalAlign.Start)
        Column({ space: 2 }) {
          Text($r('app.string.common_device_id')).fontSize(12)
            .fontColor($r('app.color.compound_text_secondary'))
          Text(this.vm.deviceId).fontSize(14).fontColor($r('app.color.compound_text_primary'))
        }.layoutWeight(5).alignItems(HorizontalAlign.Start)
      }
    }.width('100%').padding(24)
      .border({ width: 1, color: $r('app.color.compound_border_disabled'), radius: 8 })
  }

  @Builder
  private userDetails() {
    Row({ space: 12 }) {
      ElementAvatar({ avatarData: { id: this.vm.userId, name: this.vm.userName,
        url: this.vm.avatarUrl, size: 52 }, avatarType: 'User', forcedAvatarSize: 52 })
      Column({ space: 2 }) {
        Text(this.vm.userName || this.vm.userId).fontSize(17).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary'))
        if (this.vm.userName) {
          Text(this.vm.userId).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        }
      }.alignItems(HorizontalAlign.Start)
    }.width('100%').padding(12).borderRadius(8)
      .backgroundColor($r('app.color.compound_bg_subtle_secondary'))
  }

  @Builder
  private verifyingContent() {
    if (this.vm.decimals.length > 0) {
      Text(this.vm.decimals.join(' · ')).width('100%').textAlign(TextAlign.Center)
        .fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.compound_text_primary'))
        .margin({ top: 32, bottom: 20 })
    } else {
      Grid() {
        ForEach(this.vm.emojis, (number: number, index: number) => {
          GridItem() {
            Column({ space: 16 }) {
              Image(VERIFICATION_EMOJI_MEDIA[number]).width(48).height(48).supportSvg2(true)
              Text(VERIFICATION_EMOJI_NAMES[number]).fontSize(14)
                .fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center)
            }.alignItems(HorizontalAlign.Center).width('100%')
          }
        }, (number: number, index: number) => index + ':' + number)
      }.columnsTemplate('1fr 1fr 1fr 1fr').rowsGap(40).width('100%').margin({ top: 32, bottom: 20 })
    }
  }

  @Builder
  private content() {
    if (this.vm.step === 'Initial') {
      if (this.vm.requestType === 'User') {
        Column() { this.userDetails() }.width('100%').padding({ top: 24 })
      } else {
        Column({ space: 24 }) {
          this.sessionDetails()
          Text($r('app.string.screen_session_verification_request_footer'))
            .fontSize(14).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
            .fontColor($r('app.color.compound_text_primary')).width('100%')
            .padding({ bottom: 16 })
        }.width('100%')
      }
    } else if (this.vm.step === 'Verifying') {
      this.verifyingContent()
    }
  }

  @Builder
  private footer() {
    Column({ space: 8 }) {
      if (this.vm.step === 'Initial') {
        ElementButton({ text: $r('app.string.action_start_verification'), fullWidth: true,
          uiEnabled: !this.vm.isWaiting, showProgress: this.vm.isWaiting,
          uiOnClick: () => this.vm.start() })
        ElementButton({ text: $r('app.string.action_ignore'), fullWidth: true, variant: 'Text',
          uiEnabled: !this.vm.isWaiting, uiOnClick: () => this.pathStack.pop() })
      } else if (this.vm.step === 'Verifying') {
        ElementButton({ text: $r('app.string.screen_session_verification_they_match'), fullWidth: true,
          uiEnabled: !this.vm.isWaiting, showProgress: this.vm.isWaiting,
          uiOnClick: () => this.vm.confirm() })
        ElementButton({ text: $r('app.string.screen_session_verification_they_dont_match'), fullWidth: true,
          variant: 'Text', uiEnabled: !this.vm.isWaiting, uiOnClick: () => this.vm.decline() })
      } else {
        ElementButton({ text: $r('app.string.action_done'), fullWidth: true,
          uiOnClick: () => this.pathStack.pop() })
      }
    }.width('100%')
  }

  build() {
    NavDestination() {
      ElementHeaderFooterPage({ isScrollable: true, topBar: () => { this.topBar() },
        header: () => { this.header() }, content: () => { this.content() },
        footer: () => { this.footer() } })
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const data = ctx.pathInfo.param as IncomingVerificationParams
        if (data && data.deviceId) void this.vm.load(data, data.verificationService)
        else this.vm.step = 'Failed'
      })
      .onBackPressed(() => { this.goBack(); return true })
  }
}
