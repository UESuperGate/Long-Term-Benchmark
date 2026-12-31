import { decodeBasicHtmlEntities } from '../../posts/repository/TaxonomyRepository';

/** Strip tags but keep line breaks — HtmlCompat legacy subset for plugin sections. */
export function pluginHtmlToPlain(html: string): string {
  if (html.length === 0) {
    return '';
  }
  let text = html.replace(/<br\s*\/?>/gi, '\n');
  text = text.replace(/<\/p>/gi, '\n\n');
  text = text.replace(/<li>/gi, '• ');
  text = text.replace(/<\/li>/gi, '\n');
  text = text.replace(/<[^>]+>/g, '');
  text = decodeBasicHtmlEntities(text);
  return text.trim();
}