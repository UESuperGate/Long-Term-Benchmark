import image from '@ohos.multimedia.image';
import codec from 'libelementxqrcode.so';

// Pixels and raw payload bytes only. SDK parsing and owner verification remain
// in MatrixClient / LinkNewDevice, including invalid and unsupported QR errors.
export class DeviceQrCode {
  static async render(payload:Uint8Array,side:number=512):Promise<image.PixelMap> {
    const pixels:Uint8Array=await codec.encode(payload,side) as Uint8Array;
    try {
      return await image.createPixelMap(pixels.buffer as ArrayBuffer,{size:{width:side,height:side},pixelFormat:image.PixelMapFormat.RGBA_8888,editable:false});
    } finally { pixels.fill(0); }
  }

  static async decodePixels(pixelMap:image.PixelMap):Promise<Uint8Array> {
    const info=await pixelMap.getImageInfo();
    if(info.pixelFormat!==image.PixelMapFormat.RGBA_8888)throw new Error('QR scanner requires RGBA pixels');
    const width=info.size.width,height=info.size.height;
    if(width<1||height<1||width>4096||height>4096)throw new Error('QR image dimensions exceed scanner limits');
    const pixels=new ArrayBuffer(width*height*4);
    const area:image.PositionArea={pixels:pixels,offset:0,stride:width*4,region:{x:0,y:0,size:{width:width,height:height}}};
    try { await pixelMap.readPixels(area);return await codec.decode(new Uint8Array(pixels),width,height) as Uint8Array; }
    finally { new Uint8Array(pixels).fill(0); }
  }

  static async decodeImage(encoded:Uint8Array):Promise<Uint8Array> {
    if(!encoded.length||encoded.length>32*1024*1024)throw new Error('Invalid QR source image size');
    const copy=encoded.slice();const source=image.createImageSource(copy.buffer as ArrayBuffer);
    try {
      const info=await source.getImageInfo();const ratio=Math.min(1,2048/Math.max(info.size.width,info.size.height));
      const pixelMap=await source.createPixelMap({desiredPixelFormat:image.PixelMapFormat.RGBA_8888,desiredSize:{width:Math.max(1,Math.floor(info.size.width*ratio)),height:Math.max(1,Math.floor(info.size.height*ratio))}});
      try { return await DeviceQrCode.decodePixels(pixelMap); }
      finally { await pixelMap.release(); }
    } finally { await source.release();copy.fill(0); }
  }
}
