import { LibraryAsset, LibraryState } from './MediaLibrary'

export interface GifResult {
  key: string
  name: string
  tags: string[]
  url: string
}

export interface GifProvider {
  search(query: string, local: LibraryState): Promise<GifResult[]>
}

export class LocalGifProvider implements GifProvider {
  async search(query: string, local: LibraryState): Promise<GifResult[]> {
    const words = query.toLowerCase().trim().split(' ').filter(word => word.length > 0)
    const results: GifResult[] = []
    for (const asset of local.assets) {
      if (asset.kind !== 'GIF') continue
      const searchable = (asset.name + ' ' + (asset.tags ? asset.tags.join(' ') : '')).toLowerCase()
        .replaceAll('_', ' ').replaceAll('-', ' ')
      if (words.every(word => searchable.includes(word))) {
        results.push({ key: asset.key, name: asset.name, tags: searchable.split(' '), url: '' })
      }
    }
    return results
  }
}

export class GifSearchSession {
  private generation: number = 0
  private provider: GifProvider

  constructor(provider: GifProvider) { this.provider = provider }

  cancel(): void { this.generation++ }

  async search(query: string, local: LibraryState): Promise<GifResult[] | null> {
    const request = ++this.generation
    const results = await this.provider.search(query, local)
    return request === this.generation ? results : null
  }
}

export interface StickerFile {
  name: string
  extension: string
  size: number
  sha256: string
  url: string
}

export interface StickerOffer {
  id: string
  title: string
  files: StickerFile[]
}

export interface StickerChunkProvider {
  read(file: StickerFile, offset: number, count: number): Promise<Uint8Array>
}

export interface StickerInstallSink {
  begin(offer: StickerOffer): void
  resume(index: number, file: StickerFile): Promise<boolean>
  append(index: number, bytes: Uint8Array): void
  verify(index: number, file: StickerFile): Promise<void>
  publish(offer: StickerOffer): void
  abort(): void
}

export class StickerInstallSession {
  private generation: number = 0
  private static running: boolean = false

  cancel(): void { this.generation++ }

  async install(offer: StickerOffer, provider: StickerChunkProvider, sink: StickerInstallSink): Promise<void> {
    if (StickerInstallSession.running) throw new Error('Another sticker download is in progress')
    if (!offer.title.trim() || offer.files.length < 1 || offer.files.length > 24) throw new Error('Invalid sticker pack')
    let total = 0
    for (const file of offer.files) {
      if (!['png', 'webp', 'jpg', 'jpeg'].includes(file.extension) || !Number.isSafeInteger(file.size) || file.size < 1 || file.size > 33554432 ||
        !/^[0-9a-fA-F]{64}$/.test(file.sha256)) throw new Error('Invalid sticker asset')
      total += file.size
    }
    if (total > 33554432) throw new Error('Sticker pack exceeds 32 MB')
    const token = ++this.generation
    StickerInstallSession.running = true
    let published = false
    try {
      sink.begin(offer)
      for (let i = 0; i < offer.files.length; i++) {
        const file = offer.files[i]
        if (await sink.resume(i, file)) {
          if (token !== this.generation) throw new Error('Sticker download cancelled')
          continue
        }
        let offset = 0
        while (offset < file.size) {
          if (token !== this.generation) throw new Error('Sticker download cancelled')
          const count = Math.min(65536, file.size - offset)
          const chunk = await provider.read(file, offset, count)
          if (token !== this.generation) throw new Error('Sticker download cancelled')
          if (chunk.length !== count) throw new Error('Incomplete sticker chunk')
          sink.append(i, chunk)
          offset += chunk.length
        }
        await sink.verify(i, file)
        if (token !== this.generation) throw new Error('Sticker download cancelled')
      }
      sink.publish(offer)
      published = true
    } finally {
      StickerInstallSession.running = false
      if (!published) sink.abort()
    }
  }
}
