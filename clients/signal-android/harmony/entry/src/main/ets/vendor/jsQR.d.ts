export interface QrCodeResult {
  data: string
}

declare function jsQR(data: Uint8ClampedArray, width: number, height: number): QrCodeResult | null
export default jsQR
