/*
 * ArkTS port of NotLoggedInFlowNode.kt and ConfirmAccountProviderNode.kt (Element X Android v26.10.1, PR #7865 & #7918).
 */
import { Announcement, AnnouncementService } from '../announcement/Announcement';
import { FeatureFlagService, FeatureFlags, SessionData, SessionStore } from '../matrix/MatrixApi';

export type OnLoginDoneCallback = () => void;

export class NotLoggedInFlow {
  private sessionStore: SessionStore;
  private featureFlagService: FeatureFlagService;
  private announcementService: AnnouncementService;
  private onDone: OnLoginDoneCallback;

  constructor(
    sessionStore: SessionStore,
    featureFlagService: FeatureFlagService,
    announcementService: AnnouncementService,
    onDone: OnLoginDoneCallback
  ) {
    this.sessionStore = sessionStore;
    this.featureFlagService = featureFlagService;
    this.announcementService = announcementService;
    this.onDone = onDone;
  }

  onBuilt(): void {
    if (this.featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount)) {
      this.announcementService.onAnnouncementDismissed(Announcement.MultiAccount);
    }
  }

  onConfirmAccountProviderBackClick(): void {
    this.onDone();
  }

  completeLogin(sessionData: SessionData): void {
    this.sessionStore.addSession(sessionData);
    this.onDone();
  }
}
