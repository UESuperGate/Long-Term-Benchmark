import { MountedNewStatsPageOwner, NewStatsPageRuntime } from './NewStatsPageOwner';
@Entry
@Component
struct Index {
  private owner: MountedNewStatsPageOwner = NewStatsPageRuntime.createOwner();
  @State summary: string = 'Loading';
  aboutToAppear(): void { this.owner.waitUntilReady().then(() => { this.summary = JSON.stringify(this.owner.currentState()); }); }
  build() {
    Column({ space: 16 }) {
      Text('Stats').fontSize(26)
      Button('Open stats').id('openStats').onClick(() => {
        this.owner.invoke('openStats', {}).then(() => { this.summary = JSON.stringify(this.owner.currentState()); });
      })
      Text(this.summary).fontSize(16)
    }.width('100%').height('100%').padding(20)
  }
}
