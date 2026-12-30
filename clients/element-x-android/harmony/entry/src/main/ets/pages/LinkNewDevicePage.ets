import { ElementFlowStepPage } from '../components/FlowStepPage/FlowStepPage'
import { ElementButton } from '../components/Button/Button'
import { ElementLoadingButtonAtom } from '../components/LoadingButtonAtom/LoadingButtonAtom'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { LinkNewDevicePageViewModel, LinkNewDeviceService } from './viewmodel/LinkNewDevicePageViewModel'

interface LinkNewDeviceParams { linkService?: LinkNewDeviceService }

@Builder
export function LinkNewDevicePageBuilder() {
  LinkNewDevicePage()
}

@ComponentV2
export struct LinkNewDevicePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: LinkNewDevicePageViewModel = new LinkNewDevicePageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  @Builder
  private buttons() {
    if (this.vm.support === 'loading') {
      ElementLoadingButtonAtom()
    } else if (this.vm.support === 'failure') {
      Text($r('app.string.error_unknown')).fontSize(14)
        .fontColor($r('app.color.compound_text_critical_primary')).textAlign(TextAlign.Center)
      ElementButton({ text: $r('app.string.action_dismiss'), fullWidth: true,
        uiOnClick: () => this.pathStack.pop() })
    } else if (this.vm.support === 'unsupported') {
      ElementButton({ text: $r('app.string.action_dismiss'), fullWidth: true,
        uiOnClick: () => this.pathStack.pop() })
    } else {
      ElementButton({
        text: this.vm.qrCode === 'loading' || this.vm.qrCode === 'ready' ?
          $r('app.string.screen_link_new_device_root_loading_qr_code') :
          $r('app.string.screen_link_new_device_root_mobile_device'),
        leadingIcon: $r('app.media.ic_compound_mobile'), fullWidth: true,
        showProgress: this.vm.qrCode === 'loading' || this.vm.qrCode === 'ready',
        uiEnabled: this.vm.qrCode === 'uninitialized',
        uiOnClick: () => this.vm.selectDevice('Mobile')
      })
      ElementButton({ text: $r('app.string.screen_link_new_device_root_desktop_computer'),
        leadingIcon: $r('app.media.ic_compound_computer'), fullWidth: true,
        uiEnabled: this.vm.qrCode === 'uninitialized',
        uiOnClick: () => this.vm.selectDevice('Desktop') })
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementFlowStepPage({
          title: this.vm.support === 'unsupported' ?
            this.str($r('app.string.screen_link_new_device_error_not_supported_title')) :
            this.str($r('app.string.screen_link_new_device_root_title')),
          subTitle: this.vm.support === 'unsupported' ?
            this.str($r('app.string.screen_link_new_device_error_not_supported_subtitle')) : undefined,
          iconStyle: this.vm.support === 'unsupported' ?
            $r('app.media.ic_compound_error_solid') : $r('app.media.ic_compound_devices'),
          onBackClick: () => this.pathStack.pop(), buttons: () => { this.buttons() }
        })
        if (this.vm.qrCode === 'failure') {
          ElementErrorDialog({ content: this.vm.errorMessage || this.str($r('app.string.error_unknown')),
            onSubmit: () => this.vm.closeError() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as LinkNewDeviceParams
        void this.vm.initialize(params?.linkService)
      })
  }
}
