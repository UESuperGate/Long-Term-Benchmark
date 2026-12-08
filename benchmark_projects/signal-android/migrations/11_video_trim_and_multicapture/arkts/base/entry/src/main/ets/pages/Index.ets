import { common } from '@kit.AbilityKit';
import { VideoTrimSendOwner } from '../benchmark/VideoTrimSendOwner';

/** Screen entry: registers the screen owner and renders reactive live state updates. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') summary: string = 'Loading';

  aboutToAppear(): void {
    const owner = new VideoTrimSendOwner(getContext(this) as common.UIAbilityContext);
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = { 'isCameraFirst': true };
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'openCamera' };
      owner.dispatch(initialEvent).then(() => {
        AppStorage.setOrCreate('appLiveStep', 'preview');
        AppStorage.setOrCreate('appLiveSummary', JSON.stringify(owner.snapshot(), null, 2));
      });
    }
  }

  build() {
    Column({ space: 10 }) {
      Text('Signal video trim').fontSize(22).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(14).fontColor('#3366CC')
      Scroll() {
        Text(this.summary).fontSize(11)
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(20)
  }
}
