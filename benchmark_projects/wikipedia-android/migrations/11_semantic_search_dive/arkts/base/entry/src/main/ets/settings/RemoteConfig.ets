import { WikipediaApp } from '../WikipediaApp';

export class RemoteConfigAndroidV1 {
  readonly hybridSearchEnabled: boolean | null;
  readonly hybridSearchLanguages: string[] | null;

  constructor(json: Record<string, Object>) {
    const enabled = json['hybridSearchEnabled'];
    this.hybridSearchEnabled = typeof enabled === 'boolean' ? enabled : null;
    const langs = json['hybridSearchLanguages'];
    if (Array.isArray(langs)) {
      const items = langs as Object[];
      const result: string[] = [];
      for (let i = 0; i < items.length; i++) {
        if (typeof items[i] === 'string') {
          result.push(items[i] as string);
        }
      }
      this.hybridSearchLanguages = result;
    } else {
      this.hybridSearchLanguages = null;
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
