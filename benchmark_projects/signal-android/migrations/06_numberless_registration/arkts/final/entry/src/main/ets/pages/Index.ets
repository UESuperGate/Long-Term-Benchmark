import { common } from '@kit.AbilityKit';
import { RegistrationPageOwner } from '../feature/RegistrationStore';
@Entry
@Component
struct Index {
  private readonly owner: RegistrationPageOwner=new RegistrationPageOwner();
  @State private screen: string='';
  @State private detail: string='';
  @State private discriminator: string='';
  aboutToAppear(): void { this.owner.context=this.getUIContext().getHostContext() as common.UIAbilityContext;this.owner.onChanged=(): void => this.refresh();this.owner.appear();this.refresh(); }
  private refresh(): void { const state=this.owner.state();this.screen=String(state['route'] ?? '');this.detail=JSON.stringify(state);this.discriminator=String(state['discriminator'] ?? ''); }
  build() {
    Column({space:8}) {
      Text('Signal login').fontSize(24)
      Button('Open registration').id('open-registration').onClick(() => this.owner.open())
      Text(this.screen)
      if (this.screen === 'RegistrationRoute.SignalLoginPayment') {
        Button('Open payment options').id('open-payment').onClick(() => this.owner.initializeSignalLoginPayment())
        Button('Continue').id('continue-purchase').onClick(() => { this.owner.continuePurchase(); })
      }
      if (this.screen === 'RegistrationRoute.SignalLoginManualSaveConfirmation') {
        Button('Verify saved login').id('verify-manual').onClick(() => this.owner.submitManualSaveConfirmation())
      }
      if (this.screen === 'RegistrationRoute.AddUsername') {
        TextInput({text:this.discriminator,placeholder:'Discriminator'}).id('discriminator').onChange((value:string) => this.owner.changeDiscriminator(value))
        Button('Skip username').id('skip-username').onClick(() => this.owner.requestUsernameSkip())
      }
      if (this.screen === 'RegistrationRoute.SignalLoginInfo') {
        Button('Save to password manager').id('save-password').onClick(() => this.owner.saveCredentialForReadback())
        Button('Continue after saving').id('confirm-saved').onClick(() => this.owner.requestReadback())
      }
      Text(this.detail).fontSize(12).maxLines(12)
    }.width('100%').height('100%').padding(20)
  }
}
