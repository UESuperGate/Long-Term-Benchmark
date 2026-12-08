export class InvokeSource {
  static readonly SEARCH: InvokeSource = new InvokeSource('search');
  static readonly FEED_BAR: InvokeSource = new InvokeSource('feed_bar');
  static readonly PLACES: InvokeSource = new InvokeSource('places');
  static readonly VOICE: InvokeSource = new InvokeSource('voice');
  static readonly INTENT_SHARE: InvokeSource = new InvokeSource('intent_share');
  static readonly INTENT_PROCESS_TEXT: InvokeSource = new InvokeSource('intent_process_text');
  static readonly INTENT_UNKNOWN: InvokeSource = new InvokeSource('intent_unknown');
  static readonly PAGE_ACTIVITY: InvokeSource = new InvokeSource('page_activity');

  readonly value: string;

  private constructor(value: string) {
    this.value = value;
  }

  static fromValue(value: string | null): InvokeSource {
    if (value === null) {
      return InvokeSource.SEARCH;
    }
    const lower = value.toLowerCase();
    const all: InvokeSource[] = [
      InvokeSource.SEARCH, InvokeSource.FEED_BAR, InvokeSource.PLACES, InvokeSource.VOICE,
      InvokeSource.INTENT_SHARE, InvokeSource.INTENT_PROCESS_TEXT, InvokeSource.INTENT_UNKNOWN, InvokeSource.PAGE_ACTIVITY
    ];
    for (let i = 0; i < all.length; i++) {
      if (all[i].value === lower) {
        return all[i];
      }
    }
    return InvokeSource.SEARCH;
  }
}

export class Constants {
  static readonly INTENT_EXTRA_INVOKE_SOURCE: string = 'invokeSource';
}
