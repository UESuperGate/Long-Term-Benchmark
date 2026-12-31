export function formatSubscriberSince(isoLocal: string): string {
  if (isoLocal.length === 0) {
    return '';
  }
  const subscribed = new Date(isoLocal);
  if (Number.isNaN(subscribed.getTime())) {
    return isoLocal;
  }
  const now = new Date();
  const startToday = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const startSub = new Date(subscribed.getFullYear(), subscribed.getMonth(), subscribed.getDate());
  const dayMs = 24 * 60 * 60 * 1000;
  const days = Math.floor((startToday.getTime() - startSub.getTime()) / dayMs);
  if (days < 1) {
    return 'today';
  }
  let years = now.getFullYear() - subscribed.getFullYear();
  let remainderDays = days;
  if (years >= 1) {
    const anniversary = new Date(subscribed);
    anniversary.setFullYear(now.getFullYear());
    if (anniversary > now) {
      years--;
    }
    if (years >= 1) {
      remainderDays = Math.floor((now.getTime() - subscribed.getTime()) / dayMs) % 365;
      if (remainderDays > 0) {
        return `${years} year${years === 1 ? '' : 's'}, ${remainderDays} day${remainderDays === 1 ? '' : 's'}`;
      }
      return `${years} year${years === 1 ? '' : 's'}`;
    }
  }
  return `${days} day${days === 1 ? '' : 's'}`;
}