import image from '@ohos.multimedia.image';
import util from '@ohos.util';
import { FullMediaBytes } from './FullMediaBytes';

export interface FullTransformedImage { source: string; mime: string; width: number; height: number; }

export async function transformFullImage(sourceValue: string, rotation: number, crop: string,
  storage: FullMediaBytes | null = null, outputPath: string = ''): Promise<FullTransformedImage> {
  if ((!sourceValue.startsWith('data:image/') || !sourceValue.includes(';base64,')) &&
    !sourceValue.startsWith('file://')) throw new Error('Choose a locally retained image before editing');
  if (![0, 90, 180, 270].includes(rotation) || !['', 'square', 'wide'].includes(crop)) throw new Error('Invalid image edit');
  let mime = 'image/jpeg';
  let source: image.ImageSource;
  if (sourceValue.startsWith('file://')) {
    source = image.createImageSource(sourceValue.slice(7));
  } else {
    const marker = sourceValue.indexOf(';base64,');
    mime = sourceValue.slice(5, marker);
    const encoded = sourceValue.slice(marker + 8);
    if (encoded.length > 3500000) throw new Error('Image is too large for local editing');
    const bytes = new util.Base64Helper().decodeSync(encoded);
    source = image.createImageSource(bytes.buffer as ArrayBuffer);
  }
  const pixel = await source.createPixelMap();
  const packer = image.createImagePacker();
  try {
    if (rotation) await pixel.rotate(rotation);
    let info = await pixel.getImageInfo();
    if (crop) {
      const width = info.size.width;
      const height = info.size.height;
      const targetWidth = crop === 'square' ? Math.min(width, height) : Math.min(width, Math.floor(height * 16 / 9));
      const targetHeight = crop === 'square' ? targetWidth : Math.min(height, Math.floor(targetWidth * 9 / 16));
      if (targetWidth < 1 || targetHeight < 1) throw new Error('Image cannot be cropped');
      await pixel.crop({ x: Math.floor((width - targetWidth) / 2), y: Math.floor((height - targetHeight) / 2),
        size: { width: targetWidth, height: targetHeight } });
      info = await pixel.getImageInfo();
    }
    const format = mime === 'image/png' ? 'image/png' : 'image/jpeg';
    const packed = await packer.packToData(pixel, { format: format, quality: 88 });
    if (storage !== null && outputPath.length > 0) {
      storage.writeBytes(outputPath, new Uint8Array(packed));
      return { source: 'file://' + outputPath, mime: format,
        width: info.size.width, height: info.size.height };
    }
    const output = new util.Base64Helper().encodeToStringSync(new Uint8Array(packed));
    return { source: 'data:' + format + ';base64,' + output, mime: format,
      width: info.size.width, height: info.size.height };
  } finally { await pixel.release(); await source.release(); await packer.release(); }
}
