/**
 * Version-gated Media Upload Quality module (`10_media_upload_quality`).
 */

const DEFAULT_MAX_UPLOAD_SIZE_BYTES = 104857600; // 100 MiB
const SAFETY_OVERHEAD = 1.1;

const PRESET_SCALES: Array<{ preset: 'high' | 'standard' | 'low'; scale: number }> = [
  { preset: 'high', scale: 1 },
  { preset: 'standard', scale: 2 / 3 },
  { preset: 'low', scale: 1 / 3 },
];

export class MediaUploadQualityStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    this.state = {
      limitState: 'idle',
      estimationState: 'idle',
      previewUsable: true,
      sendState: given.sendState || 'idle',
      maxUploadSize: given.maxUploadSize ?? null,
      fallbackUsed: false,
      optimizeImages: given.optimizeImages ?? true,
      videoEstimationState: 'uninitialized',
      preprocessConfig: {
        compressImages: Boolean(given.optimizeImages ?? true),
      },
      sizes: {} as Record<string, number>,
      canUpload: {} as Record<string, boolean>,
      safetyOverhead: SAFETY_OVERHEAD,
      selectedPreset: given.selectedPreset ?? null,
      selectionState: 'idle',
      selectorOpen: Boolean(given.selectorOpen),
      sendable: true,
      fileTooLargeError: false,
      sendBlockedByModal: false,
      previewVisible: Boolean(given.previewVisible),
      sendControlsVisible: Boolean(given.previewVisible),
      preparedMediaExists: Boolean(given.preparedMedia),
      caption: given.caption || '',
      presetUsed: null as string | null,
      attempts: 0,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Media upload quality selector is absent in baseline Element X');
    }
  }

  private estimateSize(width: number, height: number, durationMs: number, scale: number): number {
    const pixels = Math.round(width * scale) * Math.round(height * scale);
    const bitrate = Math.floor((pixels * 3) / 1000) * 1000;
    return Math.round((bitrate / 8) * (durationMs / 1000) * SAFETY_OVERHEAD);
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();

    switch (event.name) {
      case 'open_attachment_preview': {
        this.state.limitState = this.given.maxUploadSize === null ? 'loading' : 'success';
        this.state.estimationState = this.given.metadata === null ? 'loading' : 'success';
        this.state.previewUsable = true;
        this.state.sendState = 'idle';
        break;
      }

      case 'finish_limit_request': {
        this.state.limitState = 'success';
        if (this.given.maxUploadSizeRequest === 'failure') {
          this.state.maxUploadSize = DEFAULT_MAX_UPLOAD_SIZE_BYTES;
          this.state.fallbackUsed = true;
        }
        break;
      }

      case 'select_image_optimization': {
        const enabled = Boolean(event.enabled);
        this.state.optimizeImages = enabled;
        this.state.videoEstimationState = 'uninitialized';
        this.state.preprocessConfig = { compressImages: enabled };
        break;
      }

      case 'calculate_estimations': {
        const w = Number(this.given.width || 0);
        const h = Number(this.given.height || 0);
        const dur = Number(this.given.durationMs || 0);
        const max = Number(this.given.maxUploadSize || DEFAULT_MAX_UPLOAD_SIZE_BYTES);
        const sizes: Record<string, number> = {};
        const canUpload: Record<string, boolean> = {};
        for (const p of PRESET_SCALES) {
          const sz = this.estimateSize(w, h, dur, p.scale);
          sizes[p.preset] = sz;
          canUpload[p.preset] = sz <= max;
        }
        this.state.sizes = sizes;
        this.state.canUpload = canUpload;
        this.state.safetyOverhead = SAFETY_OVERHEAD;
        break;
      }

      case 'load_preferences_and_estimations': {
        const est: Array<{ preset: string; canUpload: boolean }> = this.given.estimations || [];
        const preferred = String(this.given.defaultPreset || 'high');
        const order = ['high', 'standard', 'low'];
        const startIdx = Math.max(0, order.indexOf(preferred));
        let chosen: string | null = null;
        for (let i = startIdx; i < order.length; i++) {
          const item = est.find(e => e.preset === order[i] && e.canUpload);
          if (item) {
            chosen = item.preset;
            break;
          }
        }
        this.state.selectedPreset = chosen;
        this.state.selectionState = 'success';
        break;
      }

      case 'open_then_dismiss_selector': {
        this.state.selectorOpen = false;
        break;
      }

      case 'select_video_preset': {
        const requested = String(event.preset || '');
        const est: Array<{ preset: string; canUpload: boolean }> = this.given.estimations || [];
        const found = est.find(e => e.preset === requested);
        this.state.selectorOpen = true;
        if (found && found.canUpload) {
          this.state.selectedPreset = requested;
        }
        this.state.sendable = this.state.selectedPreset !== null;
        break;
      }

      case 'finish_estimations': {
        const est: Array<{ preset: string; canUpload: boolean }> = this.given.estimations || [];
        const anyAllowed = est.some(e => e.canUpload);
        if (!anyAllowed) {
          this.state.fileTooLargeError = true;
          this.state.selectedPreset = null;
          this.state.sendBlockedByModal = true;
        }
        break;
      }

      case 'send_attachment_then_finish': {
        this.state.attempts += 1;
        this.state.presetUsed = this.state.selectedPreset;
        this.state.previewVisible = false;
        this.state.sendControlsVisible = false;
        this.state.preparedMediaExists = false;
        this.state.sendState = event.result === 'success' ? 'success' : 'failure';
        break;
      }

      default:
        throw new Error(`Unsupported MediaUploadQuality event: ${event.name}`);
    }

    return this.snapshot();
  }
}
