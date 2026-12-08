/* Port of settings/RemoteConfig.kt (r/50610): the `androidv1` section of the remote configuration. */
import { WikipediaApp } from '../WikipediaApp';

function optBoolean(json: Record<string, Object>, key: string): boolean | null {
  const value = json[key];
  return typeof value === 'boolean' ? value : null;
}

export class RemoteConfigAndroidV1 {
  hybridSearchEnabled: boolean | null;
  hybridSearchLanguages: string[] | null;
  newArticlesWithinInterestEnabled: boolean | null;
  visualEditorEnabled: boolean | null;
  readAloudLeadSectionEnabled: boolean | null;

  constructor(json: Record<string, Object>) {
    this.hybridSearchEnabled = optBoolean(json, 'hybridSearchEnabled');
    const languages = json['hybridSearchLanguages'];
    this.hybridSearchLanguages = Array.isArray(languages) ? languages as string[] : null;
    this.newArticlesWithinInterestEnabled = optBoolean(json, 'newArticlesWithinInterestEnabled');
    this.visualEditorEnabled = optBoolean(json, 'visualEditorEnabled');
    this.readAloudLeadSectionEnabled = optBoolean(json, 'readAloudLeadSectionEnabled');
  }
}

export class RemoteConfigImpl {
  androidv1: RemoteConfigAndroidV1 | null;

  constructor(json: Record<string, Object>) {
    const section = json['androidv1'];
    this.androidv1 = section !== undefined && section !== null && typeof section === 'object'
      ? new RemoteConfigAndroidV1(section as Record<string, Object>) : null;
  }
}

export class RemoteConfig {
  static config(): RemoteConfigImpl {
    return new RemoteConfigImpl(WikipediaApp.instance().remoteConfigStore.json());
  }
}
