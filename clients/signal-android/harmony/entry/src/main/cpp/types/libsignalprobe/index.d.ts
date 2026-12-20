export interface PreKeyInfo {
  id: number;
  publicKey: Uint8Array;
}
export interface SignedPreKeyInfo extends PreKeyInfo {
  signature: Uint8Array;
}
export interface OutgoingSessionBundle {
  localDestination?: string;
  localDeviceId?: number;
  destination: string;
  deviceId: number;
  localRegistrationId: number;
  remoteRegistrationId: number;
  remoteIdentity: Uint8Array;
  signedKeyId: number;
  signedKey: Uint8Array;
  signedSignature: Uint8Array;
  kyberKeyId: number;
  kyberKey: Uint8Array;
  kyberSignature: Uint8Array;
  oneTimeKeyId?: number;
  oneTimeKey?: Uint8Array;
}
export interface OutgoingSessionState {
  localDestination?: string;
  localDeviceId?: number;
  destination: string;
  deviceId: number;
  localRegistrationId: number;
  remoteIdentity: Uint8Array;
  record: Uint8Array;
}
export interface EncryptedSessionMessage {
  type: number;
  ciphertext: Uint8Array;
  record: Uint8Array;
}
export interface IncomingSessionState {
  localDestination?: string;
  localDeviceId?: number;
  destination: string;
  deviceId: number;
  localRegistrationId: number;
  type: number;
  record?: Uint8Array;
  remoteIdentity?: Uint8Array;
  ecBatch?: Uint8Array;
  kyberBatch?: Uint8Array;
  signedKey?: Uint8Array;
  lastResortKey?: Uint8Array;
  usedEc: number[];
  usedKyber: number[];
  usedLastResort?: string[];
}
export interface DecryptedSessionMessage {
  record: Uint8Array;
  remoteIdentity: Uint8Array;
  plaintext: Uint8Array;
  consumedEc: number;
  consumedKyber: number;
  consumedLastResort?: string;
}
declare const signalProbe: {
  senderCertificateExpiration(certificate: Uint8Array): number;
  messageBackupFlushInterval(position: number, estimatedTotal: number | null): number;
  messageBackupPaddingSize(largestChatBlock: number, compressedBytes: number): number;
  probe(): Promise<string>;
  generateIdentity(): Uint8Array;
  identityPublicKey(identity: Uint8Array): Uint8Array;
  generateSignedPreKey(identity: Uint8Array, id: number): Uint8Array;
  signedPreKeyInfo(identity: Uint8Array, record: Uint8Array): SignedPreKeyInfo;
  generateKyberPreKey(identity: Uint8Array, id: number): Uint8Array;
  kyberPreKeyInfo(identity: Uint8Array, record: Uint8Array): SignedPreKeyInfo;
  generateOneTimePreKey(id: number): Uint8Array;
  oneTimePreKeyInfo(record: Uint8Array): PreKeyInfo;
  verifyRemotePreKey(identity: Uint8Array, publicKey: Uint8Array, signature: Uint8Array): boolean;
  establishOutgoingSession(identity: Uint8Array, bundle: OutgoingSessionBundle): Uint8Array;
  encryptOutgoingMessage(identity: Uint8Array, session: OutgoingSessionState, plaintext: Uint8Array): EncryptedSessionMessage;
  decryptIncomingMessage(identity: Uint8Array, session: IncomingSessionState, ciphertext: Uint8Array): DecryptedSessionMessage;
  sessionRegistrationId(record: Uint8Array): number;
  deriveMessageBackupKeys(backupKey: Uint8Array, aci: Uint8Array, forwardSecrecyToken?: Uint8Array | null): {
    backupId: Uint8Array; aesKey: Uint8Array; hmacKey: Uint8Array;
  };
  deriveProfileAccessKey(profileKey: Uint8Array): Uint8Array;
  deriveProfileKeyMetadata(profileKey: Uint8Array, aci: Uint8Array): {
    version: string; commitment: Uint8Array; accessKey: Uint8Array;
  };
  validateMessageBackup(fd: number, backupKey: Uint8Array, aci: Uint8Array, purpose: 0 | 1,
    forwardSecrecyToken?: Uint8Array | null): Promise<boolean>;
  decodeAudioWaveform(fd: number, offset: number, length: number, generatorVersion?: number): Promise<string>;
};
export default signalProbe;
