import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { ReaderInterest } from '../viewmodel/ReaderPageViewModel';
import { ReaderNetworkGate } from './ReaderNetworkGate';

export class ReaderInterestsRepository {
  static async loadInterests(): Promise<ReaderInterest[]> {
    await ReaderNetworkGate.refresh();
    if (!ReaderNetworkGate.isAvailableSync()) {
      return [];
    }
    try {
      const response = await wpComRestClient.getV11('read/interests');
      const json = JSON.parse(response.body as string) as Record<string, Object>;
      const interests = json.interests as Array<Record<string, Object>> | undefined;
      if (interests === undefined) {
        return [];
      }
      const result: ReaderInterest[] = [];
      for (let i = 0; i < interests.length; i++) {
        const item = interests[i];
        result.push({ slug: String(item.slug ?? ''), title: String(item.title ?? '') });
      }
      return result;
    } catch (_e) {
      return [];
    }
  }

  static async saveSelected(slugs: string[]): Promise<boolean> {
    try {
      const response = await wpComRestClient.postV11('read/interests', { 'interests': slugs });
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_e) {
      return false;
    }
  }
}