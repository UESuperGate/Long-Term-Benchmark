import { ImagePreviewDetail, ImagePreviewSummary } from '../model/ImagePreviewDialog/ImagePreviewSummary'
import { i18n } from '@kit.LocalizationKit'

export type ImagePreviewState = 'loading' | 'success' | 'error'

@ObservedV2
export class ImagePreviewDialogViewModel {
  @Trace state: ImagePreviewState = 'loading'
  @Trace summary: ImagePreviewSummary = { title: '', displayTitle: '', lang: '' }
  @Trace error: string = ''

  initialize(summary: ImagePreviewSummary): void {
    this.summary = summary
    // TODO(data-layer): fetch getImageInfo from Commons, fall back to the source wiki, then fetch image tags.
    this.state = summary.thumbnailUrl ? 'success' : 'error'
  }

  title(): string {
    return this.summary.displayTitle.replace(/<[^>]*>/g, '').replace(/^[^:]+:/, '')
  }

  detailRows(action?: string): ImagePreviewDetail[] {
    const summary = this.summary
    const rows: ImagePreviewDetail[] = []
    const caption = summary.pageDescription || summary.description || ''
    if (caption.length > 0) {
      const addCaption = (action === 'ADD_CAPTION' || action === undefined) && !summary.pageDescription
      rows.push({ kind: 'caption', title: addCaption ? $r('app.string.description_edit_add_caption_label') :
        $r('app.string.suggested_edits_image_preview_dialog_caption_in_language_title',
          summary.localizedLanguageName ||
            i18n.System.getDisplayLanguage(summary.lang, i18n.System.getSystemLanguage(), true) || summary.lang),
        text: caption })
    }
    if (summary.imageTags) rows.push({ kind: 'tags', title: $r('app.string.suggested_edits_image_tags'), text: summary.imageTags })
    if (summary.artist) rows.push({ kind: 'author', title: $r('app.string.suggested_edits_image_caption_summary_title_author'), text: summary.artist })
    if (summary.dateTime) rows.push({ kind: 'date', title: $r('app.string.suggested_edits_image_preview_dialog_date'), text: summary.dateTime })
    if (summary.credit) rows.push({ kind: 'source', title: $r('app.string.suggested_edits_image_caption_summary_title_source'), text: summary.credit })
    if (summary.licenseName) rows.push({ kind: 'license', title: $r('app.string.suggested_edits_image_preview_dialog_licensing'),
      text: summary.licenseName, url: summary.licenseUrl })
    if (summary.filePageUrl) rows.push({ kind: 'moreInfo', title: $r('app.string.suggested_edits_image_preview_dialog_more_info'),
      text: '', url: summary.filePageUrl, noDivider: true })
    return rows
  }
}
