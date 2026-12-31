import { BadgeModel, BOOST_BADGE_ID, createMockBadge } from '../model/BadgesOverviewPage/BadgeModel';

export enum BadgesOverviewStage {
  INIT = 0,
  READY = 1,
  UPDATING_BADGE_DISPLAY_STATE = 2
}

export enum BadgesOverviewSnackbar {
  NONE = 0,
  FAILED_TO_UPDATE_PROFILE = 1
}

@ObservedV2
export class BadgesOverviewPageViewModel {
  @Trace stage: BadgesOverviewStage = BadgesOverviewStage.READY;
  @Trace badges: BadgeModel[] = [];
  @Trace featuredBadge: BadgeModel | null = null;
  @Trace displayBadgesOnProfile: boolean = true;
  @Trace fadedBadgeId: string | null = null;
  @Trace hasUnexpiredBadges: boolean = true;
  @Trace hasInternet: boolean = true;
  @Trace viewedBadge: BadgeModel | null = null;
  @Trace expiredBadge: BadgeModel | null = null;
  @Trace snackbar: BadgesOverviewSnackbar = BadgesOverviewSnackbar.NONE;
  // STATE-CONST: ExpiredBadgeSheetEntry.kt:45 — isLikelyASustainer from InAppPaymentsRepository until data-layer migrates.
  isLikelyASustainer: boolean = false;
  // STATE-CONST: ViewBadgeSheetContent uses recipient short name; mocked until Recipient.self() migrates (ViewBadgeSheetEntry.kt:72).
  // TODO(data-layer): Recipient.self() short display name.
  @Trace selfShortName: string = 'You';

  constructor() {
  // TODO(data-layer): BadgesOverviewRepository.observeSelf(), connection, and faded badge id.
    this.badges = [
      createMockBadge('star', 'Signal Star'),
      createMockBadge('planet', 'Signal Planet'),
      createMockBadge('heart', 'Signal Heart'),
      createMockBadge(BOOST_BADGE_ID, 'Signal Boost', 1)
    ];
    this.featuredBadge = this.badges[0];
    this.hasUnexpiredBadges = this.badges.some((badge: BadgeModel) => !badge.isExpired());
  }

  canChangeSettings(): boolean {
    return this.stage === BadgesOverviewStage.READY && this.hasUnexpiredBadges && this.hasInternet;
  }

  onBadgeClicked(badge: BadgeModel): void {
    if (badge.isExpired() || badge.id === this.fadedBadgeId) {
      this.expiredBadge = badge;
    } else {
      this.viewedBadge = badge;
    }
  }

  onBadgeClickedById(badgeId: string): void {
    const badge = this.badges.find((b: BadgeModel) => b.id === badgeId);
    if (badge !== undefined) {
      this.onBadgeClicked(badge);
    }
  }

  onDisplayBadgesToggled(enabled: boolean): void {
    if (!this.canChangeSettings()) {
      return;
    }
    this.displayBadgesOnProfile = enabled;
    this.stage = BadgesOverviewStage.UPDATING_BADGE_DISPLAY_STATE;
    // TODO(data-layer): BadgesOverviewRepository.setDisplayBadgesOnProfile(enabled).
    this.stage = BadgesOverviewStage.READY;
  }

  dismissViewedBadge(): void {
    this.viewedBadge = null;
  }

  dismissExpiredBadge(): void {
    this.expiredBadge = null;
  }

  dismissSnackbar(): void {
    this.snackbar = BadgesOverviewSnackbar.NONE;
  }
}