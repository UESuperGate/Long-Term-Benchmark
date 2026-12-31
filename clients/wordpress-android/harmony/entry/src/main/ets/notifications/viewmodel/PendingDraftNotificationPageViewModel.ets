import { PendingDraftNotificationMessageBuilder } from '../model/PendingDraftNotificationPage/PendingDraftNotificationMessageBuilder';
import {
  PendingDraftNotificationLaunchParams,
  PendingDraftPostSnapshot
} from '../model/PendingDraftNotificationPage/PendingDraftNotificationTypes';
import { PendingDraftNotificationPublisher } from '../components/PendingDraftNotificationPage/PendingDraftNotificationPublisher';
import { localPostDraftRepository } from '../model/LocalPostDraftRepository';
import { PendingDraftScheduleHelper } from '../components/PendingDraftNotificationPage/PendingDraftScheduleHelper';

export type PendingDraftRouteTarget = 'none' | 'editor' | 'posts' | 'pages' | 'siteError';

@ObservedV2
export class PendingDraftNotificationPageViewModel {
  @Trace postId: number = 0;
  @Trace isPage: boolean = false;
  @Trace routeTarget: PendingDraftRouteTarget = 'none';
  @Trace previewMessage: string = '';
  @Trace selectedSiteAvailable: boolean = true;
  private untitledLabel: string = '(Untitled)';

  setUntitledLabel(label: string): void {
    this.untitledLabel = label;
  }

  loadLaunchParams(params: PendingDraftNotificationLaunchParams): void {
    this.postId = params.postId ?? 0;
    this.isPage = params.isPage ?? false;
    this.routeTarget = 'none';
  }

  async resolvePost(localId: number): Promise<PendingDraftPostSnapshot | null> {
    if (localId === 0) {
      return null;
    }
    return await localPostDraftRepository.findByLocalId(localId);
  }

  shouldBuildNotification(localId: number, status: string): boolean {
    if (localId === 0) {
      return false;
    }
    return status === 'draft';
  }

  async preparePreviewMessage(): Promise<void> {
    const post: PendingDraftPostSnapshot | null = await this.resolvePost(this.postId);
    if (post === null) {
      return;
    }
    const title: string =
      PendingDraftNotificationMessageBuilder.displayTitle(post.title, this.untitledLabel);
    this.previewMessage =
      PendingDraftNotificationMessageBuilder.buildBody(title, post.dateLocallyChangedMs, Date.now(), this.postId);
  }

  async buildAndShowNotificationForPost(localId: number): Promise<void> {
    const post: PendingDraftPostSnapshot | null = await this.resolvePost(localId);
    if (post === null || !this.shouldBuildNotification(localId, post.status)) {
      return;
    }
    const title: string =
      PendingDraftNotificationMessageBuilder.displayTitle(post.title, this.untitledLabel);
    const body: string = PendingDraftNotificationMessageBuilder.buildBody(
      title, post.dateLocallyChangedMs, Date.now(), localId);
    this.previewMessage = body;
    await PendingDraftNotificationPublisher.publish({
      postId: localId,
      isPage: post.isPage,
      message: body,
      titleResource: $r('app.string.app_name'),
      contentTitleResource: $r('app.string.app_name')
    });
    PendingDraftScheduleHelper.scheduleNextNotifications(localId, post.dateLocallyChangedMs, Date.now());
  }

  async handleNotificationOpen(selectedSiteAvailable: boolean): Promise<void> {
    this.selectedSiteAvailable = selectedSiteAvailable;
    await PendingDraftNotificationPublisher.dismiss(this.postId);
    if (!selectedSiteAvailable) {
      this.routeTarget = 'siteError';
      return;
    }
    if (this.postId === 0) {
      this.routeTarget = this.isPage ? 'pages' : 'posts';
      return;
    }
    const post: PendingDraftPostSnapshot | null = await this.resolvePost(this.postId);
    if (post === null) {
      this.routeTarget = this.isPage ? 'pages' : 'posts';
      return;
    }
    this.routeTarget = 'editor';
    this.isPage = post.isPage;
  }
}