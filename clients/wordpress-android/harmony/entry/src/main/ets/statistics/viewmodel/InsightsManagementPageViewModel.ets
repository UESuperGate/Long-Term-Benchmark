import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const KEY_INSIGHTS_ORDER: string = 'stats_insights_order';

@ObservedV2
export class InsightsManagementPageViewModel {
  @Trace items: string[] = ['views_and_visitors', 'likes', 'comments', 'followers', 'year_in_review'];
  @Trace dirty: boolean = false;

  async load(): Promise<void> {
    const saved = await appPreferencesStore.getString(KEY_INSIGHTS_ORDER, '');
    if (saved.length > 0) {
      try {
        const parsed = JSON.parse(saved) as string[];
        if (parsed.length > 0) {
          this.items = parsed;
        }
      } catch (_e) {
        // keep defaults
      }
    }
  }

  async save(): Promise<void> {
    await appPreferencesStore.setString(KEY_INSIGHTS_ORDER, JSON.stringify(this.items));
    this.dirty = false;
  }
}