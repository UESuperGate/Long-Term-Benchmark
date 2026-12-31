import { withAlphaOf } from './ThemeColor'
import { LinkDeviceRow } from './components/LinkDevicePage/LinkDeviceRow'
import { LinkedDevice } from './model/LinkDevicePage/LinkedDevice'
import { LinkDevicePageViewModel } from './viewmodel/LinkDevicePageViewModel'

@ComponentV2
export struct LinkDevicePage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}
  @Local model: LinkDevicePageViewModel = new LinkDevicePageViewModel()

  private navigateToPage(name: string): void {
    const stack = this.queryNavigationInfo()?.pathStack
    if (stack !== undefined) {
      stack.pushPathByName(name, null)
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(24)
            .height(24)
            .onClick(() => this.onNavigate('AppSettingsPage'))
          Text($r('app.string.preferences__linked_devices'))
            .fontSize(20)
            .fontColor($r('app.color.signal_colorOnSurface'))
            .margin({ left: 16 })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            Image($r('app.media.ic_devices_intro'))
              .width(120)
              .height(120)
              .objectFit(ImageFit.Contain)
            Text($r('app.string.LinkDeviceFragment__use_signal_on_desktop_ipad'))
              .fontSize(16)
              .fontColor($r('app.color.signal_colorOnSurface'))
              .textAlign(TextAlign.Center)
              .margin({ left: 20, right: 20, top: 12, bottom: 4 })
            Text($r('app.string.LearnMoreTextView_learn_more'))
              .fontSize(14)
              .fontColor($r('app.color.signal_accent_primary'))
              .onClick(() => this.model.openLearnMore())

            Button($r('app.string.LinkDeviceFragment__link_a_new_device'))
              .constraintSize({ minWidth: 300 })
              .margin({ top: 20, bottom: 8 })
              .enabled(!this.model.atDeviceLimit())
              .onClick(() => {
                if (this.model.atDeviceLimit()) {
                  this.model.onLinkNewDevice(true)
                } else {
                  this.model.onLinkNewDevice(false)
                  this.navigateToPage('AddLinkDevicePage')
                }
              })

            Divider().strokeWidth(1).color($r('app.color.signal_colorOutline'))

            Text($r('app.string.LinkDeviceFragment__my_linked_devices'))
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .width('100%')
              .padding({ left: 24, top: 12, bottom: 12 })
              .alignSelf(ItemAlign.Start)

            if (this.model.deviceListLoading) {
              LoadingProgress()
                .width(36)
                .height(36)
                .margin({ top: 30, bottom: 30 })
            } else if (this.model.devices.length === 0) {
              Text($r('app.string.LinkDeviceFragment__no_linked_devices'))
                .fontSize(14)
                .fontColor($r('app.color.signal_text_secondary'))
                .textAlign(TextAlign.Center)
                .width('100%')
                .constraintSize({ minHeight: 96 })
            } else {
              ForEach(this.model.devices,
                (device: LinkedDevice) => {
                  LinkDeviceRow({
                    device: device,
                    onEdit: (d) => {
                      // TODO(data-layer): setDeviceToEdit
                      this.navigateToPage('EditDeviceNamePage')
                    },
                    onRemove: (d) => this.model.requestRemoveDevice(d)
                  })
                },
                (item: LinkedDevice) => `${item.id}|${item.name}|${item.createdLabel}|${item.lastActiveLabel}`)
            }

            Row() {
              Image($r('app.media.symbol_lock_24'))
                .width(16)
                .height(16)
                .fillColor($r('app.color.signal_text_secondary'))
                .margin({ right: 4 })
              Text($r('app.string.LinkDeviceFragment__all_messaging_is_private'))
                .fontSize(12)
                .fontColor($r('app.color.signal_text_secondary'))
                .textAlign(TextAlign.Center)
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 40, right: 40, top: 12, bottom: 12 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
        }
        .align(Alignment.TopStart)
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.signal_background_primary'))
      .alignItems(HorizontalAlign.Start)

      if (this.model.showLearnMoreSheet) {
        // OVERLAY: LinkDeviceLearnMoreBottomSheetFragment
        Column() {
          Column() {
            Text($r('app.string.LearnMoreTextView_learn_more'))
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .margin({ bottom: 12 })
            Text($r('app.string.LinkDeviceFragment__use_signal_on_desktop_ipad'))
              .fontSize(14)
              .margin({ bottom: 16 })
            Button($r('app.string.LinkDeviceFragment__cancel'))
              .width('100%')
              .onClick(() => this.model.closeLearnMore())
          }
          .width('90%')
          .padding(24)
          .borderRadius(12)
          .backgroundColor($r('app.color.signal_colorSurface'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.End)
        .padding({ bottom: 24 })
        .backgroundColor(withAlphaOf($r('app.color.signal_colorOnSurface'), 0.45))
        .onClick(() => this.model.closeLearnMore())
      }

      if (this.model.devicePendingRemoval !== null) {
        Column() {
          Column() {
            Text(this.model.devicePendingRemoval !== null && this.model.devicePendingRemoval.name.length > 0 ?
              `Unlink "${this.model.devicePendingRemoval.name}"?` :
              $r('app.string.DeviceListItem_unnamed_device'))
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .margin({ bottom: 8 })
            Text($r('app.string.DeviceListActivity_by_unlinking_this_device_it_will_no_longer_be_able_to_send_or_receive'))
              .fontSize(14)
              .fontColor($r('app.color.signal_text_secondary'))
              .margin({ bottom: 16 })
            Row() {
              Button($r('app.string.LinkDeviceFragment__cancel'))
                .layoutWeight(1)
                .onClick(() => this.model.cancelRemoveDevice())
              Button($r('app.string.LinkDeviceFragment__unlink'))
                .layoutWeight(1)
                .margin({ left: 8 })
                .onClick(() => this.model.confirmRemoveDevice())
            }
            .width('100%')
          }
          .width('90%')
          .padding(24)
          .borderRadius(12)
          .backgroundColor($r('app.color.signal_colorSurface'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(withAlphaOf($r('app.color.signal_colorOnSurface'), 0.45))
      }
    }
    .width('100%')
    .height('100%')
  }
}