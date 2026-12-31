/** JetpackConnectionSource.kt — stats / notifications only. */
export type JetpackConnectionSource = 'stats' | 'notifications' | '';

export function parseJetpackConnectionSource(raw: string): JetpackConnectionSource {
  if (raw === 'stats') return 'stats';
  if (raw === 'notifications') return 'notifications';
  return '';
}

export function jetpackMobileRedirectUri(source: JetpackConnectionSource): string {
  const suffix = source.length > 0 ? `?source=${source}` : '';
  return `wordpress://jetpack-connection${suffix}`;
}

export function buildJetpackConnectUrl(siteUrl: string, source: JetpackConnectionSource): string {
  const redirect = encodeURIComponent(jetpackMobileRedirectUri(source));
  const site = encodeURIComponent(siteUrl);
  return `https://wordpress.com/jetpack/connect?url=${site}&mobile_redirect=${redirect}`;
}