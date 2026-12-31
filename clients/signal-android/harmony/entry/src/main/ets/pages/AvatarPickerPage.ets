import { AvatarPickerSelectableItem } from './components/AvatarPickerPage/AvatarPickerSelectableItem';
import { AvatarPickerAvatarImage } from './components/AvatarPickerPage/AvatarPickerAvatarImage';
import {
  AvatarPickerPageParams,
  PickerAvatar,
  avatarsEqual,
  pickerAvatarGridKey,
} from './model/AvatarPickerPage/AvatarPickerTypes';
import { TextAvatarBundle } from './model/TextAvatarCreationPage/TextAvatarTypes';
import { VectorAvatarBundle, VectorAvatarResult } from './model/VectorAvatarCreationPage/AvatarTypes';
import { AvatarPickerPageViewModel } from './viewmodel/AvatarPickerPageViewModel';
import { AvatarSelectionShellNavParams, PhotoEditorNavParams } from './NavigationParams';

interface TextAvatarRouteParams {
  textAvatar: TextAvatarBundle;
}

interface VectorAvatarRouteParams {
  vectorAvatar: VectorAvatarBundle;
}

interface TextChildPopResult {
  text?: TextAvatarBundle;
}

interface VectorChildPopResult {
  vector?: VectorAvatarResult;
}

@Builder
function AvatarPickerCameraButton(onTap: () => void) {
  Column({ space: 8 }) {
    Button({ type: ButtonType.Normal }) {
      Image($r('app.media.symbol_camera_24'))
        .width(24)
        .height(24)
    }
    .width(56)
    .height(56)
    .borderRadius(18)
    .backgroundColor($r('app.color.signal_colorSecondaryContainer'))
    .onClick(onTap)
    Text($r('app.string.AvatarPickerFragment__camera'))
      .fontSize(14)
      .fontColor($r('app.color.signal_colorOnSurface'))
  }
  .alignItems(HorizontalAlign.Center)
}

@Builder
function AvatarPickerPhotoButton(onTap: () => void) {
  Column({ space: 8 }) {
    Button({ type: ButtonType.Normal }) {
      Image($r('app.media.symbol_photo_24'))
        .width(24)
        .height(24)
    }
    .width(56)
    .height(56)
    .borderRadius(18)
    .backgroundColor($r('app.color.signal_colorSecondaryContainer'))
    .onClick(onTap)
    Text($r('app.string.AvatarPickerFragment__photo'))
      .fontSize(14)
      .fontColor($r('app.color.signal_colorOnSurface'))
  }
  .alignItems(HorizontalAlign.Center)
}

@Builder
function AvatarPickerTextButton(onTap: () => void) {
  Column({ space: 8 }) {
    Button({ type: ButtonType.Normal }) {
      Image($r('app.media.symbol_text_24'))
        .width(24)
        .height(24)
    }
    .width(56)
    .height(56)
    .borderRadius(18)
    .backgroundColor($r('app.color.signal_colorSecondaryContainer'))
    .onClick(onTap)
    Text($r('app.string.AvatarPickerFragment__text'))
      .fontSize(14)
      .fontColor($r('app.color.signal_colorOnSurface'))
  }
  .alignItems(HorizontalAlign.Center)
}

@Builder
export function AvatarPickerPageBuilder() {
  AvatarPickerPage()
}

@ComponentV2
export struct AvatarPickerPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private model: AvatarPickerPageViewModel = new AvatarPickerPageViewModel();

  private openCamera(): void {
    const params: AvatarSelectionShellNavParams = { selected: 'CameraXPage' };
    this.pathStack.pushPathByName('AvatarSelectionShell', params, (popInfo: PopInfo) => {
      this.onAvatarSelectionPop(popInfo);
    });
  }

  private openGallery(): void {
    const params: AvatarSelectionShellNavParams = { selected: 'MediaGalleryPage' };
    this.pathStack.pushPathByName('AvatarSelectionShell', params, (popInfo: PopInfo) => {
      this.onAvatarSelectionPop(popInfo);
    });
  }

  private onAvatarSelectionPop(popInfo: PopInfo): void {
    // TODO(data-layer): AvatarPickerFragment.kt:122-124 parse EXTRA_MEDIA from AvatarSelectionActivity.
    const media = popInfo.result as Record<string, Object> | undefined;
    if (media?.uri !== undefined) {
      const avatar: PickerAvatar = {
        kind: 'photo',
        uri: `${media.uri}`,
        databaseId: 'not_set',
      };
      this.model.onAvatarEditedFromChild(avatar);
    }
  }

  private openTextEditor(existing: PickerAvatar | null): void {
    const bundle: TextAvatarBundle | undefined =
      existing?.kind === 'text' ?
        { text: existing.text, color: existing.colorCode, databaseId: typeof existing.databaseId === 'number' ? existing.databaseId : undefined } :
        undefined;
    const onTextPop = (popInfo: PopInfo): void => {
      const result = popInfo.result as TextChildPopResult | undefined;
      if (result?.text !== undefined) {
        this.model.onAvatarEditedFromChild(this.model.textFromChildResult(result.text));
      }
    };
    if (bundle !== undefined) {
      const routeParams: TextAvatarRouteParams = { textAvatar: bundle };
      this.pathStack.pushPathByName('TextAvatarCreationPage', routeParams, onTextPop);
    } else {
      this.pathStack.pushPathByName('TextAvatarCreationPage', null, onTextPop);
    }
  }

  private openVectorEditor(avatar: PickerAvatar): void {
    if (avatar.kind !== 'vector') {
      return;
    }
    const bundle: VectorAvatarBundle = {
      key: avatar.key,
      color: avatar.colorCode,
      databaseId: typeof avatar.databaseId === 'number' ? avatar.databaseId : undefined,
    };
    const vectorParams: VectorAvatarRouteParams = { vectorAvatar: bundle };
    this.pathStack.pushPathByName('VectorAvatarCreationPage', vectorParams, (popInfo: PopInfo) => {
      const result = popInfo.result as VectorChildPopResult | undefined;
      if (result?.vector !== undefined) {
        this.model.onAvatarEditedFromChild(this.model.vectorFromChildResult(result.vector));
      }
    });
  }

  private openPhotoEditor(avatar: PickerAvatar): void {
    if (avatar.kind !== 'photo') {
      return;
    }
    const photoParams: PhotoEditorNavParams = { photoAvatar: { uri: avatar.uri } };
    this.pathStack.pushPathByName('PhotoEditorPage', photoParams, (popInfo: PopInfo) => {
      const result = popInfo.result as Record<string, Object> | undefined;
      if (result?.uri !== undefined) {
        const edited: PickerAvatar = { kind: 'photo', uri: `${result.uri}`, databaseId: avatar.databaseId };
        this.model.onAvatarEditedFromChild(edited);
      }
    });
  }

  private onEditAvatar(avatar: PickerAvatar): void {
    if (avatar.kind === 'photo') {
      this.openPhotoEditor(avatar);
    } else if (avatar.kind === 'text') {
      this.openTextEditor(avatar);
    } else if (avatar.kind === 'vector') {
      this.openVectorEditor(avatar);
    }
  }

  private finishSave(): void {
    const outcome = this.model.trySave();
    if (outcome === 'busy') {
      return;
    }
    if (outcome === 'failed') {
      this.model.onSaveFailed();
      return;
    }
    this.pathStack.pop(outcome);
  }

  @Builder
  private headerBlock() {
    Column() {
      Row() {
        Blank().layoutWeight(1)
        Stack({ alignContent: Alignment.TopEnd }) {
          AvatarPickerAvatarImage({
            avatar: this.model.currentAvatar,
            contentDescription: $r('app.string.AvatarPickerFragment__avatar_preview'),
            diameter: 100,
          })
          if (this.model.canClear && this.model.currentAvatar !== null) {
            Button({ type: ButtonType.Normal }) {
              Image($r('app.media.symbol_x_24'))
                .width(20)
                .height(20)
                .fillColor($r('app.color.signal_colorOnSecondaryContainer'))
            }
            .width(32)
            .height(32)
            .borderRadius(16)
            .backgroundColor($r('app.color.signal_colorSecondaryContainer'))
            .margin(4)
            .onClick(() => this.model.onClearAvatar())
            .accessibilityDescription($r('app.string.AvatarPickerFragment__clear_avatar'))
          }
        }
        Blank().layoutWeight(1)
      }
      .width('100%')

      Row({ space: 32 }) {
        AvatarPickerCameraButton(() => this.openCamera())
        AvatarPickerPhotoButton(() => this.openGallery())
        AvatarPickerTextButton(() => this.openTextEditor(null))
      }
      .margin({ top: 32, bottom: 28 })
      .padding({ left: 16, right: 16 })
      .justifyContent(FlexAlign.Center)
      .width('100%')

      Divider()
        .strokeWidth(1.5)
        .color($r('app.color.signal_colorSurfaceVariant'))
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
        Column() {
          Row() {
            Button({ type: ButtonType.Normal }) {
              Image($r('app.media.symbol_x_24'))
                .width(24)
                .height(24)
            }
            .width(56)
            .height(56)
            .backgroundColor(Color.Transparent)
            .onClick(() => this.pathStack.pop())
            .accessibilityDescription($r('app.string.DefaultTopAppBar__navigate_up_content_description'))
          }
          .width('100%')
          .height(56)
          .justifyContent(FlexAlign.Start)

          Scroll() {
            Column() {
              this.headerBlock()
              Flex({
                wrap: FlexWrap.Wrap,
                justifyContent: FlexAlign.Center,
              }) {
                ForEach(this.model.selectableAvatars, (avatar: PickerAvatar) => {
                  AvatarPickerSelectableItem({
                    avatar,
                    selected: avatarsEqual(this.model.currentAvatar, avatar),
                    onSelect: (item: PickerAvatar) => this.model.onAvatarSelected(item),
                    onEdit: (item: PickerAvatar) => this.onEditAvatar(item),
                    onDelete: (item: PickerAvatar) => this.model.onDeleteAvatar(item),
                  })
                }, (avatar: PickerAvatar) => {
                  const textPart = avatar.kind === 'text' ? avatar.text : '';
                  const uriPart = avatar.kind === 'photo' ? avatar.uri : '';
                  const vectorPart = avatar.kind === 'vector' ? avatar.key : '';
                  return `${pickerAvatarGridKey(avatar)}:${avatar.kind}:${textPart}:${uriPart}:${vectorPart}:` +
                    `${avatarsEqual(this.model.currentAvatar, avatar)}`;
                })
              }
              .width('100%')
              .padding({
                left: 16,
                right: 16,
                top: 24,
                bottom: 24,
              })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)

          Row() {
            Button($r('app.string.AvatarPickerFragment__save'))
              .enabled(this.model.canSave)
              .onClick(() => this.finishSave())
          }
          .width('100%')
          .justifyContent(FlexAlign.End)
          .padding({ right: 24, bottom: 24 })

          if (this.model.snackbarVisible) {
            Text($r('app.string.AvatarPickerRepository__failed_to_save_avatar'))
              .fontSize(14)
              .fontColor($r('app.color.signal_colorOnInverseSurface'))
              .backgroundColor($r('app.color.signal_colorInverseSurface'))
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .borderRadius(4)
              .margin({ left: 16, right: 16, bottom: 16 })
              .onClick(() => this.model.dismissSnackbar())
          }
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as AvatarPickerPageParams | undefined;
      this.model.initFromParams(params);
      this.model.refreshMock();
    })
  }
}