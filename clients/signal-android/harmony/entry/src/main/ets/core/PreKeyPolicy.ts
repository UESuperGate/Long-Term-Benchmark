export function validLastResortUse(value: string, exclusiveLimit: number): boolean {
  if (typeof value !== 'string' || !/^\d{1,10}:\d{1,10}:05[0-9a-f]{64}$/.test(value)) return false;
  const parts = value.split(':');
  return parts.slice(0, 2).every((part: string) => {
    const id = Number(part);
    return Number.isSafeInteger(id) && id >= 0 && id < exclusiveLimit;
  });
}
