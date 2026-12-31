export interface CropPageParams {
  inputFilePath?: string;
  outputFileExtension?: string;
  shouldReturnToPreviewScreen?: boolean;
}

@ObservedV2
export class CropPageViewModel {
  @Trace inputFilePath: string = '';
  @Trace loading: boolean = true;
  @Trace loadFailed: boolean = false;
  @Trace saveFailed: boolean = false;
  @Trace tab: number = 0;
  @Trace ratio: number = 2;
  @Trace rotation: number = 0;
  @Trace scale: number = 1;

  initialize(params: CropPageParams): void {
    this.inputFilePath = params.inputFilePath ?? '';
    this.loading = this.inputFilePath.length > 0;
    this.loadFailed = this.inputFilePath.length === 0;
  }

  loaded(): void { this.loading = false; this.loadFailed = false; }
  failed(): void { this.loading = false; this.loadFailed = true; }
  retry(): void { this.loadFailed = false; this.loading = true; }
  // TODO(data-layer): image editing adapter must crop and persist the output before reporting success.
  save(): void { this.saveFailed = true; }
}
