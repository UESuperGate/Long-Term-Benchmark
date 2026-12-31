import { ApplicationPasswordRecord } from './model/ApplicationPasswordsListPage2/ApplicationPasswordRecord';

/** Nav detail resolves uuid against the latest list fetch. */
export class ApplicationPasswordListSessionCache {
  private static records: ApplicationPasswordRecord[] = [];

  static replaceAll(items: ApplicationPasswordRecord[]): void {
    ApplicationPasswordListSessionCache.records = items.slice();
  }

  static appendAll(items: ApplicationPasswordRecord[]): void {
    ApplicationPasswordListSessionCache.records = ApplicationPasswordListSessionCache.records.concat(items);
  }

  static findByUuid(uuid: string): ApplicationPasswordRecord | undefined {
    return ApplicationPasswordListSessionCache.records.find((r) => r.uuid === uuid);
  }

  static clear(): void {
    ApplicationPasswordListSessionCache.records = [];
  }
}