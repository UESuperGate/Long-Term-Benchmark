export type BadgeCategory = 'donor' | 'other' | 'testing';

export interface Badge {
  id: string;
  category: BadgeCategory;
  name: string;
  description: string;
  imageUrl: string;
  imageDensity: string;
  expirationTimestamp: number;
  visible: boolean;
  duration: number;
}

export function badgeEquals(a: Badge | null, b: Badge | null): boolean {
  if (a === null || b === null) {
    return a === b;
  }
  return a.id === b.id;
}

export function isBadgeExpired(badge: Badge): boolean {
  const now = Date.now();
  return badge.expirationTimestamp < now && badge.expirationTimestamp > 0;
}