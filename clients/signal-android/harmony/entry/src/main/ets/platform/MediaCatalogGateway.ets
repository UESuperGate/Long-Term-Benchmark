import http from '@ohos.net.http'
import fs from '@ohos.file.fs'
import picker from '@ohos.file.picker'
import fileUri from '@ohos.file.fileuri'
import crypto from '@ohos.security.cryptoFramework'
import { common } from '@kit.AbilityKit'
import { LibraryState } from '../core/MediaLibrary'
import { GifProvider, GifResult, LocalGifProvider, StickerChunkProvider, StickerFile, StickerOffer } from '../core/MediaCatalogService'

interface GifWireResponse { results: GifResult[] }
interface StickerWireResponse { packs: StickerOffer[] }

export class MediaCatalogGateway implements GifProvider, StickerChunkProvider {
  private endpoint: string
  private local: LocalGifProvider = new LocalGifProvider()

  constructor(endpoint: string) { this.endpoint = endpoint.trim().replace(/\/$/, '') }

  private async request(path: string, binary: boolean = false, start: number = 0, end: number = 0): Promise<string | ArrayBuffer> {
    const connection = http.createHttp()
    try {
      const headers: Record<string, string> = {}
      if (binary) headers['Range'] = 'bytes=' + start + '-' + end
      const response = await connection.request(this.endpoint + path, {
        method: http.RequestMethod.GET, header: headers,
        expectDataType: binary ? http.HttpDataType.ARRAY_BUFFER : http.HttpDataType.STRING,
        usingCache: false, connectTimeout: 5000, readTimeout: 15000
      })
      if (response.responseCode !== (binary ? 206 : 200)) throw new Error('Media catalog HTTP ' + response.responseCode)
      if (binary && !(response.result instanceof ArrayBuffer)) throw new Error('Invalid media chunk')
      if (!binary && typeof response.result !== 'string') throw new Error('Invalid media catalog')
      return response.result as string | ArrayBuffer
    } finally { connection.destroy() }
  }

  async search(query: string, local: LibraryState): Promise<GifResult[]> {
    if (!this.endpoint) return this.local.search(query, local)
    const body = await this.request('/gifs?q=' + encodeURIComponent(query)) as string
    const wire = JSON.parse(body) as GifWireResponse
    if (!wire || !Array.isArray(wire.results) || wire.results.length > 100) throw new Error('Invalid GIF catalog')
    for (const result of wire.results) {
      if (!result.key || !result.name || !Array.isArray(result.tags) || !result.url.startsWith('https://')) {
        throw new Error('Invalid GIF search result')
      }
    }
    return wire.results
  }

  async offers(): Promise<StickerOffer[]> {
    if (!this.endpoint) return []
    const body = await this.request('/sticker-packs') as string
    const wire = JSON.parse(body) as StickerWireResponse
    if (!wire || !Array.isArray(wire.packs) || wire.packs.length > 100) throw new Error('Invalid sticker catalog')
    return wire.packs
  }

  async fetchGif(url: string): Promise<ArrayBuffer> {
    if (!this.endpoint || !url.startsWith(this.endpoint + '/')) throw new Error('GIF URL outside catalog')
    const connection = http.createHttp()
    try {
      const response = await connection.request(url, {
        method: http.RequestMethod.GET, expectDataType: http.HttpDataType.ARRAY_BUFFER,
        usingCache: false, connectTimeout: 5000, readTimeout: 15000
      })
      if (response.responseCode !== 200 || !(response.result instanceof ArrayBuffer) ||
        response.result.byteLength < 6 || response.result.byteLength > 8388608) throw new Error('Invalid GIF download')
      return response.result
    } finally { connection.destroy() }
  }

  async read(file: StickerFile, offset: number, count: number): Promise<Uint8Array> {
    if (!this.endpoint || !file.url.startsWith(this.endpoint + '/')) throw new Error('Sticker URL outside catalog')
    const path = file.url.substring(this.endpoint.length)
    const bytes = await this.request(path, true, offset, offset + count - 1) as ArrayBuffer
    return new Uint8Array(bytes)
  }
}

export class PickedStickerChunks implements StickerChunkProvider {
  private contents: Uint8Array[] = []

  async select(ctx: common.UIAbilityContext, title: string): Promise<StickerOffer | null> {
    const name = title.trim()
    if (!name) throw new Error('Name the sticker pack first')
    const options = new picker.DocumentSelectOptions()
    options.maxSelectNumber = 24
    const uris = await new picker.DocumentViewPicker(ctx).select(options)
    if (!uris.length) return null
    this.contents = []
    const files: StickerFile[] = []
    const packDigest = crypto.createMd('SHA256')
    let total = 0
    for (let i = 0; i < uris.length; i++) {
      const filename = new fileUri.FileUri(uris[i]).name
      const extension = filename.substring(filename.lastIndexOf('.') + 1).toLowerCase()
      if (!['png', 'webp', 'jpg', 'jpeg'].includes(extension)) throw new Error('Select PNG, WebP or JPEG stickers')
      const fd = fs.openSync(uris[i], fs.OpenMode.READ_ONLY)
      try {
        const size = fs.statSync(fd.fd).size
        total += size
        if (size < 1 || total > 33554432) throw new Error('Select up to 32 MB in total')
        const buffer = new ArrayBuffer(size)
        const bytes = new Uint8Array(buffer)
        let offset = 0
        while (offset < size) {
          const chunk = new ArrayBuffer(Math.min(65536, size - offset))
          const read = fs.readSync(fd.fd, chunk)
          if (read <= 0) throw new Error('Incomplete local sticker read')
          bytes.set(new Uint8Array(chunk, 0, read), offset)
          offset += read
        }
        const digest = crypto.createMd('SHA256')
        await digest.update({ data: bytes })
        await packDigest.update({ data: bytes })
        let sha256 = ''
        for (const byte of (await digest.digest()).data) sha256 += byte.toString(16).padStart(2, '0')
        this.contents.push(bytes)
        files.push({ name: filename, extension: extension, size: size, sha256: sha256, url: i.toString() })
      } finally { fs.closeSync(fd.fd) }
    }
    let id = 'picked_'
    for (const byte of (await packDigest.digest()).data) id += byte.toString(16).padStart(2, '0')
    return { id: id, title: name, files: files }
  }

  async read(file: StickerFile, offset: number, count: number): Promise<Uint8Array> {
    const index = Number(file.url)
    const source = this.contents[index]
    if (!Number.isInteger(index) || !source || offset < 0 || offset + count > source.length) {
      throw new Error('Local sticker source unavailable')
    }
    return source.slice(offset, offset + count)
  }
}
