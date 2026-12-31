import { abilityAccessCtrl } from '@kit.AbilityKit';
import type { Context } from '@kit.AbilityKit';
import { MediaSendArgs, MediaSendRoute } from '../../media/MediaSendFlowTypes';
import { MessageSender } from '../../messaging/MessageSender';
import { SignalStore } from '../../preferences/SignalStore';

export enum MediaPermissionState {
  UNKNOWN = 0,
  DENIED = 1,
  GRANTED = 2,
}

@ObservedV2
export class MediaSendV3PageViewModel {
  @Trace route: MediaSendRoute = MediaSendRoute.GALLERY
  @Trace permissionState: MediaPermissionState = MediaPermissionState.UNKNOWN
  @Trace selectedMediaIds: string[] = []
  @Trace message: string = ''
  @Trace showDiscardDialog: boolean = false
  @Trace showQuickRestoreSheet: boolean = false
  @Trace sendInProgress: boolean = false
  @Trace snackbar: string = ''
  @Trace maxSelection: number = 32
  @Trace isStory: boolean = false
  @Trace isCameraFirst: boolean = false
  @Trace galleryFolders: string[] = []
  @Trace galleryItems: string[] = []
  @Trace viewOnce: boolean = false
  @Trace scheduledTimeMs: number = 0
  private context: Context | undefined

  bindContext(context: Context): void {
    this.context = context
  }

  applyArgs(args: MediaSendArgs | undefined): void {
    this.isCameraFirst = args?.isCameraFirst === true
    this.isStory = args?.isStory === true
    this.maxSelection = args?.maxSelection ?? 32
    if (args?.asTextStory === true) {
      this.route = MediaSendRoute.CAPTURE
    } else if (this.isCameraFirst) {
      this.route = MediaSendRoute.CAPTURE
    } else if ((args?.initialMediaCount ?? 0) > 0) {
      this.route = MediaSendRoute.EDIT
    } else {
      this.route = MediaSendRoute.GALLERY
    }
    if (args?.isForQuickRestore === true) {
      this.showQuickRestoreSheet = true
    }
  }

  async refreshPermission(): Promise<void> {
    if (this.context === undefined) {
      return
    }
    const atManager = abilityAccessCtrl.createAtManager()
    const tokenId = this.context.applicationInfo.accessTokenId
    const readStatus = await atManager.checkAccessToken(tokenId, 'ohos.permission.READ_IMAGEVIDEO')
    this.permissionState = readStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      ? MediaPermissionState.GRANTED
      : MediaPermissionState.DENIED
    if (this.permissionState === MediaPermissionState.GRANTED) {
      this.loadGalleryStub()
    }
  }

  async requestPermission(): Promise<void> {
    if (this.context === undefined) {
      return
    }
    const atManager = abilityAccessCtrl.createAtManager()
    await atManager.requestPermissionsFromUser(this.context, ['ohos.permission.READ_IMAGEVIDEO'])
    await this.refreshPermission()
  }

  toggleMediaSelection(id: string): void {
    const idx = this.selectedMediaIds.indexOf(id)
    if (idx >= 0) {
      this.selectedMediaIds = this.selectedMediaIds.filter((item) => item !== id)
      return
    }
    if (this.selectedMediaIds.length >= this.maxSelection) {
      this.snackbar = 'Maximum attachments selected'
      return
    }
    this.selectedMediaIds = [...this.selectedMediaIds, id]
  }

  goToEdit(): void {
    if (this.selectedMediaIds.length === 0) {
      return
    }
    this.route = MediaSendRoute.EDIT
  }

  goToCapture(): void {
    this.route = MediaSendRoute.CAPTURE
  }

  goToGallery(): void {
    this.route = MediaSendRoute.GALLERY
  }

  onCloseRequested(): void {
    if (this.selectedMediaIds.length === 0 && this.message.length === 0) {
      return
    }
    this.showDiscardDialog = true
  }

  confirmDiscard(): void {
    this.selectedMediaIds = []
    this.message = ''
    this.showDiscardDialog = false
  }

  cancelDiscard(): void {
    this.showDiscardDialog = false
  }

  setMessage(value: string): void {
    this.message = value
  }

  toggleViewOnce(): void {
    this.viewOnce = !this.viewOnce
    if (this.viewOnce) {
      this.snackbar = 'Photos and videos set to view once'
    }
  }

  async sendSelected(): Promise<void> {
    if (this.sendInProgress) {
      return
    }
    this.sendInProgress = true
    try {
      await MessageSender.sendMediaMessage({
        body: this.message,
        mediaCount: this.selectedMediaIds.length,
        story: this.isStory,
        viewOnce: this.viewOnce,
        scheduledAtMs: this.scheduledTimeMs,
      })
      this.selectedMediaIds = []
      this.message = ''
      this.route = MediaSendRoute.GALLERY
    } finally {
      this.sendInProgress = false
    }
  }

  dismissQuickRestore(): void {
    this.showQuickRestoreSheet = false
  }

  handleBack(): boolean {
    if (this.route === MediaSendRoute.EDIT) {
      this.route = this.isCameraFirst ? MediaSendRoute.CAPTURE : MediaSendRoute.GALLERY
      return true
    }
    if (this.route === MediaSendRoute.CAPTURE && !this.isCameraFirst) {
      this.route = MediaSendRoute.GALLERY
      return true
    }
    if (this.selectedMediaIds.length > 0 || this.message.length > 0) {
      this.onCloseRequested()
      return true
    }
    return false
  }

  needsRecipientSelection(): boolean {
    return !this.isStory && SignalStore.get().account.isRegistered
  }

  private loadGalleryStub(): void {
    this.galleryFolders = ['Camera', 'Downloads']
    this.galleryItems = ['media-1', 'media-2', 'media-3', 'media-4', 'media-5', 'media-6']
  }
}