import { ApplicationPasswordDetailParams } from './model/ApplicationPasswordsDetailPage/ApplicationPasswordDetailModels';
import { ApplicationPasswordsDetailPageViewModel } from './viewmodel/ApplicationPasswordsDetailPageViewModel';

interface ApplicationPasswordDetailRowArgs {
  label: Resource;
  value: string;
}

interface ApplicationPasswordDetailRowResourceArgs {
  label: Resource;
  value: Resource;
}

@Builder
export function ApplicationPasswordsDetailPageBuilder() {
  ApplicationPasswordsDetailPage()
}

@ComponentV2
export struct ApplicationPasswordsDetailPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: ApplicationPasswordsDetailPageViewModel = new ApplicationPasswordsDetailPageViewModel();

  @Builder
  detailRow(args: ApplicationPasswordDetailRowArgs) {
    Row() {
      Text(args.label)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_secondary'))
        .layoutWeight(3)
      Text(args.value)
        .fontSize(16)
        .fontColor($r('sys.color.font_primary'))
        .layoutWeight(7)
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  detailRowResource(args: ApplicationPasswordDetailRowResourceArgs) {
    Row() {
      Text(args.label)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('sys.color.font_secondary'))
        .layoutWeight(3)
      Text(args.value)
        .fontSize(16)
        .fontColor($r('sys.color.font_primary'))
        .layoutWeight(7)
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Top)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹')
            .fontSize(30)
            .onClick(() => { this.pathStack.pop() })
          Text(this.vm.title.length > 0 ? this.vm.title : $r('app.string.application_password_info_title'))
            .fontSize(22)
            .margin({ left: 24 })
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .height(64)
        .justifyContent(FlexAlign.Start)
        .padding({ left: 16, right: 16 })
        if (this.vm.found) {
          Scroll() {
            Column({ space: 16 }) {
              Column({ space: 12 }) {
                this.detailRow({ label: $r('app.string.application_password_name_label'), value: this.vm.name })
                this.detailRow({ label: $r('app.string.application_password_created_label'), value: this.vm.created })
                if (this.vm.lastUsedNever) {
                  this.detailRowResource({
                    label: $r('app.string.application_password_last_used_label'),
                    value: $r('app.string.application_password_never_used')
                  })
                } else {
                  this.detailRow({
                    label: $r('app.string.application_password_last_used_label'),
                    value: this.vm.lastUsed
                  })
                }
                if (this.vm.lastIpMissing) {
                  this.detailRowResource({
                    label: $r('app.string.application_password_last_ip_label'),
                    value: $r('app.string.application_password_no_ip')
                  })
                } else {
                  this.detailRow({
                    label: $r('app.string.application_password_last_ip_label'),
                    value: this.vm.lastIp
                  })
                }
              }
              .width('100%')
              .padding(16)
              .alignItems(HorizontalAlign.Start)
              .backgroundColor($r('sys.color.ohos_id_color_background'))
              .shadow({ radius: 4 })
            }
            .width('100%')
            .padding(16)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.TopStart)
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.initialize(ctx.pathInfo.param as ApplicationPasswordDetailParams | undefined);
    })
  }
}