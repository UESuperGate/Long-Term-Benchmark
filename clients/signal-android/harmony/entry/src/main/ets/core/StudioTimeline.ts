export class StudioFrame {
  degrees: number = 0
  crop: number = 0
  cropRatio: string = 'Original'
  label: string = ''
  muted: boolean = false
  start: number = 0
  end: number = 0

  validate(): void {
    if ([0, 90, 180, 270].indexOf(this.degrees) < 0 || !Number.isInteger(this.crop) ||
      this.crop < 0 || this.crop > 100 ||
      ['Original', '1:1', '4:5', '16:9'].indexOf(this.cropRatio) < 0 ||
      typeof this.label !== 'string' || this.label.length > 80 ||
      typeof this.muted !== 'boolean' || !Number.isFinite(this.start) || !Number.isFinite(this.end) ||
      this.start < 0 || (this.end !== 0 && this.end <= this.start)) {
      throw new Error('Invalid edit')
    }
  }
}

export class StudioCropSize {
  width: number
  height: number
  constructor(width: number, height: number) {
    this.width = width
    this.height = height
  }
}

export function cropSize(width: number, height: number, frame: StudioFrame): StudioCropSize {
  frame.validate()
  if (!Number.isFinite(width) || !Number.isFinite(height) || width < 1 || height < 1) {
    throw new Error('Invalid image dimensions')
  }
  if (frame.cropRatio === 'Original' || frame.crop === 0) return new StudioCropSize(width, height)
  let ratio = 1
  if (frame.cropRatio === '4:5') ratio = 4 / 5
  if (frame.cropRatio === '16:9') ratio = 16 / 9
  const scale = frame.crop / 100
  const boundedWidth = Math.min(width, height * ratio) * scale
  const boundedHeight = boundedWidth / ratio
  return new StudioCropSize(Math.max(1, Math.round(boundedWidth)), Math.max(1, Math.round(boundedHeight)))
}

export class StudioTimeline {
  frames: StudioFrame[] = [new StudioFrame()]
  index: number = 0

  static restore(serialized: string): StudioTimeline {
    const timeline = new StudioTimeline()
    if (!serialized) return timeline
    const parsed = JSON.parse(serialized) as StudioTimeline
    if (!Array.isArray(parsed.frames) || !Number.isInteger(parsed.index) ||
      parsed.index < 0 || parsed.index >= parsed.frames.length || parsed.frames.length > 40) {
      throw new Error('Unreadable edit history')
    }
    timeline.frames = parsed.frames.map((frame: StudioFrame): StudioFrame => {
      const next = Object.assign(new StudioFrame(), frame)
      if (!frame.cropRatio && frame.crop > 0) next.cropRatio = '1:1'
      next.validate()
      return next
    })
    timeline.index = parsed.index
    return timeline
  }

  copy(): StudioFrame {
    return Object.assign(new StudioFrame(), this.frames[this.index])
  }

  apply(frame: StudioFrame): void {
    frame.validate()
    if (JSON.stringify(this.copy()) === JSON.stringify(frame)) return
    this.frames = this.frames.slice(0, this.index + 1).concat([Object.assign(new StudioFrame(), frame)]).slice(-40)
    this.index = this.frames.length - 1
  }
}

export function reconciledPosition(ids: string[], selected: string, oldIndex: number): number {
  if (ids.length === 0) return -1
  const current = ids.indexOf(selected)
  return current < 0 ? Math.min(ids.length - 1, Math.max(oldIndex, 0)) : current
}
