import { elementTheme } from '../components/ElementTheme'
import { ElementDefaultMigrationEntryPoint } from '../components/DefaultMigrationEntryPoint/DefaultMigrationEntryPoint'
import { ElementDefaultAnnouncementService } from '../components/DefaultAnnouncementService/DefaultAnnouncementService'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { MainPageViewModel, mainPageViewModel } from './viewmodel/MainPageViewModel'

@ComponentV2
export struct MainPage {
  @Local private vm: MainPageViewModel = mainPageViewModel

  private bindNavigation(): void {
    const stack = this.queryNavigationInfo()?.pathStack
    if (stack) {
      this.vm.attach(stack)
    }
  }

  private label(resource: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(resource.id) ?? ''
  }

  private dismissAlert(): void {
    this.vm.dismiss()
  }

  @Builder
  rootAlert() {
    Stack() {
      if (this.vm.alert?.kind === 'Error') {
        ElementErrorDialog({
          title: this.vm.alert.title,
          content: this.vm.alert.body,
          submitText: this.label($r('app.string.action_ok')),
          onSubmit: () => this.vm.dismiss(),
          onDismiss: () => this.vm.dismiss()
        })
      } else if (this.vm.alert) {
        ElementConfirmationDialog({
          title: this.label($r('app.string.common_report_a_problem')),
          content: this.vm.alert.kind === 'Crash' ?
            this.label($r('app.string.crash_detection_dialog_content')).replace('%1$s', this.label($r('app.string.app_name'))) :
            this.label($r('app.string.rageshake_detection_dialog_content')),
          submitText: this.label($r('app.string.action_yes')),
          cancelText: this.label($r('app.string.action_no')),
          thirdButtonText: this.vm.alert.kind === 'Shake' ? this.label($r('app.string.action_disable')) : undefined,
          onSubmitClick: () => this.vm.report(),
          onCancelClick: () => this.vm.dismiss(),
          onDismiss: () => this.vm.dismiss(),
          onThirdButtonClick: () => this.vm.disableShake()
        })
      }
    }.width('100%').height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.vm.migration.migrationAction !== 'Success') {
        ElementDefaultMigrationEntryPoint({ state: this.vm.migration })
      } else {
        ElementDefaultAnnouncementService()
      }
    }
    .width('100%')
    .height('100%')
    .background(elementTheme.canvas(), {
      ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM]
    })
    .onAppear(() => this.bindNavigation())
    .bindContentCover(this.vm.alert !== undefined, this.rootAlert(), {
      modalTransition: ModalTransition.NONE,
      backgroundColor: Color.Transparent,
      onDisappear: () => { this.dismissAlert() }
    })
  }
}
