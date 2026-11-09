import { jsonMap, MediaViewerPageOwner } from '../feature/MediaViewerPageOwner';
import { registerMediaViewerPageOwner } from '../integration/PageOwnerRegistry';

@Entry
@Component
struct Index {
  @State status: string = 'Ready';
  private owner?: MediaViewerPageOwner;

  async aboutToAppear(): Promise<void> {
    this.owner = MediaViewerPageOwner.create(jsonMap());
    registerMediaViewerPageOwner(this.owner);
  }

  private next(): void { this.owner?.dispatch(jsonMap(['name','positions'],['pageScrolledAndSettled',[1]])); this.status=JSON.stringify(this.owner?.currentSnapshot()??jsonMap()); }
  private dismiss(): void { this.owner?.dispatch(jsonMap(['name','toSharedElement'],['dragDismissed',false])); this.status=JSON.stringify(this.owner?.currentSnapshot()??jsonMap()); }

  build() {
    Column({ space: 16 }) {
      Text('Media viewer').fontSize(26).fontWeight(FontWeight.Bold)
      Button('Next media').onClick(() => { this.next(); })
      Button('Dismiss').onClick(() => { this.dismiss(); })
      Text(this.status).fontSize(14)
    }
    .width('100%')
    .height('100%')
    .padding(24)
  }
}
