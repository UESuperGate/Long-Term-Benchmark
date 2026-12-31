import { DomainRegistrationResultPageViewModel } from './viewmodel/DomainRegistrationResultPageViewModel';

@ComponentV2
export struct DomainRegistrationResultPage {
  @Event onNavigate: (name: string) => void = () => {};
  @Param domainName: string = '';
  @Param email: string = '';
  @Local private vm: DomainRegistrationResultPageViewModel = new DomainRegistrationResultPageViewModel();

  aboutToAppear(): void {
    this.vm.initialize(this.domainName, this.email);
  }

  build() {
    Column() {
      Text(this.vm.domainName).fontSize(20).margin(16)
      Text(this.vm.email).fontSize(14).margin({ left: 16, right: 16 })
      Button($r('app.string.done')).margin(16).onClick(() => this.onNavigate(''))
    }
    .width('100%')
    .height('100%')
  }
}
