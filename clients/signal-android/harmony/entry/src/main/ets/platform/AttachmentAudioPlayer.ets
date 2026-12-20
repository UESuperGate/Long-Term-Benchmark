import media from '@ohos.multimedia.media';
import audio from '@ohos.multimedia.audio';
import fs from '@ohos.file.fs';
import { BusinessError } from '@ohos.base';

export interface AttachmentPlayback {
  state: string;
  positionMs: number;
  durationMs: number;
  error: string;
}

// Only authenticated, application-private plaintext is passed to this player.
// The caller may unlink the file before transferring descriptor ownership.
export class AttachmentAudioPlayer {
  private static active: AttachmentAudioPlayer | null = null;
  private static playRequests: Promise<void> = Promise.resolve();
  private player: media.AVPlayer | null = null;
  private file: fs.File | null = null;
  private generation: number = 0;
  private closing: Promise<void> = Promise.resolve();
  private rejectPreparation: ((error: Error) => void) | null = null;
  private changed: (value: AttachmentPlayback) => void;
  private value: AttachmentPlayback = {state:'idle',positionMs:0,durationMs:0,error:''};

  constructor(changed: (value: AttachmentPlayback) => void) { this.changed = changed; }

  snapshot(): AttachmentPlayback {
    return {state:this.value.state,positionMs:this.value.positionMs,durationMs:this.value.durationMs,error:this.value.error};
  }

  private notify(): void { this.changed(this.snapshot()); }

  async open(path: string): Promise<void> {
    return this.openFile(fs.openSync(path,fs.OpenMode.READ_ONLY));
  }

  // Takes ownership immediately, including cancellation while createAVPlayer
  // is pending. The writer can unlink its private file before decrypting into
  // this descriptor, so a killed process leaves no plaintext media path.
  async openFile(file: fs.File): Promise<void> {
    const ticket = this.generation + 1;
    let owned = false;
    let opened: media.AVPlayer | null = null;
    try {
      await this.close();
      if (this.generation !== ticket) throw new Error('Audio attachment was closed');
      const player = await media.createAVPlayer();
      opened = player;
      if (this.generation !== ticket) { await player.release(); throw new Error('Audio attachment was closed'); }
      this.player = player;
      this.file = file;
      owned = true;
      const length = fs.statSync(this.file.fd).size;
      if (length < 1) throw new Error('Audio attachment is empty');
      this.value = {state:'loading',positionMs:0,durationMs:0,error:''};
      this.notify();
      await new Promise<void>((resolve: () => void, reject: (error: Error) => void) => {
        let settled = false;
        const deadline = setTimeout(() => finish(new Error('Audio preparation timed out')),30000);
        const finish = (error: Error | null = null): void => {
          if (settled) return;
          settled = true;
          clearTimeout(deadline);
          this.rejectPreparation = null;
          if (error) reject(error); else resolve();
        };
        this.rejectPreparation = (error: Error): void => finish(error);
        player.on('error',(error: BusinessError) => {
          if (this.player !== player || this.generation !== ticket) return;
          this.value.state = 'error'; this.value.error = error.message; this.notify(); finish(new Error(error.message));
        });
        player.on('stateChange',(state: string) => {
          if (this.player !== player || this.generation !== ticket) return;
          if (state === 'initialized') {
            player.prepare().catch((error: BusinessError) => finish(new Error(error.message)));
          } else if (state === 'prepared') {
            this.value.state = state;
            this.value.durationMs = Math.max(0,player.duration);
            this.notify(); finish();
          } else if (state === 'playing' || state === 'paused' || state === 'completed') {
            this.value.state = state; this.value.positionMs = Math.max(0,player.currentTime); this.notify();
          }
        });
        player.on('timeUpdate',(position: number) => {
          if (this.player !== player || this.generation !== ticket) return;
          this.value.positionMs = Math.max(0,position); this.notify();
        });
        player.on('seekDone',(position: number) => {
          if (this.player !== player || this.generation !== ticket) return;
          this.value.positionMs = Math.max(0,position); this.notify();
        });
        player.on('audioInterrupt',(event: audio.InterruptEvent) => {
          if (this.player !== player || this.generation !== ticket) return;
          if (event.hintType === audio.InterruptHint.INTERRUPT_HINT_PAUSE || event.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP) {
            this.pause().catch(() => {});
          }
        });
        player.fdSrc = {fd:this.file!.fd,offset:0,length:length};
      });
    } catch(error) {
      if (!owned) fs.closeSync(file);
      else if (this.player === opened) await this.close();
      throw error as Error;
    }
  }

  play(): Promise<void> {
    const player = this.player;
    const ticket = this.generation;
    const request = AttachmentAudioPlayer.playRequests.catch(() => {}).then(async () => {
      if (!player || this.player !== player || this.generation !== ticket)
        throw new Error('Audio attachment was closed');
      if (!['prepared','paused','completed'].includes(player.state)) throw new Error('Audio attachment is not ready');
      const previous = AttachmentAudioPlayer.active;
      if (previous && previous !== this) await previous.pause();
      if (this.player !== player || this.generation !== ticket) throw new Error('Audio attachment was closed');
      AttachmentAudioPlayer.active = this;
      try {
        await player.play();
        if (this.player !== player || this.generation !== ticket) throw new Error('Audio attachment was closed');
      } catch (error) {
        if (AttachmentAudioPlayer.active === this) AttachmentAudioPlayer.active = null;
        throw error as Error;
      }
    });
    AttachmentAudioPlayer.playRequests = request.catch(() => {});
    return request;
  }

  async pause(): Promise<void> {
    const player = this.player;
    const ticket = this.generation;
    if (player?.state === 'playing') await player.pause();
    if (AttachmentAudioPlayer.active === this && this.player === player && this.generation === ticket)
      AttachmentAudioPlayer.active = null;
  }

  seek(positionMs: number): void {
    const player = this.player;
    if (!player || !Number.isFinite(positionMs) || !['prepared','paused','playing','completed'].includes(player.state)) {
      throw new Error('Audio attachment cannot seek in its current state');
    }
    player.seek(Math.round(Math.max(0,Math.min(positionMs,player.duration))),media.SeekMode.SEEK_CLOSEST);
  }

  close(): Promise<void> {
    this.generation++;
    if (AttachmentAudioPlayer.active === this) AttachmentAudioPlayer.active = null;
    const player = this.player;
    const file = this.file;
    this.player = null; this.file = null;
    if (this.rejectPreparation) this.rejectPreparation(new Error('Audio attachment was closed'));
    this.value = {state:'idle',positionMs:0,durationMs:0,error:''}; this.notify();
    this.closing = this.closing.catch(() => {}).then(async () => {
      try { if (player) await player.release(); }
      finally { if (file) fs.closeSync(file); }
    });
    return this.closing;
  }
}
