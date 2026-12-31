export interface StickerSearchHit {
  packId: string;
  emoji: string;
  label: string;
  uri: string;
}

const PACK_CATALOG: StickerSearchHit[] = [
  { packId: 'zozmj', emoji: '🐻', label: 'Zozo', uri: 'sticker://zozmj/wave' },
  { packId: 'bandit', emoji: '🐱', label: 'Bandit', uri: 'sticker://bandit/hi' },
  { packId: 'swoon', emoji: '😍', label: 'Swoon', uri: 'sticker://swoon/heart' },
];

export class StickerSearchRepository {
  static search(query: string): StickerSearchHit[] {
    const q = query.trim().toLowerCase();
    if (q.length === 0) {
      return [];
    }
    return PACK_CATALOG.filter(
      (item) => item.label.toLowerCase().includes(q) || item.emoji.includes(q),
    );
  }

  static recentPacks(): string[] {
    return PACK_CATALOG.map((item) => item.packId);
  }
}