export function formatConversationUpdatedLabel(isoOrMillis: string | number): string {
  let millis = 0;
  if (typeof isoOrMillis === 'number') {
    millis = isoOrMillis;
  } else if (isoOrMillis.length > 0) {
    const parsed = Date.parse(isoOrMillis);
    millis = Number.isNaN(parsed) ? 0 : parsed;
  }
  if (millis <= 0) {
    return '';
  }
  const deltaSec = Math.max(0, Math.floor((Date.now() - millis) / 1000));
  if (deltaSec < 60) {
    return `${deltaSec}s`;
  }
  if (deltaSec < 3600) {
    return `${Math.floor(deltaSec / 60)}m`;
  }
  if (deltaSec < 86400) {
    return `${Math.floor(deltaSec / 3600)}h`;
  }
  return `${Math.floor(deltaSec / 86400)}d`;
}