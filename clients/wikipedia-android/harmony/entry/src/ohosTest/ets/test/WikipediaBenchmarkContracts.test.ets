import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import Want from '@ohos.app.ability.Want';

export default function wikipediaBenchmarkContractsTest() {
  describe('WikipediaBenchmarkContracts', () => {
    it('wk_entry_ability_launch_and_top_check', 0, async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const want: Want = {
        bundleName: 'org.wikipedia.harmony.baseline',
        abilityName: 'EntryAbility',
      };
      await delegator.startAbility(want);
      const top = await delegator.getCurrentTopAbility();
      expect(top !== undefined).assertTrue();
    });

    it('wk_hometrans_application_ability_launch_check', 0, async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const want: Want = {
        bundleName: 'org.wikipedia.harmony.baseline',
        abilityName: 'ApplicationAbility',
      };
      await delegator.startAbility(want);
      const top = await delegator.getCurrentTopAbility();
      expect(top !== undefined).assertTrue();
    });
  });
}
