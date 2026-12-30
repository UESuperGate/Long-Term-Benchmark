import { resourceManager } from '@kit.LocalizationKit'
import { util } from '@kit.ArkTS'

@ObservedV2
export class LicensePageViewModel {
  @Trace name: string = ''
  @Trace body: string = ''

  load(asset: string, resources: resourceManager.ResourceManager): void {
    this.name = asset.substring(asset.lastIndexOf('/') + 1).trim()
    this.body = ''
    const bytes = resources.getRawFileContentSync(asset)
    const text = new util.TextDecoder('utf-8', { ignoreBOM: true }).decodeToString(bytes)
    // fromHtml treats a single LF as whitespace and adjacent LF as paragraph breaks.
    this.body = text.replace(/\r\n?/g, '\n').replace(/\n\n/g, '\u0000')
      .replace(/\n/g, ' ').replace(/\u0000/g, '\n\n')
  }
}
