import fs from '@ohos.file.fs'
import image from '@ohos.multimedia.image'
import crypto from '@ohos.security.cryptoFramework'
import { LibraryDisk } from './LibraryDisk'
import { StickerFile, StickerInstallSink, StickerOffer } from '../core/MediaCatalogService'
import { setInstalled } from '../core/MediaLibrary'

function remove(path: string): void {
  if (fs.accessSync(path)) fs.unlinkSync(path)
}

export class StickerDiskSink implements StickerInstallSink {
  private disk: LibraryDisk
  private root: string
  private keys: string[] = []
  private temps: string[] = []
  private ready: string[] = []
  private published: boolean = false
  private token: string = ''
  private static sequence: number = 0

  constructor(disk: LibraryDisk, root: string) { this.disk = disk; this.root = root + '/keyboard_v1/' }

  begin(offer: StickerOffer): void {
    if (!/^[A-Za-z0-9_-]{1,80}$/.test(offer.id)) throw new Error('Invalid sticker offer ID')
    StickerDiskSink.sequence = Math.max(Date.now(), StickerDiskSink.sequence + 1)
    this.token = StickerDiskSink.sequence.toString()
    // Only a single install can run. Discard interrupted writes on cold restart.
    // Retain complete, verified files for retry for up to one day.
    for (const name of fs.listFileSync(this.root)) {
      if (/^m[0-9]+_[0-9]+\.(png|webp|jpg|jpeg)\.part$/.test(name)) remove(this.root + name)
      if (/^download_[A-Za-z0-9_-]+\.ready$/.test(name) &&
        Date.now() - fs.statSync(this.root + name).mtime * 1000 > 86400000) remove(this.root + name)
    }
    this.keys = []
    this.temps = []
    this.ready = []
    this.published = false
    for (let i = 0; i < offer.files.length; i++) {
      const key = 'm' + this.token + '_' + i + '.' + offer.files[i].extension
      if (fs.accessSync(this.root + key) || fs.accessSync(this.root + key + '.part')) throw new Error('Sticker download collision')
      this.keys.push(key)
      this.temps.push(this.root + key + '.part')
      this.ready.push(this.root + 'download_' + offer.id + '_' + i + '_' + offer.files[i].sha256 + '.ready')
    }
  }

  async resume(index: number, file: StickerFile): Promise<boolean> {
    const path = this.ready[index]
    if (!fs.accessSync(path)) return false
    try {
      await this.verifyPath(path, file)
      return true
    } catch (_) {
      remove(path)
      return false
    }
  }

  append(index: number, bytes: Uint8Array): void {
    const path = this.temps[index]
    const fd = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.APPEND)
    try {
      if (fs.writeSync(fd.fd, bytes.slice().buffer) !== bytes.length) throw new Error('Incomplete sticker write')
      fs.fsyncSync(fd.fd)
    } finally { fs.closeSync(fd.fd) }
  }

  private async verifyPath(path: string, file: StickerFile): Promise<void> {
    if (fs.statSync(path).size !== file.size) throw new Error('Sticker size mismatch')
    const fd = fs.openSync(path, fs.OpenMode.READ_ONLY)
    try {
      const digest = crypto.createMd('SHA256')
      let remaining = file.size
      while (remaining > 0) {
        const bytes = new ArrayBuffer(Math.min(65536, remaining))
        const read = fs.readSync(fd.fd, bytes)
        if (read !== bytes.byteLength) throw new Error('Incomplete sticker verification')
        await digest.update({ data: new Uint8Array(bytes) })
        remaining -= read
      }
      const hash = (await digest.digest()).data
      let hex = ''
      for (const byte of hash) hex += byte.toString(16).padStart(2, '0')
      if (hex.toLowerCase() !== file.sha256.toLowerCase()) throw new Error('Sticker integrity mismatch')
    } finally { fs.closeSync(fd.fd) }
    const decoder = image.createImageSource(path)
    try {
      const info = await decoder.getImageInfo(0)
      const expected = 'image/' + (file.extension === 'jpg' ? 'jpeg' : file.extension)
      if (info.mimeType !== expected || info.size.width * info.size.height > 16777216) {
        throw new Error('Unsupported sticker image')
      }
    } finally { await decoder.release() }
  }

  async verify(index: number, file: StickerFile): Promise<void> {
    await this.verifyPath(this.temps[index], file)
    fs.renameSync(this.temps[index], this.ready[index])
  }

  publish(offer: StickerOffer): void {
    const existing = this.disk.read().packs.find(pack => pack.sourceId === offer.id)
    if (existing) {
      this.disk.update(state => setInstalled(state, existing.id, true))
      for (const path of this.ready) remove(path)
      this.published = true
      return
    }
    const id = 'p' + this.token
    for (let i = 0; i < this.keys.length; i++) fs.renameSync(this.ready[i], this.root + this.keys[i])
    this.disk.update(state => {
      if (state.packs.some(pack => pack.title.toLowerCase() === offer.title.toLowerCase())) {
        throw new Error('Pack name already used')
      }
      state.packs.push({ id: id, title: offer.title, sourceId: offer.id })
      for (let i = 0; i < this.keys.length; i++) {
        state.assets.push({ key: this.keys[i], name: offer.files[i].name, pack: id, kind: 'Stickers' })
      }
      setInstalled(state, id, true)
    })
    this.published = true
  }

  abort(): void {
    if (this.published) return
    for (const path of this.temps) remove(path)
    for (const key of this.keys) remove(this.root + key)
  }
}
