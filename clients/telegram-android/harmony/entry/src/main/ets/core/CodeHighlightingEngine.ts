export interface CodeSpan {
  offset: number;
  length: number;
  tokenKind: string;
}

export class CodeHighlightingEngine {
  highlight(language: string, code: string): string {
    const lang = language.trim().length > 0 ? language.trim() : 'plain';
    return `[${lang}]${code}`;
  }

  clampEntitySpans(textLength: number, offset: number, length: number): CodeSpan {
    const safeOffset = Math.max(0, Math.min(textLength, offset));
    const safeLen = Math.max(0, Math.min(textLength - safeOffset, length));
    return { offset: safeOffset, length: safeLen, tokenKind: 'code' };
  }
}
