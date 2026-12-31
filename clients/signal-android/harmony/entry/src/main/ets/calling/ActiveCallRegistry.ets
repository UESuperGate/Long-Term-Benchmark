export interface ActiveCallData {
  recipientId: string;
  isVideo: boolean;
}

export class ActiveCallRegistry {
  private active: ActiveCallData | undefined;

  isCallActive(): boolean {
    return this.active !== undefined;
  }

  getActiveCall(): ActiveCallData | undefined {
    return this.active;
  }

  setActiveCall(call: ActiveCallData | undefined): void {
    this.active = call;
  }
}