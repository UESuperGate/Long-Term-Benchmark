import {
  UnifiedConversationJson,
  UnifiedSupportRestService
} from '../../connectivity/UnifiedSupportRestService';
import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';
import {
  UnifiedSupportConversation
} from '../viewmodel/UnifiedSupportPageViewModel';
import { formatConversationUpdatedLabel } from '../util/SupportRelativeTime';

export class UnifiedSupportRepository {
  static mapSummary(item: UnifiedConversationJson): UnifiedSupportConversation {
    const title = item.title ?? '';
    const description = item.description ?? '';
    const updated = item.updated_at ?? item.created_at ?? '';
    return {
      id: item.id ?? 0,
      title: title,
      description: description,
      status: item.status ?? '',
      isBot: item.is_bot === true || (item.status ?? '').toLowerCase() === 'bot',
      updatedLabel: formatConversationUpdatedLabel(updated),
      canAcceptReply: item.can_accept_reply !== false
    };
  }

  static async loadConversationSummaries(): Promise<UnifiedSupportConversation[] | undefined> {
    const rows = await UnifiedSupportRestService.listConversations();
    if (rows === undefined) {
      return undefined;
    }
    const mapped: UnifiedSupportConversation[] = [];
    for (let i = 0; i < rows.length; i++) {
      mapped.push(UnifiedSupportRepository.mapSummary(rows[i]));
    }
    return mapped;
  }

  static async createBotConversation(message: string): Promise<UnifiedConversationJson | undefined> {
    const userId = await SelectedSiteStore.getCurrentUserId();
    return await UnifiedSupportRestService.createBotConversation(message, userId);
  }
}