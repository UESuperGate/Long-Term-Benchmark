export interface TLSerializedPacket {
  constructorId: number;
  typeName: string;
  payloadJson: string;
}

export class TLChatlistInvite {
  slug: string;
  title: string;
  peerIds: string[];

  constructor(slug: string, title: string, peerIds: string[]) {
    this.slug = slug;
    this.title = title;
    this.peerIds = peerIds.slice();
  }

  serialize(): TLSerializedPacket {
    return {
      constructorId: 0x1e4c9a11,
      typeName: 'chatlists.exportedChatlistInvite',
      payloadJson: JSON.stringify({ slug: this.slug, title: this.title, peerIds: this.peerIds }),
    };
  }

  static deserialize(packet: TLSerializedPacket): TLChatlistInvite | null {
    if (packet.constructorId !== 0x1e4c9a11) {
      return null;
    }
    const parsed = JSON.parse(packet.payloadJson) as TLChatlistInvite;
    return new TLChatlistInvite(parsed.slug, parsed.title, parsed.peerIds);
  }
}

export class TLStoryItem {
  storyId: number;
  viewsCount: number;
  reactionsCount: number;
  stealthActiveUntilMs: number;

  constructor(storyId: number, viewsCount: number, reactionsCount: number, stealthActiveUntilMs: number) {
    this.storyId = storyId;
    this.viewsCount = viewsCount;
    this.reactionsCount = reactionsCount;
    this.stealthActiveUntilMs = stealthActiveUntilMs;
  }

  serialize(): TLSerializedPacket {
    return {
      constructorId: 0x79b26a24,
      typeName: 'stories.storyItem',
      payloadJson: JSON.stringify({
        storyId: this.storyId,
        viewsCount: this.viewsCount,
        reactionsCount: this.reactionsCount,
        stealthActiveUntilMs: this.stealthActiveUntilMs,
      }),
    };
  }

  static deserialize(packet: TLSerializedPacket): TLStoryItem | null {
    if (packet.constructorId !== 0x79b26a24) {
      return null;
    }
    const parsed = JSON.parse(packet.payloadJson) as TLStoryItem;
    return new TLStoryItem(parsed.storyId, parsed.viewsCount, parsed.reactionsCount, parsed.stealthActiveUntilMs);
  }
}

export class TLStarGift {
  id: string;
  priceStars: number;
  limitedRemaining: number;
  visibleOnProfile: boolean;

  constructor(id: string, priceStars: number, limitedRemaining: number, visibleOnProfile: boolean) {
    this.id = id;
    this.priceStars = priceStars;
    this.limitedRemaining = limitedRemaining;
    this.visibleOnProfile = visibleOnProfile;
  }

  serialize(): TLSerializedPacket {
    return {
      constructorId: 0x49c577fd,
      typeName: 'payments.starGift',
      payloadJson: JSON.stringify({
        id: this.id,
        priceStars: this.priceStars,
        limitedRemaining: this.limitedRemaining,
        visibleOnProfile: this.visibleOnProfile,
      }),
    };
  }
}

export class TLObjectRegistry {
  private readonly knownConstructors: Set<number> = new Set<number>([0x1e4c9a11, 0x79b26a24, 0x49c577fd]);

  isKnownConstructor(constructorId: number): boolean {
    return this.knownConstructors.has(constructorId);
  }

  readSafe(packet: TLSerializedPacket): boolean {
    return this.isKnownConstructor(packet.constructorId) && packet.payloadJson.length > 0;
  }
}
