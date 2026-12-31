// PreviewImageViewModel.kt and PreviewImageFragment.kt in libs/image-editor.
export interface EditImageInput {
  highResImgUrl: string;
  lowResImgUrl?: string;
  outputFileExtension?: string;
}

export interface EditImagePageParams {
  arg_edit_image_data?: EditImageInput[];
}

export interface EditImageOutput {
  outputFilePath: string;
}

export interface EditImageItem {
  highResImgUrl: string;
  lowResImgUrl: string;
  outputFileExtension: string;
  previewUrl: string;
  progress: boolean;
  retry: boolean;
  highResLoaded: boolean;
}

function cloneEditImageItems(items: EditImageItem[]): EditImageItem[] {
  const copy: EditImageItem[] = [];
  for (let i = 0; i < items.length; i++) {
    copy.push(items[i]);
  }
  return copy;
}

function replaceEditImageItem(items: EditImageItem[], index: number, next: EditImageItem): EditImageItem[] {
  const copy = cloneEditImageItems(items);
  copy[index] = next;
  return copy;
}

function mapInputToItem(item: EditImageInput): EditImageItem {
  const low = item.lowResImgUrl ?? '';
  const preview = item.lowResImgUrl ?? item.highResImgUrl;
  const mapped: EditImageItem = {
    highResImgUrl: item.highResImgUrl,
    lowResImgUrl: low,
    outputFileExtension: item.outputFileExtension ?? '',
    previewUrl: preview,
    progress: true,
    retry: false,
    highResLoaded: false
  };
  return mapped;
}

@ObservedV2
export class EditImagePageViewModel {
  @Trace items: EditImageItem[] = [];
  @Trace selectedPosition: number = 0;

  initialize(params: EditImagePageParams): void {
    // TODO(data-layer) Caller supplies the Android ARG_EDIT_IMAGE_DATA equivalents.
    const input = params.arg_edit_image_data ?? [];
    const mapped: EditImageItem[] = [];
    for (let i = 0; i < input.length; i++) {
      mapped.push(mapInputToItem(input[i]));
    }
    this.items = mapped;
  }

  get thumbnailVisible(): boolean {
    return this.items.length > 1;
  }

  get editActionsEnabled(): boolean {
    return this.items.length > this.selectedPosition && this.items[this.selectedPosition].highResLoaded;
  }

  select(position: number): void {
    this.selectedPosition = position;
  }

  imageLoaded(position: number): void {
    const item = this.items[position];
    if (item === undefined) { return; }
    if (item.previewUrl !== item.highResImgUrl) {
      const next: EditImageItem = {
        highResImgUrl: item.highResImgUrl,
        lowResImgUrl: item.lowResImgUrl,
        outputFileExtension: item.outputFileExtension,
        previewUrl: item.highResImgUrl,
        progress: true,
        retry: item.retry,
        highResLoaded: item.highResLoaded
      };
      this.items = replaceEditImageItem(this.items, position, next);
      return;
    }
    if (item.highResLoaded) { return; }
    const loaded: EditImageItem = {
      highResImgUrl: item.highResImgUrl,
      lowResImgUrl: item.lowResImgUrl,
      outputFileExtension: item.outputFileExtension,
      previewUrl: item.highResImgUrl,
      progress: false,
      retry: false,
      highResLoaded: true
    };
    this.items = replaceEditImageItem(this.items, position, loaded);
  }

  imageFailed(position: number): void {
    const item = this.items[position];
    if (item === undefined) { return; }
    if (item.previewUrl !== item.highResImgUrl) {
      const next: EditImageItem = {
        highResImgUrl: item.highResImgUrl,
        lowResImgUrl: item.lowResImgUrl,
        outputFileExtension: item.outputFileExtension,
        previewUrl: item.highResImgUrl,
        progress: item.progress,
        retry: item.retry,
        highResLoaded: item.highResLoaded
      };
      this.items = replaceEditImageItem(this.items, position, next);
      return;
    }
    if (item.retry) { return; }
    const failed: EditImageItem = {
      highResImgUrl: item.highResImgUrl,
      lowResImgUrl: item.lowResImgUrl,
      outputFileExtension: item.outputFileExtension,
      previewUrl: item.previewUrl,
      progress: false,
      retry: true,
      highResLoaded: false
    };
    this.items = replaceEditImageItem(this.items, position, failed);
  }

  retry(position: number): void {
    const item = this.items[position];
    if (item === undefined) { return; }
    const retrying: EditImageItem = {
      highResImgUrl: item.highResImgUrl,
      lowResImgUrl: item.lowResImgUrl,
      outputFileExtension: item.outputFileExtension,
      previewUrl: item.highResImgUrl,
      progress: true,
      retry: false,
      highResLoaded: item.highResLoaded
    };
    this.items = replaceEditImageItem(this.items, position, retrying);
  }

  cropResult(outputFilePath: string): void {
    const item = this.items[this.selectedPosition];
    if (item === undefined) { return; }
    const cropped: EditImageItem = {
      highResImgUrl: outputFilePath,
      lowResImgUrl: outputFilePath,
      outputFileExtension: item.outputFileExtension,
      previewUrl: outputFilePath,
      progress: true,
      retry: false,
      highResLoaded: false
    };
    this.items = replaceEditImageItem(this.items, this.selectedPosition, cropped);
  }

  outputPaths(): EditImageOutput[] {
    const outputs: EditImageOutput[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const out: EditImageOutput = { outputFilePath: this.items[i].highResImgUrl };
      outputs.push(out);
    }
    return outputs;
  }
}