import { DetailListPreferenceDialogPendingAction } from '../../model/DetailListPreferenceDialog/DetailListPreferenceDialogTypes';
import { DetailListPreferenceDialogViewModel } from '../../viewmodel/DetailListPreferenceDialogViewModel';
import { DetailListPreferenceRow } from './DetailListPreferenceRow';
import { DetailListPreferenceTitle } from './DetailListPreferenceTitle';

/**
 * Material single-choice list with optional per-row detail (DetailListPreference.java:91-145).
 * Host mounts via PromptAction.openCustomDialog; see units/DetailListPreferenceDialog.json requests.
 */
@ComponentV2
export struct DetailListPreferenceDialog {
  @Param title: ResourceStr = '';
  @Param entryLabels: string[] = [];
  @Param entryValues: string[] = [];
  @Param entryDetails: string[] = [];
  @Param selectedValue: string = '';
  @Param radioGroup: string = 'detail-list-preference';
  @Event onDismiss: () => void = () => {};
  @Event onValueSelected: (value: string) => void = (_value: string) => {};

  @Local private vm: DetailListPreferenceDialogViewModel = new DetailListPreferenceDialogViewModel();

  aboutToAppear(): void {
    this.vm.init(this.entryLabels, this.entryValues, this.entryDetails, this.selectedValue);
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === DetailListPreferenceDialogPendingAction.NONE) {
      return;
    }
    if (action === DetailListPreferenceDialogPendingAction.DISMISS) {
      this.onDismiss();
      return;
    }
    if (action === DetailListPreferenceDialogPendingAction.CONFIRMED) {
      this.onValueSelected(this.vm.confirmedValue);
      this.onDismiss();
    }
  }

  build() {
    Column() {
      DetailListPreferenceTitle({ title: this.title })
      Scroll() {
        Column() {
          ForEach(this.vm.labels, (label: string, index: number) => {
            DetailListPreferenceRow({
              rowIndex: index,
              mainLabel: label,
              detailLabel: this.vm.detailTextAt(index),
              showDetail: this.vm.detailVisibleAt(index),
              isSelected: this.vm.selectedIndex === index,
              radioGroup: this.radioGroup,
              onSelect: (rowIndex: number) => { this.vm.selectIndex(rowIndex); }
            })
          }, (label: string, index: number) => {
            return `${index}_${label}_${this.vm.values[index]}`;
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ bottom: $r('app.float.site_settings_divider_height') })
      }
      .width('100%')
      .constraintSize({ maxHeight: 360 })
      .align(Alignment.TopStart)
      .scrollBar(BarState.Auto)
      Row() {
        Button({ type: ButtonType.Normal }) {
          Text($r('app.string.cancel'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.colorPrimary'))
            .textCase(TextCase.UpperCase)
        }
        .backgroundColor(Color.Transparent)
        .onClick(() => { this.vm.onCancelPressed(); })
        Button({ type: ButtonType.Normal }) {
          Text($r('app.string.ok'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.colorPrimary'))
            .textCase(TextCase.UpperCase)
        }
        .backgroundColor(Color.Transparent)
        .margin({ left: 8 })
        .onClick(() => { this.vm.onOkPressed(); })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .padding({
        left: $r('app.float.margin_dialog'),
        right: $r('app.float.margin_dialog'),
        top: 8,
        bottom: $r('app.float.margin_dialog')
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}