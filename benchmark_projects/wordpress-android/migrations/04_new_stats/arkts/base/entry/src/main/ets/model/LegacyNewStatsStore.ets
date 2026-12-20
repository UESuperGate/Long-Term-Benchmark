import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { NewStatsInput } from '../integration/NewStatsPageIntegration';
export class LegacyNewStatsStore {
  private state: Record<string, Object> = {};
  private prefs: preferences.Preferences;
  private constructor(prefs: preferences.Preferences) { this.prefs = prefs; }
  static async create(context: common.UIAbilityContext, input: NewStatsInput, initialize: boolean): Promise<LegacyNewStatsStore> {
    const prefs = await preferences.getPreferences(context, 'wordpress_new_stats');
    const owner = new LegacyNewStatsStore(prefs);
    if (initialize) {
      await prefs.clear();
      const data = input.leaf.cachedData();
      const totals = data['totals'] as Record<string, Object> | undefined;
      const points = data['points'] as Record<string, Object>[] | undefined;
      const views = totals === undefined ? (points ?? []).reduce((sum: number, row: Record<string, Object>) => sum + (row['views'] as number), 0) : totals['views'];
      owner.state['surface'] = 'legacy_stats'; owner.state['period'] = input.state['period'] ?? input.state['committedPeriod'] ?? 'last_7_days'; owner.state['views'] = views; owner.state['loaded'] = false;
      await owner.persist();
    } else owner.state = JSON.parse(await prefs.get('state', '{}') as string) as Record<string, Object>;
    return owner;
  }
  currentState(): Record<string, Object> { return JSON.parse(JSON.stringify(this.state)) as Record<string, Object>; }
  currentPersistence(): Record<string, Object> { return {}; }
  async invoke(name: string, _event: Record<string, Object>): Promise<void> {
    if (name === 'openStats') this.state['loaded'] = true;
    await this.persist();
  }
  private async persist(): Promise<void> { await this.prefs.put('state', JSON.stringify(this.state)); await this.prefs.put('persistence', '{}'); await this.prefs.flush(); }
}
