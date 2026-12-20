// Ported from org.wikipedia.analytics.testkitchen.*
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface StreamCurationConfig {
  streamName: string;
  sampleRate: number;
  allowAnon: boolean;
  allowedDomains?: string[];
}

export interface TestKitchenInteractionData {
  action: string;
  actionSubtype?: string;
  actionSource?: string;
  actionContext?: string;
  elementId?: string;
  funnelEntryToken?: string;
}

export interface TestKitchenPageData {
  id: number;
  title: string;
  namespaceId: number;
  wikidataItemId?: string;
  language?: string;
}

export interface TestKitchenEvent {
  streamName: string;
  domain: string;
  isAnon: boolean;
  interactionData: TestKitchenInteractionData | null;
  pageData: TestKitchenPageData | null;
  dt: string;
}

export class TestKitchenAdapter {
  private configs: Map<string, StreamCurationConfig> = new Map<string, StreamCurationConfig>();
  private queue: TestKitchenEvent[] = [];
  private sampleBucket: number = 0.25;
  private isAnon: boolean = true;
  private readonly domain: string;
  private readonly now: () => number;

  constructor(domain: string = 'en.wikipedia.org', now: () => number = () => Date.now()) {
    this.domain = domain;
    this.now = now;
  }

  setSampleBucket(bucket: number): void {
    this.sampleBucket = Math.max(0, Math.min(1, bucket));
  }

  setAnon(anon: boolean): void {
    this.isAnon = anon;
  }

  registerStreamConfig(config: StreamCurationConfig): void {
    this.configs.set(config.streamName, config);
  }

  isStreamInSample(streamName: string): boolean {
    const cfg = this.configs.get(streamName);
    if (!cfg) {
      return false;
    }
    if (cfg.sampleRate <= 0) {
      return false;
    }
    if (!cfg.allowAnon && this.isAnon) {
      return false;
    }
    if (cfg.allowedDomains && cfg.allowedDomains.length > 0 && !cfg.allowedDomains.includes(this.domain)) {
      return false;
    }
    return this.sampleBucket < cfg.sampleRate;
  }

  passesCuration(streamName: string, pageData: TestKitchenPageData | null): boolean {
    const cfg = this.configs.get(streamName);
    if (!cfg) {
      return false;
    }
    if (pageData && pageData.namespaceId < 0) {
      return false;
    }
    return true;
  }

  submitInteraction(
    streamName: string,
    interactionData: TestKitchenInteractionData | null = null,
    pageData: TestKitchenPageData | null = null
  ): boolean {
    if (!this.isStreamInSample(streamName) || !this.passesCuration(streamName, pageData)) {
      return false;
    }
    const event: TestKitchenEvent = {
      streamName,
      domain: this.domain,
      isAnon: this.isAnon,
      interactionData,
      pageData,
      dt: new Date(this.now()).toISOString(),
    };
    this.queue.push(event);
    return true;
  }

  queuedEvents(): TestKitchenEvent[] {
    return this.queue.slice();
  }

  drain(): TestKitchenEvent[] {
    const out = this.queue.slice();
    this.queue.length = 0;
    return out;
  }
}
