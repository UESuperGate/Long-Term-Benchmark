import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { elementTheme } from '../components/ElementTheme'
import { KnockRequest, KnockRequestsPageParams } from './model/KnockRequestsPage/KnockRequest'
import { KnockRequestsPageViewModel } from './viewmodel/KnockRequestsPageViewModel'

@Builder
export function KnockRequestsPageBuilder() { KnockRequestsPage() }

@ComponentV2
export struct KnockRequestsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: KnockRequestsPageViewModel = new KnockRequestsPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private actionTitle(): string {
    switch (this.vm.action) {
      case 'decline': return this.str($r('app.string.screen_knock_requests_list_decline_alert_title'))
      case 'ban': return this.str($r('app.string.screen_knock_requests_list_ban_alert_title'))
      case 'acceptAll': return this.str($r('app.string.screen_knock_requests_list_accept_all_alert_title'))
      default: return ''
    }
  }
  private actionDescription(): string {
    switch (this.vm.action) {
      case 'decline': return this.str($r('app.string.screen_knock_requests_list_decline_alert_description'))
        .replace('%1$s', this.vm.target?.displayName ?? this.vm.target?.userId ?? '')
      case 'ban': return this.str($r('app.string.screen_knock_requests_list_ban_alert_description'))
        .replace('%1$s', this.vm.target?.displayName ?? this.vm.target?.userId ?? '')
      case 'acceptAll': return this.str($r('app.string.screen_knock_requests_list_accept_all_alert_description'))
      default: return ''
    }
  }
  private confirmText(): string {
    switch (this.vm.action) {
      case 'decline': return this.str($r('app.string.screen_knock_requests_list_decline_alert_confirm_button_title'))
      case 'ban': return this.str($r('app.string.screen_knock_requests_list_ban_alert_confirm_button_title'))
      case 'acceptAll': return this.str($r('app.string.screen_knock_requests_list_accept_all_alert_confirm_button_title'))
      default: return ''
    }
  }
  private progressText(): string {
    switch (this.vm.action) {
      case 'accept': return this.str($r('app.string.screen_knock_requests_list_accept_loading_title'))
      case 'decline': return this.str($r('app.string.screen_knock_requests_list_decline_loading_title'))
      case 'ban': return this.str($r('app.string.screen_knock_requests_list_ban_loading_title'))
      case 'acceptAll': return this.str($r('app.string.screen_knock_requests_list_accept_all_loading_title'))
      default: return ''
    }
  }
  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }
  @Builder
  private loadingState() {
    Column({ space: 16 }) {
      LoadingProgress().width(32).height(32)
      Text($r('app.string.screen_knock_requests_list_initial_loading_title'))
        .fontSize(16).fontColor($r('app.color.compound_text_primary'))
    }.width('100%').alignItems(HorizontalAlign.Center)
  }
  @Builder
  private emptyState() {
    ElementIconTitleSubtitleMolecule({
      iconStyle: $r('app.media.ic_compound_ask_to_join'),
      title: this.str($r('app.string.screen_knock_requests_list_empty_state_title')),
      subTitle: this.str($r('app.string.screen_knock_requests_list_empty_state_description'))
    })
  }
  @Builder
  private requestRow(request: KnockRequest) {
    Row({ space: 16 }) {
      ElementAvatar({ avatarData: { id: request.userId, name: request.displayName ?? request.userId,
        url: request.avatarUrl, size: 40 } })
      Column({ space: 4 }) {
        Row({ space: 8 }) {
          Text(request.displayName ?? request.userId).fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.compound_text_primary')).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          if (request.formattedDate) {
            Text(request.formattedDate).fontSize(12).fontColor($r('app.color.compound_text_secondary'))
          }
        }.width('100%')
        if (request.displayName) {
          Text(request.userId).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        if (request.reason) {
          Row() {
            Text(request.reason).fontSize(14).fontColor($r('app.color.compound_text_primary'))
              .maxLines(this.vm.expanded(request.userId) ? 20 : 3)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
            Image(this.vm.expanded(request.userId) ? $r('app.media.ic_compound_chevron_up') :
              $r('app.media.ic_compound_chevron_down')).width(24).height(24)
          }.width('100%').margin({ top: 12 }).onClick(() => this.vm.toggleReason(request.userId))
        }
        if (this.vm.canAccept || this.vm.canDecline) {
          Row({ space: 16 }) {
            if (this.vm.canDecline) {
              Button($r('app.string.action_decline')).layoutWeight(1)
                .backgroundColor($r('app.color.compound_bg_subtle_secondary'))
                .fontColor($r('app.color.compound_text_primary'))
                .onClick(() => this.vm.begin('decline', request))
            }
            if (this.vm.canAccept) {
              Button($r('app.string.action_accept')).layoutWeight(1)
                .onClick(() => this.vm.begin('accept', request))
            }
          }.width('100%').margin({ top: 12 })
        }
        if (this.vm.canBan) {
          Button($r('app.string.screen_knock_requests_list_decline_and_ban_action_title'))
            .width('100%').backgroundColor(Color.Transparent)
            .fontColor($r('app.color.compound_text_critical_primary'))
            .margin({ top: 12 }).onClick(() => this.vm.begin('ban', request))
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }
  @Builder
  private successState() {
    if (this.vm.requests.length === 0) {
      Stack() { this.emptyState() }
        .width('100%').layoutWeight(1).padding({ left: 32, right: 32, top: 48, bottom: 48 })
    } else {
      List() {
        ForEach(this.vm.requests, (request: KnockRequest) => {
          ListItem() {
            Column() {
              this.requestRow(request)
              Divider().width('100%')
            }
          }
        }, (request: KnockRequest) => [request.userId, request.displayName ?? '', request.avatarUrl ?? '',
          request.formattedDate ?? '', request.reason ?? '', String(this.vm.expanded(request.userId))].join(':'))
      }.width('100%').layoutWeight(1)
      if (this.vm.canAcceptAll()) {
        Row() {
          Button($r('app.string.screen_knock_requests_list_accept_all_button_title'))
            .width('100%').backgroundColor($r('app.color.compound_bg_subtle_secondary'))
            .fontColor($r('app.color.compound_text_primary'))
            .onClick(() => this.vm.begin('acceptAll'))
        }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .backgroundColor($r('app.color.compound_bg_canvas_default'))
      }
    }
  }
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str($r('app.string.screen_knock_requests_list_title')),
            navigationIcon: () => { this.backButton() } })
          if (this.vm.state === 'loading') {
            Stack() { this.loadingState() }.width('100%').layoutWeight(1)
          } else if (this.vm.state === 'success') {
            this.successState()
          }
        }.width('100%').height('100%')
        if (this.vm.actionState === 'confirm') {
          ElementConfirmationDialog({ title: this.actionTitle(), content: this.actionDescription(),
            submitText: this.confirmText(), onSubmitClick: () => this.vm.confirm(),
            onDismiss: () => this.vm.reset() })
        }
        if (this.vm.actionState === 'progress') {
          ElementProgressDialog({ text: this.progressText() })
        }
        if (this.vm.actionState === 'error') {
          ElementConfirmationDialog({ title: this.str($r('app.string.common_something_went_wrong')),
            content: this.str($r('app.string.error_unknown')),
            submitText: this.str($r('app.string.action_retry')),
            onSubmitClick: () => this.vm.retry(), onDismiss: () => this.vm.reset() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as KnockRequestsPageParams)
      })
  }
}
