export interface PendingChangeNumberMetadata {
  previousE164: string;
  newE164: string;
  previousPni: string;
  newPni: string;
}

export function parsePendingChangeNumberMetadata(json: string): PendingChangeNumberMetadata | undefined {
  if (json.length === 0) {
    return undefined;
  }
  try {
    const raw = JSON.parse(json) as PendingChangeNumberMetadata;
    if (raw.newE164 === undefined || raw.newE164 === '') {
      return undefined;
    }
    return raw;
  } catch (_err) {
    return undefined;
  }
}

export function serializePendingChangeNumberMetadata(metadata: PendingChangeNumberMetadata): string {
  return JSON.stringify(metadata);
}