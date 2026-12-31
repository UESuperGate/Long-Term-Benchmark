import { WPCOM_PUBLIC_API_V2_BASE } from './WpNetworkConstants';
import { WpComRestClient } from './WpComRestClient';
import { WpHttpMethod } from './model/WpNetworkTypes';
import { WpHttpTransport } from './WpHttpTransport';
import { WpComAuthProvider } from './WpComAuthProvider';

const BOT_ID: string = 'jetpack-workflow-chat_mobile_support';

export interface UnifiedMessageJson {
  id?: string | number;
  author?: string;
  text?: string;
  message?: string;
  timestamp?: string;
  date?: string;
  author_id?: number;
}

export interface UnifiedConversationsListResponse {
  conversations?: UnifiedConversationJson[];
}

export interface UnifiedConversationJson {
  id?: number;
  title?: string;
  description?: string;
  status?: string;
  can_accept_reply?: boolean;
  created_at?: string;
  updated_at?: string;
  messages?: UnifiedMessageJson[];
  is_bot?: boolean;
}

export class UnifiedSupportRestService {
  static async listConversations(): Promise<UnifiedConversationJson[] | undefined> {
    const client = new WpComRestClient();
    const resp = await client.getV2('mobile-support/unified-conversations');
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      return undefined;
    }
    const parsed = JSON.parse(resp.body) as UnifiedConversationJson[] | UnifiedConversationsListResponse;
    if (Array.isArray(parsed)) {
      return parsed;
    }
    if (parsed.conversations !== undefined) {
      return parsed.conversations;
    }
    return [];
  }
  private static conversationUrl(id: number): string {
    return `${WPCOM_PUBLIC_API_V2_BASE}mobile-support/unified-conversations/${id}`;
  }

  private static botUrl(): string {
    return `${WPCOM_PUBLIC_API_V2_BASE}odie/chat/${BOT_ID}`;
  }

  static async loadConversation(id: number): Promise<UnifiedConversationJson | undefined> {
    if (id <= 0) {
      return undefined;
    }
    const client = new WpComRestClient();
    const path = `mobile-support/unified-conversations/${id}`;
    const resp = await client.getV2(path);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      return undefined;
    }
    return JSON.parse(resp.body) as UnifiedConversationJson;
  }

  static async replyToConversation(
    id: number,
    message: string,
    encryptedLogIds: string[] = []
  ): Promise<UnifiedConversationJson | undefined> {
    const boundary = `----wpsupport${Date.now()}`;
    const parts: string[] = [];
    parts.push(`--${boundary}\r\nContent-Disposition: form-data; name="message"\r\n\r\n${message}\r\n`);
    for (let i = 0; i < encryptedLogIds.length; i++) {
      parts.push(`--${boundary}\r\nContent-Disposition: form-data; name="encrypted_log_ids[]"\r\n\r\n${encryptedLogIds[i]}\r\n`);
    }
    parts.push(`--${boundary}--\r\n`);
    const body = parts.join('');
    const transport = WpHttpTransport.getShared();
    const resp = await transport.execute({
      method: WpHttpMethod.POST,
      url: UnifiedSupportRestService.conversationUrl(id),
      body,
      headers: {
        'Content-Type': `multipart/form-data; boundary=${boundary}`
      },
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      return undefined;
    }
    return JSON.parse(resp.body) as UnifiedConversationJson;
  }

  static async createBotConversation(message: string, userId: number): Promise<UnifiedConversationJson | undefined> {
    const client = new WpComRestClient();
    const resp = await client.postV2(`odie/chat/${BOT_ID}`, JSON.stringify({ message: message, user_id: userId }));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      return undefined;
    }
    return JSON.parse(resp.body) as UnifiedConversationJson;
  }
}