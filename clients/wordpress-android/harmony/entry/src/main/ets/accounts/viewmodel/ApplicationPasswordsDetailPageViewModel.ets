import {
  ApplicationPasswordDetailParams,
  ApplicationPasswordDetailRecord
} from '../model/ApplicationPasswordsDetailPage/ApplicationPasswordDetailModels';

@ObservedV2
export class ApplicationPasswordsDetailPageViewModel {
  @Trace found: boolean = false;
  @Trace title: string = '';
  @Trace name: string = '';
  @Trace created: string = '';
  @Trace lastUsed: string = '';
  @Trace lastUsedNever: boolean = true;
  @Trace lastIp: string = '';
  @Trace lastIpMissing: boolean = true;
  private params: ApplicationPasswordDetailParams | undefined;

  initialize(params: ApplicationPasswordDetailParams | undefined): void {
    this.params = params;
    this.load();
  }

  load(): void {
  // TODO(data-layer): resolve password by uuid from ApplicationPasswordsListPage2 cache or site API.
    const params = this.params;
    const uuid = params?.uuid ?? '';
    if (uuid.length === 0) {
      this.found = false;
      this.title = '';
      return;
    }
    const record = this.resolveRecord(uuid, params);
    if (record === undefined) {
      this.found = false;
      this.title = '';
      return;
    }
    this.found = true;
    this.title = record.name;
    this.name = record.name;
    this.created = ApplicationPasswordsDetailPageViewModel.formatUtcDate(record.createdIso);
    this.lastUsedNever = record.lastUsedIso.length === 0;
    this.lastUsed = this.lastUsedNever ? '' : ApplicationPasswordsDetailPageViewModel.formatUtcDate(record.lastUsedIso);
    this.lastIpMissing = record.lastIp.length === 0;
    this.lastIp = record.lastIp;
  }

  private resolveRecord(
    uuid: string,
    params: ApplicationPasswordDetailParams | undefined
  ): ApplicationPasswordDetailRecord | undefined {
    if (params !== undefined && params.mock_name !== undefined) {
      const name = params.mock_name;
      const createdIso = params.mock_created_iso ?? '2024-01-15T00:00:00Z';
      const lastUsedIso = params.mock_last_used_iso ?? '';
      const lastIp = params.mock_last_ip ?? '';
      return { uuid: uuid, name: name, createdIso: createdIso, lastUsedIso: lastUsedIso, lastIp: lastIp };
    }
    const preview = ApplicationPasswordsDetailPageViewModel.previewCatalog;
    for (let index = 0; index < preview.length; index++) {
      if (preview[index].uuid === uuid) {
        return preview[index];
      }
    }
    return undefined;
  }

  private static formatUtcDate(iso: string): string {
    const date = new Date(iso);
    const year = date.getUTCFullYear();
    const month = date.getUTCMonth() + 1;
    const day = date.getUTCDate();
    const monthText = month < 10 ? `0${month}` : `${month}`;
    const dayText = day < 10 ? `0${day}` : `${day}`;
    return `${year}/${monthText}/${dayText}`;
  }

  private static previewCatalog: ApplicationPasswordDetailRecord[] = [
    {
      uuid: 'preview-wordpress-mobile',
      name: 'WordPress Mobile',
      createdIso: '2024-03-10T00:00:00Z',
      lastUsedIso: '2024-12-01T00:00:00Z',
      lastIp: '192.0.2.10'
    },
    {
      uuid: 'preview-jetpack',
      name: 'Jetpack',
      createdIso: '2023-11-05T00:00:00Z',
      lastUsedIso: '',
      lastIp: ''
    }
  ];
}