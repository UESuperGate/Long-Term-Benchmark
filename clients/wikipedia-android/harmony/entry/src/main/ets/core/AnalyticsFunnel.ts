// Ported from org.wikipedia.analytics.eventplatform.* / AnalyticsFunnel
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface FunnelEventRecord {
  stream: string;
  schema: string;
  action: string;
  source: string;
  sessionId: string;
  timestampMs: number;
  metadata: Record<string, string>;
}

export class AnalyticsFunnel {
  private enabled: boolean;
  private sessionId: string;
  private readonly queue: FunnelEventRecord[] = [];
  private readonly now: () => number;

  constructor(enabled: boolean = true, sessionId: string = '', now: () => number = () => Date.now()) {
    this.enabled = enabled;
    this.now = now;
    this.sessionId = sessionId || ('sess-' + String(now()));
  }

  setEnabled(enabled: boolean): void {
    this.enabled = enabled;
  }

  isEnabled(): boolean {
    return this.enabled;
  }

  resetSession(newSessionId: string): void {
    this.sessionId = newSessionId;
  }

  record(
    stream: string,
    schema: string,
    action: string,
    source: string = '',
    metadata: Record<string, string> = {}
  ): FunnelEventRecord | null {
    if (!this.enabled) {
      return null;
    }
    const copyMeta: Record<string, string> = {};
    Object.keys(metadata).forEach((k: string) => {
      copyMeta[k] = metadata[k];
    });
    const entry: FunnelEventRecord = {
      stream,
      schema,
      action,
      source,
      sessionId: this.sessionId,
      timestampMs: this.now(),
      metadata: copyMeta,
    };
    this.queue.push(entry);
    return entry;
  }

  pending(): FunnelEventRecord[] {
    return this.queue.slice();
  }

  flush(): FunnelEventRecord[] {
    const drained = this.queue.slice();
    this.queue.length = 0;
    return drained;
  }
}
