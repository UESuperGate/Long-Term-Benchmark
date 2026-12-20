// Ported from org.wordpress.android.ui.{*, main.*, mysite.*} + viewmodel.{main.*, uistate.*}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export type MainDestinationTab = 'MY_SITE' | 'READER' | 'NOTIFICATIONS' | 'ME';

export type MySiteCardType = 'quick_start' | 'todays_stats' | 'drafts' | 'pages' | 'domains' | 'plans';

export interface MySiteQuickAction {
  id: string;
  label: string;
  targetPage: string;
  requiresAdmin: boolean;
}

export interface MySiteViewModelState {
  selectedSiteId: string;
  siteTitle: string;
  siteUrl: string;
  isLoading: boolean;
  errorMessage: string;
  quickActions: MySiteQuickAction[];
  visibleCards: MySiteCardType[];
}

export interface UiStateEnvelope {
  phase: 'loading' | 'content' | 'empty' | 'error';
  title: string;
  subtitle: string;
  actionLabel: string;
}

export class MainNavigationCoordinator {
  private activeTab: MainDestinationTab = 'MY_SITE';

  currentTab(): MainDestinationTab {
    return this.activeTab;
  }

  selectTab(tab: MainDestinationTab): MainDestinationTab {
    this.activeTab = tab;
    return this.activeTab;
  }

  defaultQuickActions(isAdmin: boolean): MySiteQuickAction[] {
    const all: MySiteQuickAction[] = [
      { id: 'mysite-posts', label: 'Posts', targetPage: 'posts', requiresAdmin: false },
      { id: 'mysite-pages', label: 'Pages', targetPage: 'pages', requiresAdmin: false },
      { id: 'mysite-media', label: 'Media', targetPage: 'media', requiresAdmin: false },
      { id: 'mysite-comments', label: 'Comments', targetPage: 'comments', requiresAdmin: false },
      { id: 'mysite-stats', label: 'Stats', targetPage: 'stats', requiresAdmin: false },
      { id: 'mysite-plans', label: 'Plans', targetPage: 'plans', requiresAdmin: true },
      { id: 'mysite-prefs', label: 'App settings', targetPage: 'prefs', requiresAdmin: false },
      { id: 'mysite-support', label: 'Help & Support', targetPage: 'support', requiresAdmin: false },
    ];
    return all.filter((action: MySiteQuickAction) => !action.requiresAdmin || isAdmin);
  }

  buildMySiteState(siteId: string, siteTitle: string, siteUrl: string, isAdmin: boolean): MySiteViewModelState {
    return {
      selectedSiteId: siteId,
      siteTitle: siteTitle.trim() || 'My Site',
      siteUrl: siteUrl.trim(),
      isLoading: false,
      errorMessage: '',
      quickActions: this.defaultQuickActions(isAdmin),
      visibleCards: isAdmin ? ['todays_stats', 'drafts', 'pages', 'domains', 'plans'] : ['todays_stats', 'drafts', 'pages'],
    };
  }
}

export function buildUiStateEnvelope(loading: boolean, empty: boolean, errorMessage: string, emptyTitle: string = 'Nothing here yet'): UiStateEnvelope {
  if (loading) {
    return { phase: 'loading', title: 'Loading…', subtitle: '', actionLabel: '' };
  }
  if (errorMessage.trim()) {
    return { phase: 'error', title: 'Something went wrong', subtitle: errorMessage.trim(), actionLabel: 'Retry' };
  }
  if (empty) {
    return { phase: 'empty', title: emptyTitle, subtitle: 'Create or refresh items to populate this view.', actionLabel: 'Refresh' };
  }
  return { phase: 'content', title: '', subtitle: '', actionLabel: '' };
}
