import { FindByPageViewModel } from './viewmodel/FindByPageViewModel';

interface FindByParams {
  mode?: string;
}

@Builder
export function FindByPageBuilder() {
  FindByPage()
}

@ComponentV2
export struct FindByPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local model: FindByPageViewModel = new FindByPageViewModel();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹')
            .fontSize(28)
            .onClick(() => this.pathStack.pop())
          Text(this.model.mode === 'USERNAME' ? $r('app.string.FindByActivity__find_by_username') :
            $r('app.string.FindByActivity__find_by_phone_number'))
            .fontSize(20)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
        .height(56)

        Row() {
          if (this.model.mode === 'PHONE_NUMBER') {
            Button('+')
              .onClick(() => this.pathStack.pushPathByName('CountryCodePickerPage', null))
          }
          TextInput({ text: this.model.entry, placeholder: this.model.mode === 'USERNAME' ?
            $r('app.string.FindByActivity__username') : $r('app.string.FindByActivity__phone_number') })
            .type(this.model.mode === 'USERNAME' ? InputType.Normal : InputType.PhoneNumber)
            .enabled(!this.model.isLookupInProgress)
            .onChange((value: string) => this.model.setEntry(value))
            .layoutWeight(1)
        }
        .margin({ left: 16, right: 16, top: 10, bottom: 10 })
        .height(44)

        if (this.model.mode === 'USERNAME') {
          Text($r('app.string.FindByActivity__enter_username_description'))
            .margin({ left: 16, right: 16, top: 8 })
          Row() {
            Button($r('app.string.FindByActivity__qr_scan_button'))
              .onClick(() => this.pathStack.pushPathByName('UsernameQrScannerPage', null))
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .margin({ top: 32 })
        }

        Blank()
        Row() {
          Button('→')
            .enabled(!this.model.isLookupInProgress && this.model.entry.trim().length > 0)
            .width(48)
            .height(48)
            .onClick(() => {
              // UNWIRED: FindByActivity.kt:144 — recipient lookup is not yet migrated.
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.End)
        .padding(16)
      }
      .height('100%')
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as FindByParams;
      if (params && params.mode === 'PHONE_NUMBER') {
        this.model.mode = 'PHONE_NUMBER';
      }
    })
  }
}
