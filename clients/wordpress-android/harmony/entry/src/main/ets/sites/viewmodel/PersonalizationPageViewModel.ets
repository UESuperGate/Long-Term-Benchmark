import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';

export interface PersonalizationCard {
  id: string;
  title: Resource;
  description: Resource;
  enabled: boolean;
}

export interface PersonalizationShortcut {
  id: string;
  title: Resource;
  icon: Resource;
  active: boolean;
  order: number;
}

function cardKey(siteId: number, id: string): string {
  return `mysite_card_enabled_${siteId}_${id}`;
}

function shortcutKey(siteId: number, id: string): string {
  return `mysite_shortcut_active_${siteId}_${id}`;
}

@ObservedV2
export class PersonalizationPageViewModel {
  @Trace cards: PersonalizationCard[] = [
    { id: 'stats', title: $r('app.string.personalization_screen_stats_card_title'), description: $r('app.string.personalization_screen_stats_card_description'), enabled: true },
    { id: 'draft_posts', title: $r('app.string.personalization_screen_draft_posts_card_title'), description: $r('app.string.personalization_screen_draft_posts_card_description'), enabled: true },
    { id: 'scheduled_posts', title: $r('app.string.personalization_screen_scheduled_posts_card_title'), description: $r('app.string.personalization_screen_scheduled_posts_card_description'), enabled: true },
    { id: 'pages', title: $r('app.string.personalization_screen_pages_card_title'), description: $r('app.string.personalization_screen_pages_card_description'), enabled: true },
    { id: 'activity_log', title: $r('app.string.personalization_screen_activity_log_card_title'), description: $r('app.string.personalization_screen_activity_log_card_description'), enabled: true },
    { id: 'blaze', title: $r('app.string.personalization_screen_blaze_card_title'), description: $r('app.string.personalization_screen_blaze_card_description'), enabled: true },
    { id: 'blogging_prompts', title: $r('app.string.personalization_screen_blogging_prompts_card_title'), description: $r('app.string.personalization_screen_blogging_prompts_card_description'), enabled: false }
  ];
  @Trace shortcuts: PersonalizationShortcut[] = [
    { id: 'stats', title: $r('app.string.stats'), icon: $r('app.media.ic_stats_alt_white_24dp'), active: true, order: 0 },
    { id: 'posts', title: $r('app.string.my_site_btn_blog_posts'), icon: $r('app.media.ic_posts_white_24dp'), active: true, order: 1 },
    { id: 'pages', title: $r('app.string.personalization_screen_pages_card_title'), icon: $r('app.media.ic_pages_white_24dp'), active: true, order: 2 },
    { id: 'media', title: $r('app.string.media'), icon: $r('app.media.ic_media_white_24dp'), active: true, order: 3 },
    { id: 'comments', title: $r('app.string.my_site_btn_comments'), icon: $r('app.media.ic_comment_white_24dp'), active: false, order: 4 }
  ];
  private siteId: number = 0;

  async load(): Promise<void> {
    this.siteId = await SelectedSiteStore.getRemoteSiteId();
    if (this.siteId <= 0) {
      return;
    }
    const loadedCards: PersonalizationCard[] = [];
    for (let i = 0; i < this.cards.length; i++) {
      const card = this.cards[i];
      const stored = await appPreferencesStore.getNumber(cardKey(this.siteId, card.id), card.enabled ? 1 : 0);
      loadedCards.push({
        id: card.id,
        title: card.title,
        description: card.description,
        enabled: stored === 1
      });
    }
    this.cards = loadedCards;
    const loadedShortcuts: PersonalizationShortcut[] = [];
    for (let i = 0; i < this.shortcuts.length; i++) {
      const item = this.shortcuts[i];
      const stored = await appPreferencesStore.getNumber(shortcutKey(this.siteId, item.id), item.active ? 1 : 0);
      loadedShortcuts.push({
        id: item.id,
        title: item.title,
        icon: item.icon,
        active: stored === 1,
        order: item.order
      });
    }
    loadedShortcuts.sort((a: PersonalizationShortcut, b: PersonalizationShortcut) => a.order - b.order);
    this.shortcuts = loadedShortcuts;
  }

  async toggleCard(id: string, enabled: boolean): Promise<void> {
    this.cards = this.cards.map((card: PersonalizationCard): PersonalizationCard => ({
      id: card.id, title: card.title, description: card.description, enabled: card.id === id ? enabled : card.enabled
    }));
    if (this.siteId > 0) {
      await appPreferencesStore.setNumber(cardKey(this.siteId, id), enabled ? 1 : 0);
    }
  }

  async toggleShortcut(id: string): Promise<void> {
    let nextActive = false;
    this.shortcuts = this.shortcuts.map((item: PersonalizationShortcut): PersonalizationShortcut => {
      const active = item.id === id ? !item.active : item.active;
      if (item.id === id) {
        nextActive = active;
      }
      return {
        id: item.id, title: item.title, icon: item.icon, active, order: item.order
      };
    });
    if (this.siteId > 0) {
      await appPreferencesStore.setNumber(shortcutKey(this.siteId, id), nextActive ? 1 : 0);
    }
  }
}
