/** Approximate Avatars.getTextSizeForLength — binary search font size to fit bounds. */
export function textSizeForLength(text: string, maxWidth: number, maxHeight: number): number {
  if (text.length === 0) {
    return maxHeight * 0.45;
  }
  let low = 8;
  let high = Math.floor(maxHeight * 0.9);
  let best = low;
  while (low <= high) {
    const mid = Math.floor((low + high) / 2);
    const width = estimateTextWidth(text, mid);
    const height = mid * 1.1;
    if (width <= maxWidth * 0.8 && height <= maxHeight * 0.45) {
      best = mid;
      low = mid + 1;
    } else {
      high = mid - 1;
    }
  }
  return best;
}

function estimateTextWidth(text: string, fontSize: number): number {
  return Array.from(text).length * fontSize * 0.62;
}