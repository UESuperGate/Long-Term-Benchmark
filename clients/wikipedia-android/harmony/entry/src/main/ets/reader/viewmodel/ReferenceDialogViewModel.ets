import { PageReference } from '../model/ReferenceDialog/ReferenceModels'

@ObservedV2
export class ReferenceDialogViewModel {
  @Trace references: PageReference[] = []
  @Trace selectedIndex: number = 0

  initialize(references: PageReference[], selectedIndex: number): void {
    this.references = [...references]
    this.selectedIndex = Math.max(0, Math.min(selectedIndex, references.length - 1))
  }

  select(index: number): void {
    if (index >= 0 && index < this.references.length) {
      this.selectedIndex = index
    }
  }

  private base26(value: number): string {
    let num = value
    let text = ''
    while (--num >= 0) {
      text = String.fromCharCode(65 + num % 26) + text
      num = Math.floor(num / 26)
    }
    return text
  }

  idText(reference: PageReference): string {
    let text = reference.text
    if (text.includes('alpha ')) {
      const number = text.match(/(\d+)\]?$/)
      if (number) {
        const converted = this.base26(Number(number[1]))
        text = text.includes('lower') ? converted.toLowerCase() : converted
      }
    }
    return text.replace(/[\[\]]/g, '') + '.'
  }

  displayHtml(reference: PageReference): string {
    const html = reference.html.replace(/<style.*?<\/style>/g, '')
      .replace(/<cite.*?>/g, '').replace(/<\/cite>/g, '')
    if (html.replace(/<[^>]*>/g, '').trim().length > 0) {
      return html
    }
    let links = ''
    const href = /<a\s[^>]*href=["']([^"']+)["'][^>]*>/gi
    let match: RegExpExecArray | null
    let count = 0
    while ((match = href.exec(reference.html)) !== null) {
      count += 1
      links += `<a href="${match[1]}">[${count}]</a>`
    }
    return links
  }

  externalLinkOnly(reference: PageReference): boolean {
    const clean = reference.html.replace(/<style.*?<\/style>/g, '')
      .replace(/<cite.*?>/g, '').replace(/<\/cite>/g, '')
    return clean.replace(/<[^>]*>/g, '').trim().length === 0 && /<a\s[^>]*href=/i.test(reference.html)
  }
}
