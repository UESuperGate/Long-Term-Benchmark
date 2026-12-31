@ObservedV2
export class StickerPackPreviewActivityV2PageViewModel {
  // TODO(data-layer): load the pack from the incoming URI and sticker repository.
  @Trace loading: boolean = true;
  @Trace installed: boolean = false;
  @Trace title: string = '';
  @Trace author: string = '';
  @Trace stickerIds: string[] = [];
}
