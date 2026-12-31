import { PublicizeListRowModel } from '../model/PublicizeModels';

@ComponentV2
export struct PublicizeListContent {
  @Param rows: PublicizeListRowModel[] = [];
  @Param showManage: boolean = false;
  @Param showTwitterNotice: boolean = false;
  @Param onService: (serviceId: string) => void = () => {};
  @Param onManage: () => void = () => {};
  @Param onNotice: () => void = () => {};
  @Param onNoticeLink: () => void = () => {};

  build() {
    Column() {
      List() {
        // FOREACH-KEY: publicize service id keys each row
        ForEach(this.rows, (row: PublicizeListRowModel) => {
          ListItem() {
            Row() {
              Text(row.service.label)
                .opacity(row.iconAlpha / 255)
                .layoutWeight(1)
              if (row.connectedUsers.length > 0) {
                Text(row.connectedUsers).fontSize(12)
              }
            }.width('100%').padding(12)
            .onClick(() => { this.onService(row.service.id); })
          }
        }, (row: PublicizeListRowModel) => row.service.id)
      }.layoutWeight(1)
      if (this.showTwitterNotice) {
        Row() {
          Text($r('app.string.sharing_twitter_deprecation_notice_title'))
            .onClick(() => { this.onNotice(); })
          Text($r('app.string.sharing_twitter_deprecation_notice_find_out_more'))
            .fontColor(Color.Green)
            .onClick(() => { this.onNoticeLink(); })
        }.padding(12)
      }
      if (this.showManage) {
        Button($r('app.string.manage')).margin(16).onClick(() => { this.onManage(); })
      }
    }
  }
}