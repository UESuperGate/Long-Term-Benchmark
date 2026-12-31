import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import Want from '@ohos.app.ability.Want';

export default function telegramBenchmarkContractsTest() {
  describe('TelegramBenchmarkContracts', () => {
    it('tg_entry_ability_launch_and_top_check', 0, async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const want: Want = {
        bundleName: 'org.telegram.messenger.harmony',
        abilityName: 'EntryAbility',
      };
      await delegator.startAbility(want);
      const top = await delegator.getCurrentTopAbility();
      expect(top !== undefined).assertTrue();
    });

    it('tg_petrelgram_ability_launch_and_top_check', 0, async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const want: Want = {
        bundleName: 'org.telegram.messenger.harmony',
        abilityName: 'PetrelgramAbility',
      };
      await delegator.startAbility(want);
      const top = await delegator.getCurrentTopAbility();
      expect(top !== undefined).assertTrue();
    });
  });
}
