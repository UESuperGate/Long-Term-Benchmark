export interface TlVerifyResult {
  valid: boolean;
  constructorId: number;
  payloadLength: number;
}

export interface AudioResampleResult {
  valid: boolean;
  outputFrames: number;
}

export interface CodeSpanBoundsResult {
  offset: number;
  length: number;
}

export const tlSerializePacket: (constructorId: number, payload: string) => Uint8Array;
export const tlVerifyPacket: (packet: Uint8Array) => TlVerifyResult;
export const resampleAudioPcm: (inFrames: number, inRate: number, outRate: number, speed: number) => AudioResampleResult;
export const computeCodeSpanBounds: (textLen: number, offset: number, length: number) => CodeSpanBoundsResult;
