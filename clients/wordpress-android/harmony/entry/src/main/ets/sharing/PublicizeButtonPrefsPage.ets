import { PublicizeButtonModel } from './model/PublicizeModels';
import { PublicizeButtonPrefsPageViewModel } from './viewmodel/PublicizeButtonPrefsPageViewModel';

@Builder
export function PublicizeButtonPrefsPageBuilder() {
  PublicizeButtonPrefsPage()
}

@ComponentV2
export struct PublicizeButtonPrefsPage {
  @Param siteId: number = 0;
  @Param onClose: () => void = () => {};
  @Local private vm: PublicizeButtonPrefsPageViewModel = new PublicizeButtonPrefsPageViewModel();

  aboutToAppear(): void {
    this.vm.onCloseHost = this.onClose;
    this.vm.onPageAppear(this.siteId > 0 ? this.siteId : undefined, false);
  }

  build() {
    Column() {
      if (this.vm.loading) {
        LoadingProgress().width(48).height(48).margin({ top: 32 })
      } else if (!this.vm.sharingModuleEnabled) {
        Text($r('app.string.sharing_disabled')).padding(16)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            Text($r('app.string.sharing_buttons')).fontSize(18).fontWeight(FontWeight.Bold)
            Text($r('app.string.sharing_sharing_buttons_description')).fontSize(14)
            // FOREACH-KEY: button id stable per sharing settings fetch
            ForEach(this.vm.allButtons, (btn: PublicizeButtonModel) => {
              Row() {
                Text(btn.name).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.vm.sharingIds.includes(btn.id) })
                  .onChange((on: boolean) => {
                    const ids = this.vm.sharingIds.slice();
                    if (on && !ids.includes(btn.id)) {
                      ids.push(btn.id);
                    } else if (!on) {
                      const next: string[] = [];
                      for (let i = 0; i < ids.length; i++) {
                        if (ids[i] !== btn.id) next.push(ids[i]);
                      }
                      this.vm.onSharingSelectionChanged(next, true);
                      return;
                    }
                    this.vm.onSharingSelectionChanged(ids, true);
                  })
              }.width('100%')
            }, (btn: PublicizeButtonModel) => btn.id)
            TextInput({ text: this.vm.settings.sharingLabel, placeholder: 'Label' })
              .onChange((v: string) => {
                this.vm.settings.sharingLabel = v;
                this.vm.onSettingsFieldChanged();
              })
            if (this.vm.showTwitterField) {
              TextInput({ text: this.vm.settings.twitterUsername, placeholder: 'Twitter' })
                .onChange((v: string) => { this.vm.onTwitterUsernameChanged(v); })
            }
            Toggle({ type: ToggleType.Switch, isOn: this.vm.settings.allowLike })
              .onChange((on: boolean) => {
                this.vm.settings.allowLike = on;
                this.vm.onSettingsFieldChanged();
              })
            Toggle({ type: ToggleType.Switch, isOn: this.vm.settings.allowReblog })
              .onChange((on: boolean) => {
                this.vm.settings.allowReblog = on;
                this.vm.onSettingsFieldChanged();
              })
          }.padding(16)
        }.layoutWeight(1)
      }
    }.width('100%').height('100%')
  }
}