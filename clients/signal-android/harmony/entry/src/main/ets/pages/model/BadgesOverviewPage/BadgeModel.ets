import { Badge } from '../../model/SelectFeaturedBadgePage/Badge';

export const BOOST_BADGE_ID: string = 'BOOST';
export const GIFT_BADGE_ID: string = 'GIFT';

export class BadgeModel {
  id: string = '';
  name: string = '';
  description: string = '';
  expirationTimestamp: number = 0;

  isExpired(): boolean {
    return this.expirationTimestamp < Date.now() && this.expirationTimestamp > 0;
  }

  isBoost(): boolean {
    return this.id === BOOST_BADGE_ID;
  }

  isGift(): boolean {
    return this.id === GIFT_BADGE_ID;
  }

  isSubscription(): boolean {
    return !this.isBoost() && !this.isGift();
  }
}

export function createMockBadge(id: string, name: string, expirationTimestamp: number = Number.MAX_SAFE_INTEGER): BadgeModel {
  const badge = new BadgeModel();
  badge.id = id;
  badge.name = name;
  badge.expirationTimestamp = expirationTimestamp;
  return badge;
}

export function badgeModelToBadge(model: BadgeModel): Badge {
  return {
    id: model.id,
    category: 'donor',
    name: model.name,
    description: model.description,
    imageUrl: '',
    imageDensity: 'xxxhdpi',
    expirationTimestamp: model.expirationTimestamp,
    visible: true,
    duration: 0
  };
}

export function badgeToBadgeModel(badge: Badge): BadgeModel {
  const model = new BadgeModel();
  model.id = badge.id;
  model.name = badge.name;
  model.description = badge.description;
  model.expirationTimestamp = badge.expirationTimestamp;
  return model;
}