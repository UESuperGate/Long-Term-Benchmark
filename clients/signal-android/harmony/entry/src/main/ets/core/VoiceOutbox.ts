export interface VoiceEnvelope {
  clientId: string;
  conversation: string;
  path: string;
  waveform: number[];
  durationMs: number;
  digest: string;
}
export interface VoiceMessage {
  envelope: VoiceEnvelope;
  status: 'pending' | 'failed' | 'sent';
}
export interface VoiceJournal {
  read(): VoiceMessage[];
  write(rows: VoiceMessage[]): void;
}
export interface VoiceTransport {
  deliver(note: VoiceEnvelope): Promise<string>;
}

// One queue across panels, including panels reopened during an outstanding send.
// The draft's random namespace doubles as the persistent client send ID.
export class VoiceOutbox {
  private static tail: Promise<void> = Promise.resolve();
  private journal: VoiceJournal;
  private transport: VoiceTransport;
  constructor(journal: VoiceJournal, transport: VoiceTransport) {
    this.journal = journal;
    this.transport = transport;
  }

  send(note: VoiceEnvelope): Promise<void> {
    const snapshot = JSON.parse(JSON.stringify(note)) as VoiceEnvelope;
    const work = VoiceOutbox.tail.then(() => this.commit(snapshot));
    VoiceOutbox.tail = work.catch(() => {});
    return work;
  }

  private async commit(note: VoiceEnvelope): Promise<void> {
    if (!note.clientId || !note.conversation || !note.path || !note.digest ||
      !Number.isSafeInteger(note.durationMs) || note.durationMs <= 0 || !note.waveform.length ||
      note.waveform.some((v: number) => !Number.isFinite(v) || v < 0 || v > 100)) {
      throw new Error('Incomplete voice recording');
    }
    const rows = this.journal.read();
    let row = rows.find((item: VoiceMessage) => item.envelope.clientId === note.clientId);
    if (row) {
      if (JSON.stringify(row.envelope) !== JSON.stringify(note)) throw new Error('Voice envelope changed');
      if (row.status === 'sent') return;
      row.status = 'pending';
    } else {
      row = { envelope: note, status: 'pending' };
      rows.push(row);
    }
    this.journal.write(rows);
    try {
      const receipt = await this.transport.deliver(JSON.parse(JSON.stringify(row.envelope)) as VoiceEnvelope);
      if (receipt !== note.clientId) throw new Error('Missing voice receipt');
    } catch (error) {
      row.status = 'failed';
      this.journal.write(rows);
      throw error as Error;
    }
    row.status = 'sent';
    this.journal.write(rows);
  }
}
