import { common } from '@kit.AbilityKit';
import { LoggedInSessionOwner } from '../benchmark/LoggedInSessionOwner';

/** Screen entry: registers the screen owner and exposes real_ui session controls. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') summary: string = 'Loading';

  aboutToAppear(): void {
    const owner = new LoggedInSessionOwner(getContext(this) as common.UIAbilityContext);
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const created: Record<string, Object> = { 'name': 'flowCreated' };
      owner.dispatch(created).then(() => {
        AppStorage.setOrCreate('appLiveStep', 'preview');
        AppStorage.setOrCreate('appLiveSummary', JSON.stringify(owner.snapshot(), null, 2));
      });
    }
  }

  build() {
    Column({ space: 10 }) {
      Text('Element X notifications').fontSize(22).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(14).fontColor('#3366CC')
      // Marker controls only: harness clickDispatch delivers the full step JSON.
      Button('Flow created').id('session_flow_created').onClick(() => {})
      Button('Sync response').id('session_sync_response').onClick(() => {})
      Button('Flow destroyed').id('session_flow_destroyed').onClick(() => {})
      Button('Membership changed').id('session_membership_changed').onClick(() => {})
      Scroll() {
        Text(this.summary).fontSize(11)
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(20)
  }
}
