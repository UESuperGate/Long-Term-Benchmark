export interface MediaPickerPageArgs {
  title?: string;
  source?: string;
  systemPickerEnabled?: boolean;
  queueResults?: boolean;
  localPostId?: number;
  allowedTypes?: string[];
}

@ObservedV2
export class MediaPickerPageViewModel {
  @Trace title: string = '';
  @Trace systemPickerEnabled: boolean = false;
  systemPickerType: string = '';
  @Trace source: string = 'wordpress';
  queueResults: boolean = false;
  localPostId: number = 0;
  allowedTypes: string[] = [];

  configure(args: MediaPickerPageArgs): void {
    this.title = args.title ?? '';
    const rawSource = args.source ?? 'wordpress';
    this.source = rawSource.toLowerCase() === 'device' ? 'device' :
      (rawSource.toLowerCase() === 'stock' ? 'stock' : 'wordpress');
    this.systemPickerEnabled = args.systemPickerEnabled ?? (this.source === 'device');
    this.queueResults = args.queueResults ?? false;
    this.localPostId = args.localPostId ?? 0;
    this.allowedTypes = args.allowedTypes ?? [];
  }
}
