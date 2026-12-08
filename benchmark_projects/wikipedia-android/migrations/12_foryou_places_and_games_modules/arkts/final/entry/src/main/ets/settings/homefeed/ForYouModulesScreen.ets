export class ForYouModuleTypeEntry {
  readonly key: string;
  readonly ordinal: number;
  readonly title: string;
  readonly subtitle: string;

  constructor(key: string, ordinal: number, title: string, subtitle: string) {
    this.key = key;
    this.ordinal = ordinal;
    this.title = title;
    this.subtitle = subtitle;
  }
}

export class ForYouModuleType {
  static readonly BASED_ON_INTEREST: ForYouModuleTypeEntry = new ForYouModuleTypeEntry(
    'BASED_ON_INTEREST',
    0,
    'Based on your interests',
    'Articles related to topics and articles you follow'
  );
  static readonly BECAUSE_YOU_READ: ForYouModuleTypeEntry = new ForYouModuleTypeEntry(
    'BECAUSE_YOU_READ',
    1,
    'Because you read',
    'Articles related to your reading history'
  );
  static readonly CONTINUE_READING: ForYouModuleTypeEntry = new ForYouModuleTypeEntry(
    'CONTINUE_READING',
    2,
    'Continue reading',
    'Articles you started reading or saved'
  );
  static readonly PLACES_OF_INTEREST: ForYouModuleTypeEntry = new ForYouModuleTypeEntry(
    'PLACES_OF_INTEREST',
    3,
    'Places of interest',
    'Articles nearby your last location in Places'
  );
  static readonly GAMES: ForYouModuleTypeEntry = new ForYouModuleTypeEntry(
    'GAMES',
    4,
    'Games',
    'Daily games based on Wikipedia content'
  );

  static entries(): ForYouModuleTypeEntry[] {
    return [
      ForYouModuleType.BASED_ON_INTEREST,
      ForYouModuleType.BECAUSE_YOU_READ,
      ForYouModuleType.CONTINUE_READING,
      ForYouModuleType.PLACES_OF_INTEREST,
      ForYouModuleType.GAMES
    ];
  }

  static ordinalOf(key: string): number {
    const all = ForYouModuleType.entries();
    for (let i = 0; i < all.length; i++) {
      if (all[i].key === key) {
        return all[i].ordinal;
      }
    }
    return 999;
  }
}
