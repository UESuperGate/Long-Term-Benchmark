export function logHtmlToDisplay(html: string): string {
  return html.replace(/<br\s*\/?>/gi, '\n').replace(/<\/?strong>/gi, '').replace(/<[^>]+>/g, '');
}

export function isLogHeaderLine(html: string): boolean {
  return html.startsWith('<strong>');
}