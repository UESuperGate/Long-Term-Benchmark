import { common } from '@kit.AbilityKit'
import image from '@ohos.multimedia.image'
import picker from '@ohos.file.picker'
import { StudioFrame, StudioTimeline, reconciledPosition } from '../core/StudioTimeline'
import { StudioItem, StudioLibrary } from '../platform/StudioLibrary'
import { StudioCatalogListener } from '../core/StudioCatalogEvents'

@Component
export struct MediaStudio {
  @Prop conversation: string = ''
  onBack: () => void = () => {}
  onExport: (uri: string) => void = () => {}
  @State private items: StudioItem[] = []
  @State private index: number = -1
  @State private zoom: number = 1
  @State private history: StudioTimeline = new StudioTimeline()
  @State private preview: image.PixelMap | undefined = undefined
  @State private editing: boolean = false
  @State private details: boolean = false
  @State private busy: boolean = false
  @State private label: string = ''
  @State private start: string = ''
  @State private end: string = ''
  @State private notice: string = ''
  private library: StudioLibrary | undefined
  private catalogListener: StudioCatalogListener = () => {
    if (this.library && this.scope === this.conversation) {
      try { this.refresh() } catch (e) { this.notice = 'Unable to refresh the library' }
    }
  }
  private initialZoom: number = 1
  private generation: number = 0
  private scope: string = ''
  private pager: SwiperController = new SwiperController()

  aboutToAppear(): void {
    this.scope = this.conversation
    try {
      this.library = new StudioLibrary((this.getUIContext().getHostContext() as common.UIAbilityContext).filesDir, this.scope)
      this.refresh()
      this.library.subscribe(this.catalogListener)
    } catch (error) {
      this.notice = 'Local media storage unavailable'
    }
  }

  aboutToDisappear(): void {
    this.generation++
    this.library?.unsubscribe(this.catalogListener)
    this.resetEditView()
    this.library = undefined
  }

  private resetEditView(): void {
    this.editing = false
    this.history = new StudioTimeline()
    this.preview?.release().catch(() => {})
    this.preview = undefined
    this.zoom = 1
  }

  private refresh(preferred: string = ''): void {
    if (!this.library) return
    const previous = this.items[this.index]?.path ?? ''
    const rows = this.library.list()
    const ids = rows.map((item: StudioItem) => item.path)
    if (!preferred && rows.length === this.items.length &&
      rows.every((item: StudioItem, i: number) => item.path === this.items[i].path)) return
    const next = reconciledPosition(ids, preferred || previous, this.index)
    if (previous !== ids[next]) this.resetEditView()
    this.items = rows
    this.index = next
    if (next >= 0 && !this.editing) this.pager.changeIndex(next, false)
    if (previous && next < 0) this.onBack()
  }

  private active(token: number): boolean {
    return token === this.generation && this.library !== undefined && this.scope === this.conversation
  }

  private async run(work: (lib: StudioLibrary, token: number) => Promise<void>): Promise<void> {
    if (this.busy || !this.library || this.scope !== this.conversation) return
    const token = ++this.generation
    this.busy = true
    this.notice = ''
    try {
      await work(this.library, token)
    } catch (error) {
      if (this.active(token)) this.notice = (error as Error).message || 'Operation failed. Please retry.'
    } finally {
      if (this.active(token)) this.busy = false
    }
  }

  private add(): void {
    this.run(async (lib: StudioLibrary, token: number) => {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
      const options = new picker.DocumentSelectOptions()
      options.maxSelectNumber = 1
      const uris = await new picker.DocumentViewPicker(ctx).select(options)
      if (!uris.length || !this.active(token)) return
      const added = await lib.add(uris[0])
      if (this.active(token)) this.refresh(added)
    })
  }

  private save(): void {
    const selected = this.items[this.index]
    if (!selected) return
    this.run(async (lib: StudioLibrary, token: number) => {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
      const options = new picker.DocumentSaveOptions()
      options.newFileNames = [selected.name]
      const destinations = await new picker.DocumentViewPicker(ctx).save(options)
      if (!destinations.length || !this.active(token)) return
      await lib.save(selected, destinations[0])
      if (this.active(token)) this.notice = 'Saved ' + selected.name
    })
  }

  private confirmDelete(): void {
    const selected = this.items[this.index]
    if (!selected || this.busy) return
    this.getUIContext().showAlertDialog({
      title: 'Delete local copy?',
      message: selected.name + ' will be removed from this conversation library.',
      primaryButton: { value: 'Cancel', action: () => {} },
      secondaryButton: { value: 'Delete', action: () => {
        if (this.items[this.index]?.path !== selected.path || !this.library) return
        this.run(async (lib: StudioLibrary, token: number) => {
          lib.remove(selected)
          this.refresh()
        })
      } }
    })
  }

  private change(action: string, frame?: StudioFrame): void {
    const selected = this.items[this.index]
    if (!selected) return
    this.run(async (lib: StudioLibrary, token: number) => {
      if (action === 'discard') {
        lib.saveDraft(selected, '')
        this.resetEditView()
        return
      }
      const next = StudioTimeline.restore(action === 'open' ? lib.draft(selected) : JSON.stringify(this.history))
      if (frame) next.apply(frame)
      if (action === 'undo' && next.index > 0) next.index--
      if (action === 'redo' && next.index + 1 < next.frames.length) next.index++
      const edit = next.copy()
      const preview = selected.video ? undefined : await lib.render(selected, edit, 1080)
      if (!this.active(token) || this.items[this.index]?.path !== selected.path) {
        await preview?.release()
        return
      }
      try {
        if (action !== 'open') lib.saveDraft(selected, JSON.stringify(next))
      } catch (error) {
        await preview?.release()
        throw error as Error
      }
      this.preview?.release().catch(() => {})
      this.preview = preview
      this.label = edit.label
      this.start = String(edit.start)
      this.end = edit.end ? String(edit.end) : ''
      this.history = next
      this.editing = true
      this.zoom = 1
    })
  }

  private exportMedia(): void {
    const selected = this.items[this.index]
    const edit = this.history.copy()
    this.run(async (lib: StudioLibrary, token: number) => {
      const path = await lib.exportCopy(selected, edit)
      if (!this.active(token)) return
      this.resetEditView()
      this.refresh(path)
      this.notice = 'Exported copy in ' + this.scope + '. Original and edit history retained.'
      this.onExport(new StudioItem(path).url)
    })
  }

  @Builder
  editingControls() {
    Column({ space: 8 }) {
      if (this.items[this.index].video) {
        Row({ space: 8 }) {
          Button(this.history.copy().muted ? 'Unmute' : 'Mute audio').id('sig03-editor-btn')
            .onClick(() => {
              const edit = this.history.copy()
              edit.muted = !edit.muted
              this.change('mute', edit)
            })
          TextInput({ text: this.start, placeholder: 'Start (s)' }).layoutWeight(1)
            .onChange((value: string) => { this.start = value })
          TextInput({ text: this.end, placeholder: 'End (s)' }).layoutWeight(1)
            .onChange((value: string) => { this.end = value })
          Button('Apply').onClick(() => {
            const edit = this.history.copy()
            edit.start = Number(this.start)
            edit.end = Number(this.end)
            if ((this.end.trim() && edit.end <= edit.start) || !Number.isFinite(edit.start) ||
              !Number.isFinite(edit.end) || edit.start < 0 || this.start.trim() === '' && this.end.trim() === '') {
              this.notice = 'Choose a valid interval'
              return
            }
            this.change('trim', edit)
          })
        }.width('100%')
        Text('Preview plays the full source. Silent classic MP4 export up to 32 MB (AVC or HEVC). Playback range ' +
          this.history.copy().start + 's to ' + (this.history.copy().end || 'end') +
          '. This is an edit-list trim, not sample-level re-muxing: excluded frames remain in the file.')
          .fontColor('#CFD8EA').fontSize(13)
      } else {
        Row({ space: 8 }) {
          Button('Rotate').id('sig03-image-rotate').onClick(() => {
            const edit = this.history.copy()
            edit.degrees = (edit.degrees + 90) % 360
            this.change('rotate', edit)
          })
          if (this.history.copy().crop) {
            Slider({ min: 10, max: 100, value: this.history.copy().crop, step: 1 }).layoutWeight(1)
              .onChange((value: number, mode: SliderChangeMode) => {
                if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                  const edit = this.history.copy()
                  edit.crop = Math.round(value)
                  this.change('crop', edit)
                }
              })
          }
        }.width('100%').justifyContent(FlexAlign.Center)
        Row({ space: 4 }) {
          ForEach(['Original', '1:1', '4:5', '16:9'], (ratio: string) => {
            Button(ratio).fontSize(12).onClick(() => {
              const edit = this.history.copy()
              edit.cropRatio = ratio
              edit.crop = ratio === 'Original' ? 0 : 100
              this.change('crop', edit)
            })
          }, (ratio: string) => ratio)
        }.width('100%').justifyContent(FlexAlign.Center)
        Row({ space: 8 }) {
          TextInput({ text: this.label, placeholder: 'Centered caption' }).layoutWeight(1).maxLength(80)
            .onChange((value: string) => { this.label = value })
          Button('Apply').onClick(() => {
            const edit = this.history.copy()
            edit.label = this.label.trim()
            this.change('caption', edit)
          })
        }.width('100%')
        Text('PNG copy up to 3072 px').fontSize(13).fontColor('#CFD8EA')
      }
      Row({ space: 6 }) {
        Button('Undo').fontSize(14).enabled(this.history.index > 0).onClick(() => this.change('undo'))
        Button('Redo').fontSize(14).enabled(this.history.index + 1 < this.history.frames.length)
          .onClick(() => this.change('redo'))
        Button('Discard').fontSize(14).backgroundColor('#92364C').onClick(() => this.change('discard'))
        Button('Export').fontSize(14)
          .enabled(this.history.index > 0 && (!this.items[this.index].video || this.history.copy().muted))
          .onClick(() => this.exportMedia())
      }.width('100%').justifyContent(FlexAlign.Center)
    }.width('100%').alignItems(HorizontalAlign.Center).enabled(!this.busy)
  }

  @Builder
  gallery() {
    Swiper(this.pager) {
      ForEach(this.items, (item: StudioItem) => {
        Stack() {
          if (item.video) {
            if (this.items[this.index]?.path === item.path) {
              Video({ src: item.url }).controls(true).width('100%').height('100%').objectFit(ImageFit.Contain)
                .onError(() => { this.notice = 'Video not supported on this device' })
            }
          } else {
            Image(item.url).width('100%').height('100%').objectFit(ImageFit.Contain)
              .scale({ x: this.items[this.index]?.path === item.path ? this.zoom : 1, y: this.items[this.index]?.path === item.path ? this.zoom : 1 })
              .gesture(GestureGroup(GestureMode.Parallel,
                PinchGesture().onActionStart(() => { this.initialZoom = this.zoom })
                  .onActionUpdate((event: GestureEvent) => {
                    this.zoom = Math.max(1, Math.min(5, this.initialZoom * event.scale))
                  }),
                TapGesture({ count: 2 }).onAction(() => { this.zoom = this.zoom > 1 ? 1 : 2 })
              ))
          }
        }.width('100%').height('100%').clip(true)
      }, (item: StudioItem) => item.path)
    }.width('100%').layoutWeight(1).loop(false).disableSwipe(this.busy).index(this.index).indicator(false)
      .onChange((index: number) => {
        if (index !== this.index && this.items[index]) {
          this.index = index
          this.zoom = 1
        }
      })
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 10 }) {
        Button(this.editing ? 'Keep draft' : 'Back').fontSize(14)
          .onClick(() => {
            if (this.editing) this.resetEditView()
            else this.onBack()
          }).enabled(!this.editing || !this.busy)
        Text(this.conversation).fontColor(Color.White).fontSize(18).layoutWeight(1).maxLines(1)
        Text((this.index + 1) + ' / ' + this.items.length).fontColor('#CFD8EA').id('sig09-viewer-status')
      }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      if (this.busy) {
        Progress({ value: 0, type: ProgressType.Capsule }).width('100%')
      }
      if (this.notice) {
        Text(this.notice).id('sig03-editor-status').fontSize(14).fontColor('#F3D796')
      }
      if (this.index >= 0 && this.items[this.index]) {
        if (this.editing) {
          if (this.items[this.index].video) {
            Video({ src: this.items[this.index].url }).controls(true).muted(this.history.copy().muted)
              .layoutWeight(1).width('100%').objectFit(ImageFit.Contain)
          } else if (this.preview) {
            Image(this.preview).layoutWeight(1).width('100%').objectFit(ImageFit.Contain)
          }
          this.editingControls()
        } else {
          this.gallery()
          if (this.details) {
            Text(this.items[this.index].name + ' · ' + this.items[this.index].size + ' bytes · ' +
              (this.items[this.index].video ? 'MP4 video' : 'Image')).fontSize(14).fontColor('#CFD8EA')
          }
          Row({ space: 6 }) {
            Button('Edit').fontSize(14).onClick(() => this.change('open'))
            Button('Info').fontSize(14).onClick(() => { this.details = !this.details })
            Button('Save').fontSize(14).onClick(() => this.save())
            Button('Delete').fontSize(14).backgroundColor('#92364C').onClick(() => this.confirmDelete())
          }.width('100%').justifyContent(FlexAlign.Center).enabled(!this.busy)
        }
      } else {
        Text('Add photos or videos to this local conversation library.')
          .fontColor('#CFD8EA').layoutWeight(1).textAlign(TextAlign.Center)
      }
      if (!this.editing) {
        Button('Add media').width('100%').enabled(!this.busy).onClick(() => this.add())
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Center)
      .backgroundColor('#101622').padding(16)
  }
}
