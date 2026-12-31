export type MlpPhase = 'loading' | 'content' | 'error';

export type PreviewThumbnailMode = 'MOBILE' | 'TABLET';

export class MlpCategoryChipUi {
  slug: string = '';
  title: string = '';
  emoji: string = '';
  selected: boolean = false;
}

export class MlpButtonsUi {
  createBlankPageVisible: boolean = true;
  createPageVisible: boolean = false;
  previewVisible: boolean = false;
  retryVisible: boolean = false;

  createOrRetryContainerVisible(): boolean {
    return this.createBlankPageVisible || this.retryVisible;
  }
}