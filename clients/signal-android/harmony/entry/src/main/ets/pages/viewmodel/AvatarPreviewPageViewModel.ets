@ObservedV2
export class AvatarPreviewPageViewModel {
  // TODO(data-layer): Load from recipient_id navigation param.
  @Trace displayName: string = 'Contact'
  @Trace useFallbackAvatar: boolean = true
  @Trace imageScale: number = 1
}