import { PublicizeListContent } from './components/PublicizeListContent';
import { PublicizeListPage2ViewModel } from './viewmodel/PublicizeListPage2ViewModel';

@ComponentV2
export struct PublicizeListPage2 {
  @Param hostVm: PublicizeListPage2ViewModel = new PublicizeListPage2ViewModel();
  @Event onService: (serviceId: string) => void;
  @Event onManage: () => void;
  @Event onNotice: () => void;
  @Event onNoticeLink: () => void;

  build() {
    Column() {
      if (this.hostVm.state === 'loading' || this.hostVm.state === 'emptyOnline') {
        LoadingProgress().width(48).height(48)
        Text(this.hostVm.state === 'emptyOnline' ? $r('app.string.loading') : '').margin({ top: 8 })
      } else if (this.hostVm.state === 'emptyOffline') {
        Text($r('app.string.no_network_title')).fontSize(18)
        Text($r('app.string.no_network_message')).margin({ top: 8 })
      } else {
        PublicizeListContent({
          rows: this.hostVm.rows,
          showManage: this.hostVm.showManage,
          showTwitterNotice: this.hostVm.showTwitterNotice,
          onService: (id: string) => { this.onService(id); },
          onManage: () => { this.onManage(); },
          onNotice: () => { this.onNotice(); },
          onNoticeLink: () => { this.onNoticeLink(); }
        })
      }
    }.width('100%').height('100%')
  }
}