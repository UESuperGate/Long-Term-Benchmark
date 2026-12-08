import { common } from '@kit.AbilityKit';
import { PermalinkRoutingOwner } from '../benchmark/PermalinkRoutingOwner';

class BaseAccountItem {
  userId: string = '';
  displayName: string = '';
}

/** Screen entry for Element X base (v26.10.1): renders interactive flat account selection UI. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State latestSessionLabel: string = 'none';
  @State routeSummary: string = 'empty';
  @State hasAccountSelect: boolean = false;
  @State baseAccounts: BaseAccountItem[] = [];

  private owner: PermalinkRoutingOwner | null = null;

  aboutToAppear(): void {
    const owner = new PermalinkRoutingOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'appStarted' };
      owner.dispatch(initialEvent).then(() => {
        this.syncFromOwner('preview');
      });
    } else {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  private syncFromOwner(step: string): void {
    if (this.owner === null) {
      return;
    }
    const text = JSON.stringify(this.owner.snapshot());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
    this.parseSummary(text);
  }

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      const latest = snap['latestSessionId'];
      this.latestSessionLabel = typeof latest === 'string' && latest.length > 0 ? latest : 'none';
      const backstack = Array.isArray(snap['backstack']) ? (snap['backstack'] as Record<string, Object | null>[]) : [];
      const parts: string[] = [];
      for (let i = 0; i < backstack.length; i++) {
        const b = backstack[i];
        let seg = String(b['target'] ?? '');
        if (typeof b['sessionId'] === 'string') {
          seg += `(${b['sessionId']})`;
        }
        if (typeof b['roomIdOrAlias'] === 'string') {
          seg += `[${b['roomIdOrAlias']}]`;
        }
        parts.push(seg);
      }
      this.routeSummary = parts.length > 0 ? parts.join(' -> ') : 'empty';
      const acctSel = snap['accountSelect'] as Record<string, Object | null> | null;
      if (acctSel !== null && acctSel !== undefined) {
        this.hasAccountSelect = true;
        const rawList = Array.isArray(acctSel['accounts']) ? (acctSel['accounts'] as Record<string, Object | null>[]) : [];
        const items: BaseAccountItem[] = [];
        for (let i = 0; i < rawList.length; i++) {
          const item = new BaseAccountItem();
          const uid = String(rawList[i]['userId'] ?? '');
          const dname = typeof rawList[i]['displayName'] === 'string' ? (rawList[i]['displayName'] as string) : uid;
          item.userId = uid;
          item.displayName = dname;
          items.push(item);
        }
        this.baseAccounts = items;
      } else {
        this.hasAccountSelect = false;
        this.baseAccounts = [];
      }
    } catch (_e) {
    }
  }

  private dispatchUi(event: Record<string, Object>, label: string): void {
    if (this.owner === null) {
      return;
    }
    this.owner.dispatch(event).then(() => {
      this.syncFromOwner(label);
    });
  }

  build() {
    Column({ space: 10 }) {
      Text('Element X permalink routing (v26.10.1 base)').fontSize(18).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(12).fontColor('#3366CC')
      Row({ space: 8 }) {
        Text(`Active: ${this.latestSessionLabel}`).fontSize(13).layoutWeight(1)
        Button('+ Add account')
          .id('root_add_account')
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openAddAccount' };
            this.dispatchUi(ev, 'ui: openAddAccount');
          })
      }.width('100%')

      Text(`Route: ${this.routeSummary}`)
        .fontSize(12)
        .width('100%')
        .padding(8)
        .backgroundColor('#EEF2F7')

      Scroll() {
        Column({ space: 8 }) {
          if (this.hasAccountSelect) {
            Column({ space: 8 }) {
              Text('Choose an account').fontSize(15).fontWeight(FontWeight.Medium)
              ForEach(this.baseAccounts, (item: BaseAccountItem) => {
                Button(`${item.displayName} (${item.userId})`)
                  .id(`account_select_row_${item.userId}`)
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = {
                      'name': 'accountSelectSelectAccount',
                      'sessionId': item.userId,
                    };
                    this.dispatchUi(ev, `ui: select ${item.userId}`);
                  })
              }, (item: BaseAccountItem) => item.userId)
              Button('Cancel')
                .id('account_select_dismiss')
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'accountSelectDismiss' };
                  this.dispatchUi(ev, 'ui: dismiss');
                })
            }.width('100%').padding(12).backgroundColor('#FFF8EC')
          }
        }.width('100%')
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(16)
  }
}
