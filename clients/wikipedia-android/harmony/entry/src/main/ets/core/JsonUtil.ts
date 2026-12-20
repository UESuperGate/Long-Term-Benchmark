// Ported from org.wikipedia.json.{JsonUtil, DateSerializer, LocalDateTimeSerializer, LocationSerializer, UriSerializer}
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface GeoLocationRecord {
  lat: number;
  lon: number;
  provider?: string;
}

export function encodeJson<T>(value: T): string {
  return JSON.stringify(value);
}

export function decodeJson<T>(raw: string | null | undefined): T | null {
  if (!raw) {
    return null;
  }
  const trimmed = raw.trim();
  if (!trimmed) {
    return null;
  }
  try {
    return JSON.parse(trimmed) as T;
  } catch (_err) {
    return null;
  }
}

export function serializeIsoDate(epochMillis: number): string {
  if (!Number.isFinite(epochMillis)) {
    throw new Error('Invalid timestamp');
  }
  return new Date(epochMillis).toISOString();
}

export function deserializeIsoDate(iso: string | null | undefined): number | null {
  if (!iso || !iso.trim()) {
    return null;
  }
  const parsed = Date.parse(iso.trim());
  return Number.isFinite(parsed) ? parsed : null;
}

function pad2(value: number): string {
  return value < 10 ? '0' + String(value) : String(value);
}

export function serializeLocalDateTime(epochMillis: number): string {
  if (!Number.isFinite(epochMillis)) {
    throw new Error('Invalid local date-time');
  }
  const d = new Date(epochMillis);
  return (
    String(d.getFullYear()) +
    '-' + pad2(d.getMonth() + 1) +
    '-' + pad2(d.getDate()) +
    'T' + pad2(d.getHours()) +
    ':' + pad2(d.getMinutes()) +
    ':' + pad2(d.getSeconds())
  );
}

export function deserializeLocalDateTime(text: string | null | undefined): number | null {
  if (!text || !text.trim()) {
    return null;
  }
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d+)?$/.exec(text.trim());
  if (!m) {
    return null;
  }
  const year = Number(m[1]);
  const month = Number(m[2]);
  const day = Number(m[3]);
  const hour = Number(m[4]);
  const minute = Number(m[5]);
  const second = Number(m[6]);
  const dt = new Date(year, month - 1, day, hour, minute, second, 0);
  if (
    dt.getFullYear() !== year ||
    dt.getMonth() !== month - 1 ||
    dt.getDate() !== day ||
    dt.getHours() !== hour ||
    dt.getMinutes() !== minute ||
    dt.getSeconds() !== second
  ) {
    return null;
  }
  return dt.getTime();
}

export function serializeLocation(location: GeoLocationRecord): string {
  return encodeJson(location);
}

export function deserializeLocation(raw: string | null | undefined): GeoLocationRecord | null {
  const parsed = decodeJson<GeoLocationRecord>(raw);
  if (!parsed || typeof parsed.lat !== 'number' || typeof parsed.lon !== 'number') {
    return null;
  }
  if (!Number.isFinite(parsed.lat) || !Number.isFinite(parsed.lon)) {
    return null;
  }
  const record: GeoLocationRecord = { lat: parsed.lat, lon: parsed.lon };
  if (typeof parsed.provider === 'string' && parsed.provider.length > 0) {
    record.provider = parsed.provider;
  }
  return record;
}

export function serializeUri(uri: string): string {
  return uri.trim();
}

export function deserializeUri(raw: string | null | undefined): string | null {
  if (!raw) {
    return null;
  }
  const trimmed = raw.trim();
  if (!trimmed || !/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(trimmed)) {
    return null;
  }
  return trimmed;
}
