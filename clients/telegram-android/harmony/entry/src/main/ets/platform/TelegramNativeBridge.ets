import {
  tlSerializePacket,
  tlVerifyPacket,
  resampleAudioPcm,
  computeCodeSpanBounds,
  TlVerifyResult,
  AudioResampleResult,
  CodeSpanBoundsResult,
} from 'libtelegram_native.so';

export interface NativeSelfCheckResult {
  passed: boolean;
  summary: string;
}

export class TelegramNativeBridge {
  static runSelfCheck(): NativeSelfCheckResult {
    try {
      const pkt: Uint8Array = tlSerializePacket(0x79b26a24, '{"storyId":9}');
      const verified: TlVerifyResult = tlVerifyPacket(pkt);
      const dsp: AudioResampleResult = resampleAudioPcm(48000, 48000, 44100, 1.5);
      const span: CodeSpanBoundsResult = computeCodeSpanBounds(5, 2, 100);
      const ok: boolean = verified.valid && verified.constructorId === 0x79b26a24 && dsp.valid && dsp.outputFrames === 29400 && span.offset === 2 && span.length === 3;
      return {
        passed: ok,
        summary: ok
          ? `NAPI libtelegram_native.so OK (cid=0x${verified.constructorId.toString(16)}, dsp=${dsp.outputFrames})`
          : 'NAPI libtelegram_native.so verification failed',
      };
    } catch (_err) {
      return {
        passed: false,
        summary: 'NAPI libtelegram_native.so unavailable',
      };
    }
  }
}
