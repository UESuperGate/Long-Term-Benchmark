import fs from '@ohos.file.fs'
import picker from '@ohos.file.picker'
import fileUri from '@ohos.file.fileuri'
import image from '@ohos.multimedia.image'
import util from '@ohos.util'
import { common } from '@kit.AbilityKit'
import { LibraryState, LibraryAsset, checkLibrary, setInstalled } from '../core/MediaLibrary'
import { GifResult } from '../core/MediaCatalogService'

export class LibraryDisk {
  private root: string
  private index: string
  private static importing: boolean = false

  constructor(dir: string) {
    this.root = dir + '/keyboard_v1/'
    if (!fs.accessSync(this.root)) fs.mkdirSync(this.root)
    this.index = this.root + 'index.json'
  }

  read(): LibraryState {
    if (!fs.accessSync(this.index)) return new LibraryState()
    const state = JSON.parse(fs.readTextSync(this.index)) as LibraryState
    checkLibrary(state)
    return state
  }

  // Re-read inside the synchronous transaction so a returning picker cannot undo newer choices.
  update(change: (state: LibraryState) => void): LibraryState {
    const state = this.read()
    change(state)
    checkLibrary(state)
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(state))
    const tmp = this.index + '.tmp'
    const f = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
    try {
      if (fs.writeSync(f.fd, bytes.buffer) !== bytes.byteLength) throw new Error('Incomplete catalog write')
      fs.fsyncSync(f.fd)
    } finally { fs.closeSync(f) }
    fs.renameSync(tmp, this.index)
    return state
  }

  uri(asset: LibraryAsset): string {
    return fileUri.getUriFromPath(this.root + asset.key)
  }

  available(asset: LibraryAsset): boolean {
    return asset.kind === 'Emoji' || fs.accessSync(this.root + asset.key)
  }

  async cacheGif(result: GifResult, bytes: ArrayBuffer): Promise<LibraryAsset> {
    if (bytes.byteLength < 6 || bytes.byteLength > 8388608) throw new Error('GIF exceeds 8 MB')
    const magic = new Uint8Array(bytes)
    if (magic[0] !== 71 || magic[1] !== 73 || magic[2] !== 70 || magic[3] !== 56 ||
      (magic[4] !== 55 && magic[4] !== 57) || magic[5] !== 97) throw new Error('Invalid GIF data')
    const token = Date.now().toString()
    const asset: LibraryAsset = { key: 'm' + token + '_0.gif', name: result.name,
      pack: '', kind: 'GIF', tags: result.tags }
    const path = this.root + asset.key
    const tmp = path + '.part'
    if (fs.accessSync(path) || fs.accessSync(tmp)) throw new Error('GIF cache collision')
    try {
      const fd = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
      try {
        if (fs.writeSync(fd.fd, bytes) !== bytes.byteLength) throw new Error('Incomplete GIF cache')
        fs.fsyncSync(fd.fd)
      } finally { fs.closeSync(fd.fd) }
      const decoder = image.createImageSource(tmp)
      try {
        const info = await decoder.getImageInfo(0)
        if (info.mimeType !== 'image/gif' || info.size.width * info.size.height > 16777216) {
          throw new Error('Invalid GIF image')
        }
      } finally { await decoder.release() }
      fs.renameSync(tmp, path)
      this.update(s => { s.assets.push(asset) })
      return asset
    } catch (error) {
      if (fs.accessSync(path)) fs.unlinkSync(path)
      throw error as Error
    } finally { if (fs.accessSync(tmp)) fs.unlinkSync(tmp) }
  }

  async importFiles(ctx: common.UIAbilityContext, title: string, gifs: boolean,
    current: () => boolean): Promise<LibraryState> {
    if (LibraryDisk.importing) throw new Error('Another import is in progress')
    const name = title.trim()
    if (!gifs && !name) throw new Error('Name the sticker pack first')
    const files: string[] = []
    const additions: LibraryAsset[] = []
    LibraryDisk.importing = true
    try {
      const options = new picker.DocumentSelectOptions()
      options.maxSelectNumber = 24
      const uris = await new picker.DocumentViewPicker(ctx).select(options)
      if (!uris.length || !current()) return this.read()
      const token = Date.now().toString()
      const id = gifs ? '' : 'p' + token
      let total = 0
      for (let i = 0; i < uris.length; i++) {
        const filename = new fileUri.FileUri(uris[i]).name
        const ext = filename.slice(filename.lastIndexOf('.') + 1).toLowerCase()
        if (gifs ? ext !== 'gif' : !['png', 'webp', 'jpg', 'jpeg'].includes(ext)) {
          throw new Error(gifs ? 'Select GIF files' : 'Select PNG, WebP or JPEG stickers')
        }
        const key = 'm' + token + '_' + i.toString() + '.' + ext
        const path = this.root + key
        if (fs.accessSync(path)) throw new Error('Import collision. Please retry.')
        const input = fs.openSync(uris[i], fs.OpenMode.READ_ONLY)
        try {
          const size = fs.statSync(input.fd).size
          total += size
          if (size <= 0 || total > 33554432) throw new Error('Select up to 32 MB in total')
          files.push(path)
          await fs.copyFile(input.fd, path)
          if (fs.statSync(path).size !== size) throw new Error('Incomplete copy')
        } finally { fs.closeSync(input) }
        const source = image.createImageSource(path)
        try {
          const info = await source.getImageInfo(0)
          const expected = 'image/' + (ext === 'jpg' ? 'jpeg' : ext)
          if (info.mimeType !== expected || info.size.width * info.size.height > 16777216) {
            throw new Error('Image format or size is unsupported')
          }
        } finally { await source.release() }
        if (!current()) throw new Error('Import cancelled')
        additions.push({ key: key, pack: id, name: filename, kind: gifs ? 'GIF' : 'Stickers',
          tags: gifs ? name.toLowerCase().split(' ').filter(tag => tag.length > 0).slice(0, 32) : [] })
      }
      return this.update(s => {
        if (!gifs) {
          if (s.packs.some(p => p.title.toLowerCase() === name.toLowerCase())) throw new Error('Pack name already used')
          s.packs.push({ id: id, title: name })
          setInstalled(s, id, true)
        }
        s.assets = s.assets.concat(additions)
      })
    } catch (error) {
      files.forEach(path => {
        try { if (fs.accessSync(path)) fs.unlinkSync(path) } catch (_) { console.warn('Unable to clear partial media copy') }
      })
      throw error as Error
    } finally { LibraryDisk.importing = false }
  }
}
