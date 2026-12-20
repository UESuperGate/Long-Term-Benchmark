import native from 'libsignalprobe.so';

export interface SignalProbeStatus {
  ok: boolean;
  summary: string;
  detail: string;
}

export class SignalProbe {
  async run(): Promise<SignalProbeStatus> {
    try {
      const text: string = await native.probe();
      return {
        ok: text.indexOf('PASS') === 0,
        summary: text.indexOf('PASS') === 0 ? 'libsignal FFI probe PASS' : 'libsignal FFI probe FAIL',
        detail: text
      };
    } catch (error) {
      const message: string = error instanceof Error ? error.message : `${error}`;
      return {
        ok: false,
        summary: 'libsignal FFI probe unavailable',
        detail: message
      };
    }
  }
}
