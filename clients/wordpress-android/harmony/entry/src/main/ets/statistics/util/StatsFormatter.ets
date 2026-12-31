const COMPACT_K: number = 10000;
const COMPACT_M: number = 1000000;

export function formatStatValue(value: number): string {
  if (Number.isInteger(value)) {
    return value.toLocaleString();
  }
  return value.toLocaleString(undefined, { maximumFractionDigits: 1 });
}

export function formatCompactStatValue(value: number): string {
  const abs = Math.abs(value);
  if (abs >= COMPACT_M) {
    return `${(value / COMPACT_M).toFixed(1)}M`;
  }
  if (abs >= COMPACT_K) {
    return `${(value / COMPACT_K).toFixed(1)}K`;
  }
  return formatStatValue(value);
}

/** Email opens/clicks: zero renders as "-". */
export function formatEmailStat(value: number): string {
  if (value === 0) {
    return '-';
  }
  return formatCompactStatValue(value);
}