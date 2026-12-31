import { AppDependencies } from '../account/AppDependencies';
import { SignalDatabase } from '../persistence/SignalDatabase';

export type CallPhase = 'preJoin' | 'incoming' | 'outgoing' | 'connected' | 'ended';

export interface CallSessionParams {
  recipientId?: string;
  recipientName?: string;
  videoCall?: boolean;
  isGroupCall?: boolean;
  isCallLink?: boolean;
  ringGroup?: boolean;
}

export type CallSessionListener = () => void;

export class CallSessionController {
  private static phase: CallPhase = 'preJoin';
  private static recipientId: string = '';
  private static recipientName: string = '';
  private static videoCall: boolean = false;
  private static isGroupCall: boolean = false;
  private static isCallLink: boolean = false;
  private static ringGroup: boolean = false;
  private static cameraEnabled: boolean = false;
  private static microphoneEnabled: boolean = true;
  private static speakerEnabled: boolean = false;
  private static callStatus: string = '';
  private static listeners: CallSessionListener[] = [];

  static subscribe(listener: CallSessionListener): void {
    CallSessionController.listeners.push(listener);
  }

  static unsubscribe(listener: CallSessionListener): void {
    CallSessionController.listeners = CallSessionController.listeners.filter((l) => l !== listener);
  }

  private static notify(): void {
    for (const listener of CallSessionController.listeners) {
      listener();
    }
  }

  static async bindFromParams(params: CallSessionParams | undefined): Promise<void> {
    if (params?.recipientId) {
      CallSessionController.recipientId = params.recipientId;
      const nameFromDb = await SignalDatabase.get().recipients.getDisplayName(params.recipientId);
      CallSessionController.recipientName = params.recipientName ?? nameFromDb;
    } else {
      CallSessionController.recipientName = params?.recipientName ?? '';
    }
    CallSessionController.videoCall = params?.videoCall === true;
    CallSessionController.isGroupCall = params?.isGroupCall === true;
    CallSessionController.isCallLink = params?.isCallLink === true;
    CallSessionController.ringGroup = params?.ringGroup === true;
    CallSessionController.cameraEnabled = CallSessionController.videoCall;
    CallSessionController.phase = params?.recipientId ? 'preJoin' : 'incoming';
    CallSessionController.callStatus = '';
    CallSessionController.notify();
  }

  static snapshot(): Record<string, string | boolean | number | string[]> {
    return {
      phase: CallSessionController.phase,
      recipientId: CallSessionController.recipientId,
      recipientName: CallSessionController.recipientName,
      videoCall: CallSessionController.videoCall,
      isGroupCall: CallSessionController.isGroupCall,
      isCallLink: CallSessionController.isCallLink,
      ringGroup: CallSessionController.ringGroup,
      cameraEnabled: CallSessionController.cameraEnabled,
      microphoneEnabled: CallSessionController.microphoneEnabled,
      speakerEnabled: CallSessionController.speakerEnabled,
      callStatus: CallSessionController.callStatus,
    };
  }

  static startOutgoing(): void {
    const registry = AppDependencies.getActiveCallRegistry();
    if (CallSessionController.recipientId.length > 0) {
      registry.setActiveCall({
        recipientId: CallSessionController.recipientId,
        isVideo: CallSessionController.videoCall,
      });
    }
    CallSessionController.phase = 'outgoing';
    CallSessionController.callStatus = '';
    CallSessionController.notify();
  }

  static acceptIncoming(withVideo: boolean): void {
    CallSessionController.cameraEnabled = withVideo;
    CallSessionController.phase = 'connected';
    CallSessionController.callStatus = '';
    const registry = AppDependencies.getActiveCallRegistry();
    if (CallSessionController.recipientId.length > 0) {
      registry.setActiveCall({
        recipientId: CallSessionController.recipientId,
        isVideo: withVideo,
      });
    }
    CallSessionController.notify();
  }

  static rejectIncoming(): void {
    AppDependencies.getActiveCallRegistry().setActiveCall(undefined);
    CallSessionController.phase = 'ended';
    CallSessionController.notify();
  }

  static endCall(): void {
    AppDependencies.getActiveCallRegistry().setActiveCall(undefined);
    CallSessionController.phase = 'ended';
    CallSessionController.notify();
  }

  static toggleCamera(): void {
    CallSessionController.cameraEnabled = !CallSessionController.cameraEnabled;
    CallSessionController.notify();
  }

  static toggleMicrophone(): void {
    CallSessionController.microphoneEnabled = !CallSessionController.microphoneEnabled;
    CallSessionController.notify();
  }

  static toggleSpeaker(): void {
    CallSessionController.speakerEnabled = !CallSessionController.speakerEnabled;
    CallSessionController.notify();
  }
}