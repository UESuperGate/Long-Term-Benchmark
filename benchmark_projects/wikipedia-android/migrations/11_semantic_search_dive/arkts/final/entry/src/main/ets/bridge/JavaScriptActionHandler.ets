export class JavaScriptActionHandler {
  static prepareToScrollTo(anchor: string | null, highlight: boolean): string {
    const section = anchor !== null ? JSON.stringify(anchor) : 'null';
    return `pcs.c1.Scroll.prepareToScrollTo(${section}, ${highlight})`;
  }

  static jumpToHighlightOrSection(headingId: string | null, highlightText: string | null, scroll: boolean = true): string {
    const highlight = highlightText !== null ? JSON.stringify(highlightText) : 'null';
    const section = headingId !== null ? JSON.stringify(headingId) : 'null';
    return `pcs.c1.Highlight.jumpToHighlightOrSection(${highlight}, ${section}, { scroll: ${scroll} })`;
  }

  static clearHighlight(): string {
    return 'pcs.c1.Highlight.clearHighlight()';
  }
}
