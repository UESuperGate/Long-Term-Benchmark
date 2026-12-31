/** Auto-submit HTML form for wp-login POST flows in WebView. */
export function buildAutoPostHtml(actionUrl: string, fields: Record<string, string>): string {
  const inputs: string[] = [];
  const names = Object.keys(fields);
  for (let i = 0; i < names.length; i++) {
    const name = names[i];
    const value = fields[name].replace(/&/g, '&amp;').replace(/"/g, '&quot;');
    inputs.push(`<input type="hidden" name="${name}" value="${value}"/>`);
  }
  return `<html><body onload="document.forms[0].submit()"><form method="POST" action="${actionUrl}">${inputs.join('')}</form></body></html>`;
}