import { WikipediaApp } from '../WikipediaApp';

export class RemoteConfigAndroidV1 {
  readonly semanticSearchEnabledv2: boolean | null;
  readonly semanticSearchLanguagesv2: string[] | null;

  constructor(json: Record<string, Object>) {
    const enabled = json['semanticSearchEnabledv2'];
    this.semanticSearchEnabledv2 = typeof enabled === 'boolean' ? enabled : null;
    const langs = json['semanticSearchLanguagesv2'];
    if (Array.isArray(langs)) {
      const items = langs as Object[];
      const result: string[] = [];
      for (let i = 0; i < items.length; i++) {
        if (typeof items[i] === 'string') {
          result.push(items[i] as string);
        }
      }
      this.semanticSearchLanguagesv2 = result;
    } else {
      this.semanticSearchLanguagesv2 = null;
    }
  }
}

export class RemoteConfigImpl {
  readonly androidv1: RemoteConfigAndroidV1 | null;

  constructor(json: Record<string, Object>) {
    const raw = json['androidv1'];
    if (raw !== undefined && raw !== null && typeof raw === 'object' && !Array.isArray(raw)) {
      this.androidv1 = new RemoteConfigAndroidV1(raw as Record<string, Object>);
    } else {
      this.androidv1 = null;
    }
  }
}

export class RemoteConfig {
  static config(): RemoteConfigImpl {
    return new RemoteConfigImpl(WikipediaApp.instance().remoteConfigStore.json());
  }
}
