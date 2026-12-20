// Ported from org.thoughtcrime.securesms.{net, transport, service, jobs, jobmanager, proxy, ratelimit, s3, push, messageprocessingalarm} + libsignal-service
// Source boundary: Signal Android v7.40.2 (556bcda58ae6).

export interface SignalProxyConfig {
  enabled: boolean;
  host: string;
  port: number;
}

export function parseSignalProxyUrl(raw: string): SignalProxyConfig | null {
  const clean = raw.trim();
  const match = /^(?:https?:\/\/signal\.tube\/#|https?:\/\/)([a-zA-Z0-9.-]+)(?::(\d+))?/.exec(clean);
  if (!match) {
    return null;
  }
  const port = match[2] ? Number(match[2]) : 443;
  if (!Number.isInteger(port) || port <= 0 || port > 65535) {
    return null;
  }
  return { enabled: true, host: match[1].toLowerCase(), port };
}

export interface SignalJobSpec {
  id: string;
  queueKey: string;
  requiresNetwork: boolean;
  attempts: number;
  maxAttempts: number;
  nextRunAtMs: number;
}

export class JobManagerCoordinator {
  private jobs: SignalJobSpec[] = [];

  enqueue(job: SignalJobSpec): void {
    this.jobs.push({
      id: job.id,
      queueKey: job.queueKey,
      requiresNetwork: job.requiresNetwork,
      attempts: job.attempts,
      maxAttempts: job.maxAttempts,
      nextRunAtMs: job.nextRunAtMs,
    });
  }

  runnableJobs(hasNetwork: boolean, nowMs: number): SignalJobSpec[] {
    return this.jobs.filter((j: SignalJobSpec) =>
      (!j.requiresNetwork || hasNetwork) && j.attempts < j.maxAttempts && j.nextRunAtMs <= nowMs
    );
  }

  complete(id: string): void {
    this.jobs = this.jobs.filter((j: SignalJobSpec) => j.id !== id);
  }
}

export function rateLimitRetryDelayMs(retryAfterSeconds: number, attempt: number): number {
  if (Number.isFinite(retryAfterSeconds) && retryAfterSeconds > 0) {
    return Math.min(300_000, Math.round(retryAfterSeconds * 1000));
  }
  return Math.min(120_000, 1000 * Math.pow(2, Math.max(0, Math.min(6, attempt))));
}

export function shouldScheduleBackgroundMessageFetch(payloadType: string): boolean {
  const clean = payloadType.trim().toLowerCase();
  return clean === 'notification' || clean === 'message' || clean === 'challenge';
}
