import { Want } from '@kit.AbilityKit';

export interface ParsedShareIntent {
  action: string;
  mimeType: string;
  text?: string;
  subject?: string;
  streamUris: string[];
}

type ShareListener = (want: Want) => void;

/** In-process holder for system share wants (EntryAbility onCreate/onNewWant wires via orchestrator). */
export class ShareIntentSession {
  private static pendingWant: Want | undefined = undefined;
  private static listeners: ShareListener[] = [];

  static setWant(want: Want): void {
    ShareIntentSession.pendingWant = want;
    ShareIntentSession.listeners.forEach((listener: ShareListener) => listener(want));
  }

  static getWant(): Want | undefined {
    return ShareIntentSession.pendingWant;
  }

  static subscribe(listener: ShareListener): void {
    ShareIntentSession.listeners.push(listener);
  }

  static unsubscribe(listener: ShareListener): void {
    ShareIntentSession.listeners = ShareIntentSession.listeners.filter((item: ShareListener) => item !== listener);
  }

  static parseWant(want: Want): ParsedShareIntent | undefined {
    const action = want.action ?? '';
    if (action !== 'ohos.want.action.sendData' && action !== 'ohos.want.action.sendDataMultiple') {
      return undefined;
    }
    const mimeType = want.type ?? 'text/plain';
    const parameters = want.parameters ?? {};
    const text = parameters['ohos.extra.param.TEXT_CONTENT'] as string | undefined ??
      parameters['ability.params.text'] as string | undefined;
    const subject = parameters['ability.params.subject'] as string | undefined;
    let streamUris: string[] = [];
    const single = parameters['ability.params.stream'] as string | undefined;
    if (single !== undefined && single.length > 0) {
      streamUris = [single];
    }
    const multiple = parameters['ability.params.streams'] as string[] | undefined;
    if (multiple !== undefined && multiple.length > 0) {
      streamUris = multiple;
    }
    return { action, mimeType, text, subject, streamUris };
  }
}