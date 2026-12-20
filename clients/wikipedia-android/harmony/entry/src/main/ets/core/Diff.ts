import { DiffItem, DiffSegment } from './WikiModel';

// Core REST offsets are UTF-8 bytes. ArkUI strings use UTF-16, so slicing
// directly at the API offsets would corrupt CJK and supplementary characters.
export function diffSegments(item: DiffItem): DiffSegment[] {
  const segments: DiffSegment[] = []; let byte = 0;
  const base = [1, 5].includes(item.type) ? 'add' : [2, 4].includes(item.type) ? 'remove' : 'context';
  for (let index = 0; index < item.text.length;) {
    const point = item.text.codePointAt(index) || 0; const width = point > 0xffff ? 2 : 1;
    let kind = base;
    (item.highlightRanges || []).forEach((range) => { if (byte >= range.start && byte < range.start + range.length) kind = range.type === 0 ? 'add' : 'remove'; });
    const text = item.text.slice(index, index + width);
    if (segments.length && segments[segments.length - 1].kind === kind) segments[segments.length - 1].text += text;
    else segments.push({ text, kind });
    byte += point < 0x80 ? 1 : point < 0x800 ? 2 : point < 0x10000 ? 3 : 4; index += width;
  }
  return segments.length ? segments : [{text:'\n',kind:base}];
}
