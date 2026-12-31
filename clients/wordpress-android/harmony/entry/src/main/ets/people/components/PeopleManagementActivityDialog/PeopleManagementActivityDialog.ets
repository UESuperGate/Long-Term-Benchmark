@ComponentV2
struct PeopleRemoveDialogButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimary'))
        .textCase(TextCase.UpperCase)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minWidth: 64, minHeight: 48 })
    .padding({ left: 8, right: 8 })
    .onClick(() => { this.onTap(); })
  }
}

/** Remove-person confirmation from PeopleManagementActivity.confirmRemovePerson. */
@ComponentV2
export struct PeopleManagementActivityDialog {
  @Param displayName: string = '';
  @Param personType: string = 'USER';
  @Event onCancel: () => void = () => {};
  @Event onConfirm: () => void = () => {};

  private messageRes(): ResourceStr {
    if (this.personType === 'USER') {
      return $r('app.string.user_remove_confirmation_message', this.displayName);
    }
    if (this.personType === 'VIEWER') {
      return $r('app.string.viewer_remove_confirmation_message');
    }
    return $r('app.string.subscriber_remove_confirmation_message');
  }

  build() {
    Column() {
      Text($r('app.string.person_remove_confirmation_title', this.displayName))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .width('100%')
        .padding({ left: 24, right: 24, top: 20, bottom: 8 })
      Text(this.messageRes())
        .fontSize(16)
        .fontColor($r('app.color.m3_sys_color_light_on_surface_variant'))
        .width('100%')
        .padding({ left: 24, right: 24, bottom: 8 })
      Row() {
        PeopleRemoveDialogButton({ label: $r('app.string.cancel'), onTap: () => { this.onCancel(); } })
        PeopleRemoveDialogButton({ label: $r('app.string.remove'), onTap: () => { this.onConfirm(); } })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .padding({ top: 2, bottom: 8 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}