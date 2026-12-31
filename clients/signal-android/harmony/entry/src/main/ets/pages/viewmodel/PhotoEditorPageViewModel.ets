export enum PhotoEditorTool {
  NONE = 0,
  DRAW = 1,
  TEXT = 2,
  BLUR = 3,
  STICKER = 4
}

@ObservedV2
export class PhotoEditorPageViewModel {
  @Trace activeTool: PhotoEditorTool = PhotoEditorTool.NONE
  @Trace canUndo: boolean = false
}