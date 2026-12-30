import fs from '@ohos.file.fs'
import picker from '@ohos.file.picker'
import image from '@ohos.multimedia.image'
import { common } from '@kit.AbilityKit'
import jsQR from '../vendor/jsQR'

// Picker grants are short lived. Decode immediately and return text only.
export async function pickQrText(ctx: common.UIAbilityContext): Promise<string> {
  const options = new picker.DocumentSelectOptions()
  options.maxSelectNumber = 1
  const uris = await new picker.DocumentViewPicker(ctx).select(options)
  if (uris.length === 0) return ''
  const file = fs.openSync(uris[0], fs.OpenMode.READ_ONLY)
  try {
    const length = fs.statSync(file.fd).size
    if (length <= 0 || length > 33554432) throw new Error('Select an image up to 32 MB')
    const source = image.createImageSource(file.fd)
    try {
      const info = await source.getImageInfo()
      if (info.size.width <= 0 || info.size.height <= 0 ||
        info.size.width * info.size.height > 16000000) throw new Error('QR image is too large')
      const scale = Math.min(1, 1600 / Math.max(info.size.width, info.size.height))
      const bitmap = await source.createPixelMap({
        desiredSize: { width: Math.max(1, Math.round(info.size.width * scale)),
          height: Math.max(1, Math.round(info.size.height * scale)) },
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888
      })
      try {
        const size = await bitmap.getImageInfo()
        const width = size.size.width
        const height = size.size.height
        const bytes = new ArrayBuffer(bitmap.getPixelBytesNumber())
        await bitmap.readPixelsToBuffer(bytes)
        const raw = new Uint8Array(bytes)
        if (height <= 0 || width <= 0 || raw.length % height !== 0) throw new Error('Unsupported QR image layout')
        const stride = raw.length / height
        if (stride < width * 4) throw new Error('Unsupported QR image stride')
        const pixels = new Uint8ClampedArray(width * height * 4)
        for (let row = 0; row < height; row++) {
          for (let column = 0; column < width * 4; column++) {
            pixels[row * width * 4 + column] = raw[row * stride + column]
          }
        }
        const result = jsQR(pixels, width, height)
        if (!result || !result.data) throw new Error('No QR code found in image')
        return result.data
      } finally { await bitmap.release() }
    } finally { await source.release() }
  } finally { fs.closeSync(file.fd) }
}
