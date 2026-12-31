export interface MediaBrowserArguments {
  media_browser_type?: string;
  filter?: number;
  launch_photo_picker?: boolean;
  showAudioTab?: boolean;
  canUpload?: boolean;
  showStockMedia?: boolean;
  quotaText?: string;
}

@ObservedV2
export class MediaBrowserPageViewModel {
  @Trace filter: number = 0;
  @Trace query: string = '';
  @Trace searching: boolean = false;
  @Trace showAudio: boolean = false;
  @Trace canFilter: boolean = true;
  @Trace canUpload: boolean = true;
  @Trace singleImage: boolean = false;
  @Trace stockMedia: boolean = false;
  @Trace quotaText: string = '';
  @Trace showCameraDialog: boolean = false;
  @Trace picker: boolean = false;
  @Trace canMultiselect: boolean = false;
  @Trace singlePicker: boolean = false;
  @Trace selectedIds: number[] = [];

  configure(args: MediaBrowserArguments): void {
    const type = args.media_browser_type ?? 'BROWSER';
    this.picker = type !== 'BROWSER';
    this.canMultiselect = type === 'MULTI_PICKER';
    this.singlePicker = this.picker && !this.canMultiselect;
    this.singleImage = type === 'SINGLE_IMAGE_PICKER' || type === 'GUTENBERG_IMAGE_PICKER';
    this.canFilter = type === 'BROWSER' || type === 'PICKER';
    this.canUpload = (args.canUpload ?? true) && type !== 'MULTI_PICKER';
    this.showAudio = args.showAudioTab ?? false;
    this.stockMedia = (args.showStockMedia ?? false) && type === 'BROWSER';
    this.quotaText = args.quotaText ?? '';
    this.filter = this.singleImage ? 1 : type === 'GUTENBERG_VIDEO_PICKER' ? 3 :
      type === 'GUTENBERG_SINGLE_AUDIO_FILE_PICKER' ? 4 : (args.filter ?? 0);
  }

  closeSearch(): void {
    this.searching = false;
    this.query = '';
  }
}
