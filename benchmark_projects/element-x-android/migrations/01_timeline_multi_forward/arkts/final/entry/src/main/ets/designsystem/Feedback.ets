/*
 * ArkTS port of libraries/designsystem SnackbarDispatcher and the AsyncIndicator host
 * (Element X Android v26.09.4), reduced to their message contracts.
 */

/** A transient message shown at the bottom of the screen. [messageKey] is the CommonStrings key. */
export class SnackbarMessage {
  messageKey: string;

  constructor(messageKey: string) {
    this.messageKey = messageKey;
  }
}

export interface SnackbarDispatcher {
  post(message: SnackbarMessage): void;
}

/** A short-lived banner at the top of the screen. [textKey] is the CommonStrings/CommonPlurals key. */
export class AsyncIndicator {
  textKey: string;
  quantity: number | null;

  constructor(textKey: string, quantity: number | null = null) {
    this.textKey = textKey;
    this.quantity = quantity;
  }
}

export interface AsyncIndicatorState {
  enqueue(indicator: AsyncIndicator): void;
}
