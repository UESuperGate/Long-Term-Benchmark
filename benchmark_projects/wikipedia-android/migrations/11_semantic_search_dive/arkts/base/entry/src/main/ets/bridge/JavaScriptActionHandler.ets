export class JavaScriptActionHandler {
  static prepareToScrollTo(anchor: string | null, highlight: boolean): string {
    const section = anchor !== null ? JSON.stringify(anchor) : 'null';
    return `pcs.c1.Scroll.prepareToScrollTo(${section}, ${highlight})`;
  }
}
