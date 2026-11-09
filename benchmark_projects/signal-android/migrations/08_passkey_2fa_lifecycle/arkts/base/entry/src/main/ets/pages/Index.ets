import { common } from '@kit.AbilityKit';
import { jsonMap, PasskeyPageOwner } from '../feature/PasskeyPageOwner';
import { registerPasskeyPageOwner } from '../integration/PageOwnerRegistry';

@Entry
@Component
struct Index {
  @State status: string = 'Ready';
  private owner?: PasskeyPageOwner;

  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    this.owner = await PasskeyPageOwner.create(context, jsonMap());
    registerPasskeyPageOwner(this.owner);
  }

  private async setup(): Promise<void> { await this.owner?.dispatch(jsonMap(['name'],['setUpPasskey'])); this.status=JSON.stringify(this.owner?.currentSnapshot()??jsonMap()); }
  private async verify(): Promise<void> { await this.owner?.dispatch(jsonMap(['name'],['selectPasskey'])); this.status=JSON.stringify(this.owner?.currentSnapshot()??jsonMap()); }

  build() {
    Column({ space: 16 }) {
      Text('Account security').fontSize(26).fontWeight(FontWeight.Bold)
      Button('Set up passkey').onClick(() => { void this.setup(); })
      Button('Verify passkey').onClick(() => { void this.verify(); })
      Text(this.status).fontSize(14)
    }
    .width('100%')
    .height('100%')
    .padding(24)
  }
}
