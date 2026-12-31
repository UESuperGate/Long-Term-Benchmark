import { notificationManager } from '@kit.NotificationKit';
import { PENDING_DRAFTS_NOTIFICATION_BASE_ID } from '../../model/PendingDraftNotificationPage/PendingDraftNotificationTypes';

export interface PendingDraftNotificationContent {
  postId: number;
  isPage: boolean;
  message: string;
  titleResource: Resource;
  contentTitleResource: Resource;
}

export class PendingDraftNotificationPublisher {
  static makeNotificationId(localPostId: number): number {
    return PENDING_DRAFTS_NOTIFICATION_BASE_ID + localPostId;
  }

  static async publish(content: PendingDraftNotificationContent): Promise<boolean> {
    const notificationId: number = PendingDraftNotificationPublisher.makeNotificationId(content.postId);
    try {
      const request: notificationManager.NotificationRequest = {
        id: notificationId,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: content.message,
            text: content.message,
            additionalText: content.message
          }
        }
      };
      await notificationManager.publish(request);
      return true;
    } catch (_error) {
      return false;
    }
  }

  static async dismiss(localPostId: number): Promise<void> {
    const notificationId: number = PendingDraftNotificationPublisher.makeNotificationId(localPostId);
    try {
      await notificationManager.cancel(notificationId);
    } catch (_error) {
      console.error(`PendingDraftNotificationPublisher.dismiss failed id=${notificationId}`);
    }
  }

  static async handleIgnore(localPostId: number): Promise<void> {
    if (localPostId !== 0) {
      await PendingDraftNotificationPublisher.dismiss(localPostId);
    }
  }

  static async handleDismiss(localPostId: number): Promise<void> {
    console.info(`PendingDraftNotificationPublisher.handleDismiss post=${localPostId}`);
  }
}