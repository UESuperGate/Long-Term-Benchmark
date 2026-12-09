import { common } from '@kit.AbilityKit';
import { VideoTrimSendOwner } from '../benchmark/VideoTrimSendOwner';
import { AppDependencies } from '../dependencies/AppDependencies';

class ReorderTarget {
  fromIndex: number = 0;
  toIndex: number = 0;
}

class TrayItemRow {
  index: number = 0;
  uri: string = '';
  isFocused: boolean = false;
  reorderTargets: ReorderTarget[] = [];
}

/** Screen entry (v8.32.0 final): interactive camera, tray, trim bar, and edit controls bound to VideoTrimSendOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State currentRoute: string = '';
  @State statusLine: string = '';
  @State cameraHeader: string = '';
  @State multiCaptureToggleVisible: boolean = false;
  @State multiCaptureMode: string = 'OFF';
  @State selectedCameraMode: string = 'PHOTO';
  @State isRecording: boolean = false;
  @State selectedMediaCount: number = 0;
  @State canDisplayNextButton: boolean = false;

  @State quality: string = 'STANDARD';
  @State isViewOnceEnabled: boolean = false;
  @State focusedIsVideo: boolean = false;
  @State focusedIsMuted: boolean = false;
  @State isSending: boolean = false;
  @State transcodeStatus: string = 'idle';
  @State timelineVisible: boolean = false;
  @State trimSummary: string = '';
  @State tooltipText: string = '';
  @State messageInputText: string = '';
  @State trayItems: TrayItemRow[] = [];
  @State captionUris: string[] = [];

  private owner: VideoTrimSendOwner | null = null;
  private photoCaptureSeq: number = 0;
  private videoCaptureSeq: number = 0;
  private lastMountCount: number = 0;
  private suppressTextSync: boolean = false;
  private pendingMessageDispatches: number = 0;
  private pendingCaptionUris: Set<string> = new Set<string>();
  private captionValues: Map<string, string> = new Map<string, string>();

  aboutToAppear(): void {
    const owner = new VideoTrimSendOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = { 'isCameraFirst': true };
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'openCamera' };
      owner.dispatch(initialEvent).then(() => {
        this.syncFromOwner('preview');
      });
    } else {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  onBackPress(): boolean {
    const ev: Record<string, Object> = { 'name': 'navigateBack' };
    this.dispatchUi(ev, 'ui: navigateBack');
    return true;
  }

  private syncMountReset(): void {
    if (this.owner === null) {
      return;
    }
    const methods = this.owner.invokedMethods();
    let count = 0;
    for (let i = 0; i < methods.length; i++) {
      if (methods[i] === 'VideoTrimSendOwner.mount') {
        count += 1;
      }
    }
    if (count !== this.lastMountCount) {
      this.lastMountCount = count;
      this.photoCaptureSeq = 0;
      this.videoCaptureSeq = 0;
      this.pendingMessageDispatches = 0;
      this.pendingCaptionUris.clear();
      this.captionValues.clear();
      this.suppressTextSync = true;
      this.messageInputText = '';
      this.suppressTextSync = false;
    }
  }

  private getCaptionText(uri: string): string {
    const v = this.captionValues.get(uri);
    return v !== undefined ? v : '';
  }

  private syncFromOwner(step: string): void {
    if (this.owner === null) {
      return;
    }
    const text = JSON.stringify(this.owner.snapshot());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
    this.parseSummary(text);
  }

  private parseSummary(raw: string): void {
    this.syncMountReset();
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      const route = typeof snap['currentRoute'] === 'string' ? (snap['currentRoute'] as string) : '';
      this.currentRoute = route;

      const cam = (snap['camera'] as Record<string, Object | null> | null) ?? {};
      this.multiCaptureToggleVisible = cam['multiCaptureToggleVisible'] === true;
      this.multiCaptureMode = typeof cam['multiCaptureMode'] === 'string' ? (cam['multiCaptureMode'] as string) : 'OFF';
      this.selectedCameraMode = typeof cam['selectedCameraMode'] === 'string'
        ? (cam['selectedCameraMode'] as string)
        : 'PHOTO';
      this.isRecording = cam['isRecording'] === true;
      this.selectedMediaCount = typeof cam['selectedMediaCount'] === 'number'
        ? (cam['selectedMediaCount'] as number)
        : 0;
      this.canDisplayNextButton = cam['canDisplayNextButton'] === true;
      this.cameraHeader = `Camera HUD · mode=${this.selectedCameraMode} | multi=${this.multiCaptureMode} | recording=${this.isRecording} | count=${this.selectedMediaCount}`;

      const tray = (snap['tray'] as Record<string, Object | null> | null) ?? {};
      const trayCount = typeof tray['count'] === 'number' ? (tray['count'] as number) : 0;
      const maxSel = typeof tray['maxSelection'] === 'number' ? (tray['maxSelection'] as number) : 32;
      const focusedUri = typeof tray['focusedUri'] === 'string' ? (tray['focusedUri'] as string) : '';

      const edit = (snap['edit'] as Record<string, Object | null> | null) ?? {};
      this.quality = typeof edit['sentMediaQuality'] === 'string' ? (edit['sentMediaQuality'] as string) : 'STANDARD';
      this.isViewOnceEnabled = edit['isViewOnceEnabled'] === true;
      this.isSending = edit['isSending'] === true;
      const isSent = edit['isSent'] === true;
      this.timelineVisible = edit['timelineVisible'] === true;

      const tr = (snap['transcode'] as Record<string, Object | null> | null) ?? {};
      this.transcodeStatus = typeof tr['status'] === 'string' ? (tr['status'] as string) : 'idle';
      this.statusLine = `Route: ${route} | Tray: ${trayCount}/${maxSel} | Quality: ${this.quality} | ViewOnce: ${this.isViewOnceEnabled} | Transcode: ${this.transcodeStatus} (sending=${this.isSending}, sent=${isSent})`;

      const nextMsg = typeof edit['message'] === 'string' ? (edit['message'] as string) : '';
      if (this.pendingMessageDispatches === 0 && this.messageInputText.trim() !== nextMsg.trim()) {
        this.suppressTextSync = true;
        this.messageInputText = nextMsg;
        this.suppressTextSync = false;
      }

      const trimBar = (edit['trimBar'] as Record<string, Object | null> | null) ?? {};
      const startUs = typeof trimBar['startUs'] === 'number' ? (trimBar['startUs'] as number) : 0;
      const endUs = typeof trimBar['endUs'] === 'number' ? (trimBar['endUs'] as number) : 0;
      const durUs = trimBar['durationUs'] !== null && trimBar['durationUs'] !== undefined
        ? String(trimBar['durationUs'])
        : 'null';
      const playheadUs = typeof trimBar['playheadUs'] === 'number' ? (trimBar['playheadUs'] as number) : 0;
      const hint = typeof edit['sizeHintText'] === 'string' ? (edit['sizeHintText'] as string) : '';
      this.trimSummary = `TrimBar: ${startUs}..${endUs} / ${durUs} | playhead=${playheadUs}${hint.length > 0 ? ` | ${hint}` : ''}`;

      const tooltip = (trimBar['tooltip'] as Record<string, Object | null> | null) ?? {};
      if (tooltip['visible'] === true) {
        const th = typeof tooltip['handle'] === 'string' ? (tooltip['handle'] as string) : '';
        const ft = typeof tooltip['formattedTime'] === 'string' ? (tooltip['formattedTime'] as string) : '';
        const td = typeof tooltip['trimmedDurationFormatted'] === 'string'
          ? (tooltip['trimmedDurationFormatted'] as string)
          : '';
        this.tooltipText = `Tooltip: ${th} @ ${ft} (${td})`;
      } else {
        this.tooltipText = '';
      }

      const rawItems = Array.isArray(tray['items']) ? (tray['items'] as Record<string, Object | null>[]) : [];
      const rows: TrayItemRow[] = [];
      const uris: string[] = [];
      let fVideo = false;
      let fMuted = false;
      for (let i = 0; i < rawItems.length; i++) {
        const it = rawItems[i];
        const uri = String(it['uri'] ?? '');
        const ctype = String(it['contentType'] ?? '');
        const edKind = typeof it['editorKind'] === 'string' ? (it['editorKind'] as string) : '';
        const cap = typeof it['caption'] === 'string' ? (it['caption'] as string) : '';
        if (!this.pendingCaptionUris.has(uri)) {
          this.captionValues.set(uri, cap);
        }
        if (uri === focusedUri) {
          fVideo = edKind === 'VideoTrim' || ctype.startsWith('video/');
          fMuted = it['isMuted'] === true;
        }
        const row = new TrayItemRow();
        row.index = i;
        row.uri = uri;
        row.isFocused = uri === focusedUri;
        const targets: ReorderTarget[] = [];
        for (let j = 0; j < rawItems.length; j++) {
          if (j !== i) {
            const rt = new ReorderTarget();
            rt.fromIndex = i;
            rt.toIndex = j;
            targets.push(rt);
          }
        }
        row.reorderTargets = targets;
        rows.push(row);
        uris.push(uri);
      }
      this.focusedIsVideo = fVideo;
      this.focusedIsMuted = fMuted;
      this.trayItems = rows;
      this.captionUris = uris;
    } catch (_e) {
    }
  }

  private dispatchUi(event: Record<string, Object>, label: string): void {
    if (this.owner === null) {
      return;
    }
    this.owner.dispatch(event).then(() => {
      this.syncFromOwner(label);
    });
  }

  build() {
    Column({ space: 8 }) {
      Text('Signal Video Trim (v8.32.0 final)').fontSize(17).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(11).fontColor('#3366CC')

      Row({ space: 6 }) {
        Button('Open Camera')
          .id('camera_open_btn')
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openCamera' };
            this.dispatchUi(ev, 'ui: openCamera');
          })
        if (this.currentRoute === 'Edit') {
          Button('Back')
            .id('edit_back_btn')
            .onClick(() => {
              const ev: Record<string, Object> = { 'name': 'navigateBack' };
              this.dispatchUi(ev, 'ui: navigateBack');
            })
        }
        if (this.currentRoute !== 'Closed') {
          Button('Close')
            .id('flow_close_btn')
            .onClick(() => {
              const ev: Record<string, Object> = { 'name': 'closeFlow' };
              this.dispatchUi(ev, 'ui: closeFlow');
            })
        }
      }.width('100%')

      Text(this.statusLine).fontSize(11).width('100%').padding(6).backgroundColor('#EEF2F7')

      Scroll() {
        Column({ space: 8 }) {
          if (this.currentRoute === 'Capture.Camera') {
            Column({ space: 8 }) {
              Text(this.cameraHeader).fontSize(12).width('100%')
              if (this.multiCaptureToggleVisible) {
                Button(`Multi-Capture: ${this.multiCaptureMode}`)
                  .id('camera_multicapture_toggle')
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'toggleMultiCapture' };
                    this.dispatchUi(ev, 'ui: toggleMultiCapture');
                  })
              }
              if (!this.isRecording) {
                Row({ space: 6 }) {
                  Button(this.selectedCameraMode === 'PHOTO' ? '[Photo]' : 'Photo')
                    .id('camera_mode_PHOTO')
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'setCameraMode', 'mode': 'PHOTO' };
                      this.dispatchUi(ev, 'ui: setCameraMode PHOTO');
                    })
                  Button(this.selectedCameraMode === 'VIDEO' ? '[Video]' : 'Video')
                    .id('camera_mode_VIDEO')
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'setCameraMode', 'mode': 'VIDEO' };
                      this.dispatchUi(ev, 'ui: setCameraMode VIDEO');
                    })
                }.width('100%')

                if (this.selectedCameraMode === 'PHOTO') {
                  Button('Capture Photo')
                    .id('camera_capture_photo_btn')
                    .width('100%')
                    .onClick(() => {
                      this.photoCaptureSeq += 1;
                      const uri = `content://media/photo/${this.photoCaptureSeq}`;
                      const ev: Record<string, Object> = { 'name': 'capturePhoto', 'uri': uri };
                      this.dispatchUi(ev, `ui: capturePhoto ${uri}`);
                    })
                } else {
                  Row({ space: 6 }) {
                    Button('Capture Video')
                      .id('camera_capture_video_btn')
                      .layoutWeight(1)
                      .onClick(() => {
                        this.videoCaptureSeq += 1;
                        const uri = `content://media/video/${this.videoCaptureSeq}`;
                        const info = AppDependencies.mediaDecoder.inspectVideo(uri);
                        const durationMs = info !== null ? Math.floor(info.durationUs / 1000) : 10000;
                        const sizeBytes = info !== null ? info.sizeBytes : 4000000;
                        const ev: Record<string, Object> = {
                          'name': 'captureVideo',
                          'uri': uri,
                          'durationMs': durationMs,
                          'size': sizeBytes,
                        };
                        this.dispatchUi(ev, `ui: captureVideo ${uri}`);
                      })
                    Button('Start Recording')
                      .id('camera_start_recording_btn')
                      .layoutWeight(1)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'startRecording' };
                        this.dispatchUi(ev, 'ui: startRecording');
                      })
                  }.width('100%')
                }
              }
              if (this.canDisplayNextButton) {
                Button(`Next (${this.selectedMediaCount})`)
                  .id('camera_next_btn')
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'cameraNext' };
                    this.dispatchUi(ev, 'ui: cameraNext');
                  })
              }
            }.width('100%').padding(10).backgroundColor('#F0F7F4')
          }

          if (this.currentRoute === 'Edit') {
            Column({ space: 8 }) {
              Row({ space: 6 }) {
                Button(this.quality === 'STANDARD' ? '[Standard]' : 'Standard')
                  .id('edit_quality_STANDARD')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'setMediaQuality', 'quality': 'STANDARD' };
                    this.dispatchUi(ev, 'ui: setMediaQuality STANDARD');
                  })
                Button(this.quality === 'HIGH' ? '[High]' : 'High')
                  .id('edit_quality_HIGH')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'setMediaQuality', 'quality': 'HIGH' };
                    this.dispatchUi(ev, 'ui: setMediaQuality HIGH');
                  })
              }.width('100%')

              Row({ space: 6 }) {
                Button(this.isViewOnceEnabled ? 'ViewOnce: ON' : 'ViewOnce: OFF')
                  .id('edit_view_once_toggle')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'toggleViewOnce' };
                    this.dispatchUi(ev, 'ui: toggleViewOnce');
                  })
                if (this.focusedIsVideo) {
                  Button(this.focusedIsMuted ? 'Unmute' : 'Mute')
                    .id('edit_video_mute_toggle')
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'toggleVideoMuted' };
                      this.dispatchUi(ev, 'ui: toggleVideoMuted');
                    })
                }
                Button('Send')
                  .id('edit_send_btn')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'commitSend' };
                    this.dispatchUi(ev, 'ui: commitSend');
                  })
                if (this.isSending || this.transcodeStatus === 'running') {
                  Button('Abort')
                    .id('edit_abort_transcode_btn')
                    .layoutWeight(1)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'abortTranscode' };
                      this.dispatchUi(ev, 'ui: abortTranscode');
                    })
                }
              }.width('100%')

              if (!this.isViewOnceEnabled) {
                TextInput({ placeholder: 'Add message...', text: this.messageInputText })
                  .id('edit_message_input')
                  .width('100%')
                  .onChange((val: string) => {
                    if (this.suppressTextSync || val === this.messageInputText) {
                      return;
                    }
                    this.messageInputText = val;
                    if (this.owner === null) {
                      return;
                    }
                    this.pendingMessageDispatches += 1;
                    const ev: Record<string, Object> = { 'name': 'setMessage' };
                    if (val.length > 0) {
                      ev['text'] = val;
                    }
                    this.owner.dispatch(ev).then(() => {
                      this.pendingMessageDispatches -= 1;
                      this.syncFromOwner('ui: setMessage');
                    });
                  })
              }

              if (this.timelineVisible) {
                Column({ space: 6 }) {
                  Text(this.trimSummary).fontSize(11).width('100%')
                  if (this.tooltipText.length > 0) {
                    Text(this.tooltipText).fontSize(11).fontColor('#1A5276').width('100%')
                  }
                  Row({ space: 4 }) {
                    Button('Press Start')
                      .id('trim_press_handle_START')
                      .layoutWeight(1)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'pressHandle', 'target': 'START' };
                        this.dispatchUi(ev, 'ui: pressHandle START');
                      })
                    Button('Press End')
                      .id('trim_press_handle_END')
                      .layoutWeight(1)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'pressHandle', 'target': 'END' };
                        this.dispatchUi(ev, 'ui: pressHandle END');
                      })
                    Button('Press Head')
                      .id('trim_press_handle_PLAYHEAD')
                      .layoutWeight(1)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'pressHandle', 'target': 'PLAYHEAD' };
                        this.dispatchUi(ev, 'ui: pressHandle PLAYHEAD');
                      })
                    Button('Release')
                      .id('trim_release_handle_btn')
                      .layoutWeight(1)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'releaseHandle' };
                        this.dispatchUi(ev, 'ui: releaseHandle');
                      })
                  }.width('100%')
                }.width('100%').padding(8).backgroundColor('#E6EEFF')
              }

              ForEach(this.trayItems, (item: TrayItemRow) => {
                Column({ space: 6 }) {
                  Row({ space: 6 }) {
                    Button(`${item.isFocused ? '[Focused]' : 'Focus'} ${item.uri}`)
                      .id(`tray_item_focus_${item.uri}`)
                      .layoutWeight(1)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'focusMedia', 'uri': item.uri };
                        this.dispatchUi(ev, `ui: focusMedia ${item.uri}`);
                      })
                    Button('Remove')
                      .id(`tray_item_remove_${item.uri}`)
                      .onClick(() => {
                        const ev: Record<string, Object> = { 'name': 'removeMedia', 'uri': item.uri };
                        this.dispatchUi(ev, `ui: removeMedia ${item.uri}`);
                      })
                  }.width('100%')

                  if (item.reorderTargets.length > 0) {
                    Row({ space: 6 }) {
                      ForEach(item.reorderTargets, (op: ReorderTarget) => {
                        Button(`Move #${op.fromIndex}→#${op.toIndex}`)
                          .id(`tray_reorder_${op.fromIndex}_to_${op.toIndex}`)
                          .layoutWeight(1)
                          .onClick(() => {
                            const ev: Record<string, Object> = {
                              'name': 'reorderMedia',
                              'fromIndex': op.fromIndex,
                              'toIndex': op.toIndex,
                            };
                            this.dispatchUi(ev, `ui: reorderMedia ${op.fromIndex}->${op.toIndex}`);
                          })
                      }, (op: ReorderTarget) => `${op.fromIndex}_${op.toIndex}`)
                    }.width('100%')
                  }
                }.width('100%').padding(8).backgroundColor('#F9F9FC')
              }, (item: TrayItemRow) => `${item.index}:${item.uri}:${item.isFocused}:${this.trayItems.length}`)

              ForEach(this.captionUris, (uri: string) => {
                TextInput({ placeholder: `Caption for ${uri}`, text: this.getCaptionText(uri) })
                  .id(`tray_item_caption_input_${uri}`)
                  .width('100%')
                  .onChange((val: string) => {
                    const prev = this.getCaptionText(uri);
                    if (this.suppressTextSync || val === prev) {
                      return;
                    }
                    this.captionValues.set(uri, val);
                    if (this.owner === null) {
                      return;
                    }
                    this.pendingCaptionUris.add(uri);
                    const ev: Record<string, Object> = { 'name': 'setItemCaption', 'uri': uri };
                    if (val.length > 0) {
                      ev['caption'] = val;
                    }
                    this.owner.dispatch(ev).then(() => {
                      this.pendingCaptionUris.delete(uri);
                      this.syncFromOwner(`ui: setItemCaption ${uri}`);
                    });
                  })
              }, (uri: string) => uri)
            }.width('100%').padding(10).backgroundColor('#F5F8FF')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}
