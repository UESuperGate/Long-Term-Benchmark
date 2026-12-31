import { Badge } from '../model/SelectFeaturedBadgePage/Badge';

export type SelectFeaturedBadgeStage = 'init' | 'ready' | 'saving';
export type SelectFeaturedBadgeSnackbar = 'none' | 'failedToUpdateProfile';

function mockBadge(id: string, name: string): Badge {
  return {
    id,
    category: 'donor',
    name,
    description: '',
    imageUrl: '',
    imageDensity: 'xxxhdpi',
    expirationTimestamp: Number.MAX_SAFE_INTEGER,
    visible: true,
    duration: 0
  };
}

// TODO(data-layer): Observe Recipient.self() and load unexpired badges from the profile repository.
const MOCK_BADGES: Badge[] = [
  mockBadge('star', 'Signal Star'),
  mockBadge('planet', 'Signal Planet'),
  mockBadge('heart', 'Signal Heart')
];

@ObservedV2
export class SelectFeaturedBadgePageViewModel {
  @Trace stage: SelectFeaturedBadgeStage = 'init';
  @Trace selectedBadge: Badge | null = null;
  @Trace badges: Badge[] = [];
  @Trace snackbar: SelectFeaturedBadgeSnackbar = 'none';

  constructor() {
    const unexpired = MOCK_BADGES;
    this.badges = unexpired;
    this.selectedBadge = unexpired.length > 1 ? unexpired[1] : (unexpired.length > 0 ? unexpired[0] : null);
    this.stage = 'ready';
  }

  canSave(): boolean {
    return this.stage === 'ready' && this.selectedBadge !== null;
  }

  onBadgeClicked(badge: Badge): void {
    this.selectedBadge = badge;
  }

  dismissSnackbar(): void {
    this.snackbar = 'none';
  }

  save(): boolean {
    if (!this.canSave() || this.selectedBadge === null) {
      return false;
    }
    this.stage = 'saving';
    // TODO(data-layer): BadgeRepository.setFeaturedBadge(selectedBadge); on failure set snackbar and stage ready.
    this.stage = 'ready';
    return true;
  }

  simulateSaveFailureForPreview(): void {
    this.stage = 'ready';
    this.snackbar = 'failedToUpdateProfile';
  }
}