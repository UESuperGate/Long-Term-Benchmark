import { ApplicationPasswordsListPage2ViewModel } from './viewmodel/ApplicationPasswordsListPage2ViewModel';
import { PasswordItem } from './model/ApplicationPasswordsListPage2/PasswordItem';
import { ApplicationPasswordDetailRouteParams } from '../navigation/CommonRouteParams';

@Builder
export function ApplicationPasswordsListPage2Builder() { ApplicationPasswordsListPage2() }

@ComponentV2
export struct ApplicationPasswordsListPage2 {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: ApplicationPasswordsListPage2ViewModel = new ApplicationPasswordsListPage2ViewModel();

  @Builder
  sortMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.application_password_name_sort') }).onClick(() => { this.vm.sort = 1 })
      MenuItem({ content: $r('app.string.application_password_created_sort') }).onClick(() => { this.vm.sort = 2 })
      MenuItem({ content: $r('app.string.application_password_last_used_sort') }).onClick(() => { this.vm.sort = 3 })
      MenuItem({ content: $r('app.string.ascending') }).onClick(() => { this.vm.ascending = true })
      MenuItem({ content: $r('app.string.descending') }).onClick(() => { this.vm.ascending = false })
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => { this.pathStack.pop() })
          Text($r('app.string.application_password_info_title')).fontSize(22).margin({ left: 24 })
        }.width('100%').height(64).padding({ left: 16, right: 16 })
        Column() {
          Row({ space: 8 }) {
            TextInput({ placeholder: $r('app.string.search'), text: this.vm.query })
              .layoutWeight(1).onChange((value: string) => { this.vm.search(value) })
            Text('⇅').fontSize(24).width(48).height(48).textAlign(TextAlign.Center)
              .bindMenu(this.sortMenu)
          }.width('100%').margin({ bottom: 16 })
          if (this.vm.state === 'loading') {
            Column() { LoadingProgress().width(48).height(48) }
              .layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
          } else if (this.vm.state === 'error' || this.vm.state === 'offline' || this.vm.state === 'empty' || this.vm.state === 'emptySearch') {
            Column() {
              if (this.vm.state === 'empty') {
                Image($r('app.media.img_jetpack_empty_state')).margin({ bottom: 16 })
                Text($r('app.string.dataview_default_empty_message')).fontSize(20).textAlign(TextAlign.Center)
              } else if (this.vm.state === 'emptySearch') {
                Image($r('app.media.img_illustration_empty_results_216dp')).margin({ bottom: 16 })
                Text($r('app.string.subscribers_empty_search')).fontSize(20).textAlign(TextAlign.Center)
              } else if (this.vm.state === 'offline') {
                Text($r('app.string.no_network_title')).fontSize(20)
              } else {
                Text($r('app.string.subscribers_error_title')).fontSize(20)
                Text($r('app.string.error_generic_network')).fontSize(16).margin({ top: 8 })
              }
            }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
          } else {
            List({ space: 4 }) {
              ForEach(this.vm.filtered(), (item: PasswordItem) => {
                ListItem() {
                  Column() {
                    Text(item.name).fontSize(16)
                    Row() {
                      Text($r('app.string.application_password_last_used_label'))
                      Text(item.lastUsed).margin({ left: 4 })
                      Text($r('app.string.application_password_created_label')).margin({ left: 8 })
                      Text(item.created).margin({ left: 4 })
                    }
                  }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
                    .onClick(() => {
                      const detailParams: ApplicationPasswordDetailRouteParams = { uuid: item.uuid };
                      this.pathStack.pushPathByName('ApplicationPasswordsDetailPage', detailParams);
                    })
                }
              }, (item: PasswordItem) => item.uuid + item.name + item.created + item.lastUsed)
            }.layoutWeight(1)
          }
        }.padding(16).layoutWeight(1).width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const params = ctx.pathInfo.param as Record<string, number> | undefined;
        void this.vm.initialize(params?.localSiteId ?? -1);
      })
  }
}
