import fs from '@ohos.file.fs'
import image from '@ohos.multimedia.image'
import fileUri from '@ohos.file.fileuri'
import util from '@ohos.util'
import { StudioFrame, cropSize } from '../core/StudioTimeline'
import { silentVideo } from '../core/StudioMp4'
import { StudioCatalogEvents, StudioCatalogListener } from '../core/StudioCatalogEvents'

export class StudioItem {
  path: string
  name: string
  size: number
  video: boolean
  url: string

  constructor(path: string) {
    this.path = path
    this.name = path.substring(path.lastIndexOf('/') + 1).substring(51)
    this.size = fs.statSync(path).size
    this.video = this.name.toLowerCase().endsWith('.mp4')
    this.url = fileUri.getUriFromPath(path)
  }
}

function discard(path: string): void {
  if (fs.accessSync(path)) fs.unlinkSync(path)
}

function put(path: string, bytes: ArrayBuffer): void {
  const out = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
  try {
    if (fs.writeSync(out.fd, bytes) !== bytes.byteLength) throw new Error('Incomplete write')
    fs.fsyncSync(out.fd)
  } finally {
    fs.closeSync(out.fd)
  }
}

export class StudioLibrary {
  private dir: string
  private watcher: fs.Watcher | null = null
  private subscriptions: Set<StudioCatalogListener> = new Set()

  constructor(root: string, conversation: string) {
    if (!conversation || conversation.length > 128) throw new Error('Invalid conversation')
    this.dir = root + '/studio-' + encodeURIComponent(conversation)
    if (!fs.accessSync(this.dir)) fs.mkdirSync(this.dir)
  }

  list(): StudioItem[] {
    return fs.listFileSync(this.dir).filter((name: string) => /^\d{13}-[a-f0-9-]{36}-.+\.(jpeg|jpg|webp|png|mp4)$/i.test(name))
      .sort().map((name: string) => new StudioItem(this.dir + '/' + name))
  }

  subscribe(listener: StudioCatalogListener): void {
    StudioCatalogEvents.subscribe(this.dir, listener)
    this.subscriptions.add(listener)
    if (this.watcher) return
    try {
      // Deletes and moves from another writer (including a sync client).
      const watcher = fs.createWatcher(this.dir, 0x200 | 0x40 | 0x80, () => {
        if (this.watcher === watcher) StudioCatalogEvents.publish(this.dir)
      })
      watcher.start()
      this.watcher = watcher
    } catch {
      // In-process mutations still publish directly when file watching is unavailable.
      this.watcher = null
    }
  }

  unsubscribe(listener: StudioCatalogListener): void {
    StudioCatalogEvents.unsubscribe(this.dir, listener)
    this.subscriptions.delete(listener)
    if (this.subscriptions.size === 0 && this.watcher) {
      const watcher = this.watcher
      this.watcher = null
      try { watcher.stop() } catch {} // Removed directory already stopped it.
    }
  }

  private create(name: string): string {
    return this.dir + '/' + Date.now() + '-' + util.generateRandomUUID() + '-' + name
  }

  draft(item: StudioItem): string {
    return fs.accessSync(item.path + '.draft') ? fs.readTextSync(item.path + '.draft') : ''
  }

  saveDraft(item: StudioItem, data: string): void {
    if (!fs.accessSync(item.path)) throw new Error('The item was removed')
    const path = item.path + '.draft'
    if (!data) {
      discard(path)
      return
    }
    try {
      put(path + '.part', new util.TextEncoder().encodeInto(data).buffer as ArrayBuffer)
      fs.renameSync(path + '.part', path)
    } finally {
      discard(path + '.part')
    }
  }

  remove(item: StudioItem): void {
    fs.unlinkSync(item.path)
    discard(item.path + '.draft')
    StudioCatalogEvents.publish(this.dir)
  }

  async add(uri: string): Promise<string> {
    const name = new fileUri.FileUri(uri).name.replace(/[\/\\:*?<>|\x00-\x1f]/g, '_').slice(-62)
    if (!/\.(jpeg|jpg|webp|png|mp4)$/i.test(name)) throw new Error('Select JPEG, PNG, WebP or MP4')
    const target = this.create(name)
    const temp = target + '.part'
    const source = await fs.open(uri, fs.OpenMode.READ_ONLY)
    try {
      const length = fs.statSync(source.fd).size
      if (length <= 0 || length > 256 * 1024 * 1024) throw new Error('Select a file up to 256 MB')
      await fs.copyFile(source.fd, temp)
      if (fs.statSync(temp).size !== length) throw new Error('Copy interrupted')
      if (name.toLowerCase().endsWith('.mp4')) {
        const fd = fs.openSync(temp)
        try {
          const header = new ArrayBuffer(8)
          if (fs.readSync(fd.fd, header) !== 8 || new DataView(header).getUint32(4) !== 0x66747970) {
            throw new Error('Invalid MP4 container')
          }
        } finally {
          fs.closeSync(fd.fd)
        }
      } else {
        const decoder = image.createImageSource(temp)
        try {
          const info = await decoder.getImageInfo()
          if (info.size.width * info.size.height > 32000000) throw new Error('Image exceeds 32 MP')
        } finally {
          await decoder.release()
        }
      }
      fs.renameSync(temp, target)
      StudioCatalogEvents.publish(this.dir)
      return target
    } finally {
      fs.closeSync(source.fd)
      discard(temp)
    }
  }

  async save(item: StudioItem, destination: string): Promise<void> {
    const target = await fs.open(destination, fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
    try {
      await fs.copyFile(item.path, target.fd)
      if (fs.statSync(target.fd).size !== item.size) throw new Error('Copy incomplete')
    } finally {
      fs.closeSync(target.fd)
    }
  }

  async render(item: StudioItem, edit: StudioFrame, limit: number): Promise<image.PixelMap> {
    const source = image.createImageSource(item.path)
    try {
      const info = await source.getImageInfo()
      const ratio = Math.min(1, limit / Math.max(info.size.width, info.size.height))
      const w = Math.max(1, Math.round(info.size.width * ratio))
      const h = Math.max(1, Math.round(info.size.height * ratio))
      const bitmap = await source.createPixelMap({ desiredSize: { width: w, height: h } })
      try {
        const bounds = cropSize(edit.degrees % 180 ? h : w, edit.degrees % 180 ? w : h, edit)
        const width = px2vp(bounds.width)
        const height = px2vp(bounds.height)
        const surface = new OffscreenCanvas(width, height)
        const canvas = surface.getContext('2d')
        canvas.save()
        canvas.translate(width / 2, height / 2)
        canvas.rotate(edit.degrees * Math.PI / 180)
        canvas.drawImage(bitmap, -px2vp(w) / 2, -px2vp(h) / 2, px2vp(w), px2vp(h))
        canvas.restore()
        if (edit.label) {
          canvas.textAlign = 'center'
          canvas.textBaseline = 'middle'
          canvas.font = 'bold ' + Math.max(1, Math.round(Math.min(width, height) / 12)) + 'px sans-serif'
          canvas.fillStyle = 'rgba(0,0,0,0.65)'
          canvas.fillRect(0, height * 0.43, width, height * 0.14)
          canvas.fillStyle = '#FFFFFF'
          canvas.fillText(edit.label, width / 2, height / 2, width * 0.94)
        }
        return canvas.getPixelMap(0, 0, width, height)
      } finally {
        await bitmap.release()
      }
    } finally {
      await source.release()
    }
  }

  async exportCopy(item: StudioItem, edit: StudioFrame): Promise<string> {
    edit.validate()
    const path = this.create(item.video ? 'Silent.mp4' : 'Edited.png')
    const temp = path + '.part'
    try {
      if (item.video) {
        if (!edit.muted) throw new Error('Video export requires mute')
        if (item.size > 32 * 1024 * 1024) throw new Error('Silent export supports MP4 up to 32 MB')
        const input = await fs.open(item.path)
        const bytes = new ArrayBuffer(item.size)
        try {
          if (await fs.read(input.fd, bytes) !== item.size) throw new Error('Incomplete video')
        } finally {
          fs.closeSync(input.fd)
        }
        put(temp, silentVideo(bytes, edit.start, edit.end))
      } else {
        const bitmap = await this.render(item, edit, 3072)
        const packer = image.createImagePacker()
        try {
          put(temp, await packer.packing(bitmap, { format: 'image/png', quality: 100 }))
        } finally {
          await packer.release()
          await bitmap.release()
        }
      }
      if (!fs.accessSync(item.path)) throw new Error('Source deleted')
      fs.renameSync(temp, path)
      StudioCatalogEvents.publish(this.dir)
      return path
    } finally {
      discard(temp)
    }
  }
}
