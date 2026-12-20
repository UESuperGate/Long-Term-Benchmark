import {
  MemoryModernAuthorPrefPersistence,
  ModernAuthorPrefPersistence,
  ModernPageRecord,
  ModernPagesRequest,
  ModernPagesService,
} from './ModernPagesList';
import {
  NewStatsConfigPersistence,
  NewStatsService,
  StatsBucketPoint,
  StatsPeriodSpec,
} from './NewStatsStore';
import {
  MemorySitePickerPersistence,
  SiteSummaryItem,
} from './SitePickerStore';
import {
  SupportBotReply,
  SupportConversationRecord,
  UnifiedSupportService,
} from './UnifiedSupportStore';

export class BenchModernPagesService implements ModernPagesService {
  private pages: ModernPageRecord[] = [
    { id: 1, title: 'Home', status: 'published', featuredMediaId: 301, isHomepage: true },
    { id: 2, parentId: 1, title: 'About Team', status: 'published' },
    { id: 3, title: 'Autumn Campaign Draft', status: 'draft' },
    { id: 4, title: 'Holiday Release', status: 'scheduled' },
    { id: 5, title: 'Archived Promo', status: 'trashed' },
  ];

  async fetchPages(request: ModernPagesRequest): Promise<ModernPageRecord[]> {
    const allowed = request.statuses || ['publish'];
    const query = (request.search || '').trim().toLowerCase();
    return this.pages.filter((p: ModernPageRecord) => {
      if (query.length > 0) {
        return (p.title || '').toLowerCase().indexOf(query) >= 0;
      }
      return allowed.indexOf(p.status) >= 0;
    });
  }

  async resolveMediaUrls(mediaIds: number[]): Promise<Record<string, string>> {
    const out: Record<string, string> = {};
    for (let i = 0; i < mediaIds.length; i++) {
      out[String(mediaIds[i])] = 'https://media.local/' + String(mediaIds[i]) + '.jpg';
    }
    return out;
  }

  async trashPage(pageId: number): Promise<void> {
    this.pages = this.pages.map((p: ModernPageRecord) =>
      p.id === pageId ? { id: p.id, parentId: p.parentId, title: p.title, status: 'trash' } : p
    );
  }
}

export class BenchUnifiedSupportService implements UnifiedSupportService {
  async loadConversations(): Promise<SupportConversationRecord[]> {
    return [
      {
        id: 44,
        type: 'bot',
        status: 'bot',
        canAcceptReply: true,
        messages: [
          { author: 'user', text: 'Need help configuring stats' },
          { author: 'bot', text: 'Support bot ready to help' },
        ],
      },
      {
        id: 101,
        type: 'happiness_engineer',
        status: 'open',
        canAcceptReply: true,
        messages: [{ author: 'engineer', text: 'How can we assist your site?' }],
      },
    ];
  }

  async createBotConversation(_botId: string, message: string): Promise<SupportBotReply> {
    return {
      conversationId: 88,
      botMessageId: 8801,
      text: 'Bot reply: ' + message,
    };
  }

  async replyToConversation(_conversationId: number, message: string): Promise<Array<number | string>> {
    return ['Initial message', message];
  }

  async uploadEncryptedLogs(): Promise<void> {}

  async createTempAttachments(_inputs: string[]): Promise<void> {}

  async removeTempAttachments(): Promise<void> {}
}

export async function fetchBenchSiteSummaries(): Promise<SiteSummaryItem[]> {
  return [
    { localId: 1, siteId: 1001, name: 'Primary Blog', host: 'primary.blog', wpComAccessible: true },
    { localId: 2, siteId: 1002, name: 'Design Studio', host: 'design.studio', wpComAccessible: true },
    { localId: 3, siteId: 1003, name: 'Local Workshop', host: 'localhost:8080', wpComAccessible: false },
  ];
}

export function createBenchSitePickerPersistence(): MemorySitePickerPersistence {
  return new MemorySitePickerPersistence({
    pinnedLocalIds: [2],
    recentLocalIds: [1],
  });
}

export interface BenchPeriodStatsResult {
  views: number;
  previousViews?: number;
  points?: StatsBucketPoint[];
  totals?: Record<string, number>;
}

export interface BenchRegionResult {
  status: number;
  items?: string[];
  errorCode?: string;
}

export class BenchNewStatsService implements NewStatsService {
  async fetchPeriodStats(period: StatsPeriodSpec | string, _forceRefresh?: boolean): Promise<BenchPeriodStatsResult> {
    const t = typeof period === 'string' ? period : period.type;
    if (t === 'today') {
      return {
        views: 420,
        previousViews: 380,
        points: [
          { period: '2026-12-17', views: 420, visitors: 210, likes: 18, comments: 5, posts: 2 },
        ],
        totals: { views: 420, visitors: 210, likes: 18, comments: 5, posts: 2 },
      };
    }
    return {
      views: 2500,
      previousViews: 2000,
      points: [
        { period: '2026-12-11', views: 1100, visitors: 520, likes: 44, comments: 9, posts: 1 },
        { period: '2026-12-12', views: 1400, visitors: 680, likes: 62, comments: 14, posts: 2 },
      ],
      totals: { views: 2500, visitors: 1200, likes: 106, comments: 23, posts: 3 },
    };
  }

  async fetchRegionViews(_siteId: number): Promise<BenchRegionResult> {
    return {
      status: 403,
      errorCode: 'rest_cannot_view_stats_paid_feature',
    };
  }
}

export { MemoryModernAuthorPrefPersistence };
