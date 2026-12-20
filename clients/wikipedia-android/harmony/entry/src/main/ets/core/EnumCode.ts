// Ported from org.wikipedia.model.{EnumCode, EnumCodeMap}
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface EnumCode {
  code(): number;
}

export class EnumCodeMap<T extends EnumCode> {
  private readonly map: Map<number, T> = new Map<number, T>();
  private readonly list: T[] = [];

  constructor(entries: T[]) {
    for (const entry of entries) {
      const code = entry.code();
      if (!this.map.has(code)) {
        this.map.set(code, entry);
        this.list.push(entry);
      }
    }
  }

  get(code: number): T {
    const found = this.map.get(code);
    if (found === undefined) {
      throw new Error('EnumCodeMap missing code: ' + String(code));
    }
    return found;
  }

  getOrDefault(code: number, fallback: T): T {
    const found = this.map.get(code);
    return found !== undefined ? found : fallback;
  }

  size(): number {
    return this.list.length;
  }

  values(): T[] {
    return this.list.slice();
  }
}
