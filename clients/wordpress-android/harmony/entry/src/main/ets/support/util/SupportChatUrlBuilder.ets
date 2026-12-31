import { util } from '@kit.ArkTS';

const CHAT_ASSET_DOMAIN: string = 'appassets.androidplatform.net';

export class SupportChatUrlBuilder {
  private static chatId: string = util.generateRandomUUID(true);

  static resetChatId(): void {
    SupportChatUrlBuilder.chatId = util.generateRandomUUID(true);
  }

  static getChatId(): string {
    return SupportChatUrlBuilder.chatId;
  }

  static buildLocalWidgetUrl(
    docsBotId: string,
    inputPlaceholder: string,
    firstMessage: string,
    getSupportLabel: string
  ): string {
    const params: string[] = [];
    params.push(`id=${encodeURIComponent(docsBotId)}`);
    params.push(`chatId=${encodeURIComponent(SupportChatUrlBuilder.chatId)}`);
    params.push(`inputPlaceholder=${encodeURIComponent(inputPlaceholder)}`);
    params.push(`firstMessage=${encodeURIComponent(firstMessage)}`);
    params.push(`getSupport=${encodeURIComponent(getSupportLabel)}`);
    return `https://${CHAT_ASSET_DOMAIN}/assets/support_chat_widget.html?${params.join('&')}`;
  }

  static isTrustedAssetUrl(url: string): boolean {
    return url.includes(CHAT_ASSET_DOMAIN) && url.includes('/assets/');
  }
}