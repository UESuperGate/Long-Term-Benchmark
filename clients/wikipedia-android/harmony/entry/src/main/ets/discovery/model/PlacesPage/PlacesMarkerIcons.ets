import { image } from '@kit.ImageKit'
import { http } from '@kit.NetworkKit'

const DIGITS: string[][] = [
  ['111', '101', '101', '101', '111'],
  ['010', '110', '010', '010', '111'],
  ['111', '001', '111', '100', '111'],
  ['111', '001', '111', '001', '111'],
  ['101', '101', '111', '001', '001'],
  ['111', '100', '111', '001', '111'],
  ['111', '100', '111', '101', '111'],
  ['111', '001', '001', '001', '001'],
  ['111', '101', '111', '101', '111'],
  ['111', '101', '111', '001', '111']
]

export class PlacesMarkerIcons {
  private cache: Map<string, image.PixelMap> = new Map<string, image.PixelMap>()
  private red: number = 0
  private green: number = 0
  private blue: number = 0

  setTint(red: number, green: number, blue: number): void {
    this.red = red
    this.green = green
    this.blue = blue
  }

  private paint(buffer: Uint8Array, width: number, x: number, y: number,
    red: number, green: number, blue: number, alpha: number = 255): void {
    const offset = (y * width + x) * 4
    buffer[offset] = red
    buffer[offset + 1] = green
    buffer[offset + 2] = blue
    buffer[offset + 3] = alpha
  }

  async cluster(count: number): Promise<image.PixelMap> {
    const width = 48
    const pixels = new Uint8Array(width * width * 4)
    for (let y = 0; y < width; y++) {
      for (let x = 0; x < width; x++) {
        const distance = Math.hypot(x - 23.5, y - 23.5)
        if (distance <= 23.5 && distance >= 21.5) this.paint(pixels, width, x, y, 255, 255, 255)
        else if (distance < 21.5) this.paint(pixels, width, x, y,
          this.red, this.green, this.blue, 204)
      }
    }
    const label = count.toString()
    const scale = label.length > 2 ? 3 : 4
    const textWidth = label.length * (3 * scale + scale) - scale
    const left = Math.floor((width - textWidth) / 2)
    const top = Math.floor((width - 5 * scale) / 2)
    for (let index = 0; index < label.length; index++) {
      const glyph = DIGITS[Number(label[index])]
      for (let row = 0; row < 5; row++) {
        for (let col = 0; col < 3; col++) {
          if (glyph[row][col] !== '1') continue
          for (let yy = 0; yy < scale; yy++) {
            for (let xx = 0; xx < scale; xx++) {
              this.paint(pixels, width, left + index * 4 * scale + col * scale + xx,
                top + row * scale + yy, 255, 255, 255)
            }
          }
        }
      }
    }
    return image.createPixelMap(pixels.buffer, {
      size: { width: width, height: width }, pixelFormat: image.PixelMapFormat.RGBA_8888
    })
  }

  async article(pageId: number, url: string | undefined, selected: boolean): Promise<image.PixelMap> {
    const size = selected ? 70 : 40
    const cacheKey = `${pageId}:${size}`
    const cached = this.cache.get(cacheKey)
    if (cached) return cached
    const innerSize = size - 4
    let sourcePixels: Uint8Array | undefined
    if (url) {
      const request = http.createHttp()
      try {
        const response = await request.request(url, {
          method: http.RequestMethod.GET
        })
        const source = image.createImageSource(response.result as ArrayBuffer)
        const decoded = await source.createPixelMap({
          desiredSize: { width: innerSize, height: innerSize },
          desiredPixelFormat: image.PixelMapFormat.RGBA_8888
        })
        const bytes = new ArrayBuffer(innerSize * innerSize * 4)
        await decoded.readPixelsToBuffer(bytes)
        sourcePixels = new Uint8Array(bytes)
        decoded.release()
        source.release()
      } catch (_) {
        sourcePixels = undefined
      } finally {
        request.destroy()
      }
    }
    const pixels = new Uint8Array(size * size * 4)
    const radius = size / 2
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        const distance = Math.hypot(x + 0.5 - radius, y + 0.5 - radius)
        if (distance >= radius) continue
        if (distance >= radius - 2) {
          this.paint(pixels, size, x, y, 255, 255, 255)
        } else if (sourcePixels) {
          const sourceX = Math.max(0, Math.min(innerSize - 1, x - 2))
          const sourceY = Math.max(0, Math.min(innerSize - 1, y - 2))
          const index = (sourceY * innerSize + sourceX) * 4
          this.paint(pixels, size, x, y, sourcePixels[index], sourcePixels[index + 1],
            sourcePixels[index + 2], sourcePixels[index + 3])
        } else {
          this.paint(pixels, size, x, y, this.red, this.green, this.blue)
        }
      }
    }
    const icon = await image.createPixelMap(pixels.buffer, {
      size: { width: size, height: size }, pixelFormat: image.PixelMapFormat.RGBA_8888
    })
    this.cache.set(cacheKey, icon)
    return icon
  }
}
