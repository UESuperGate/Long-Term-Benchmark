/**
 * Product-level feature gates for Signal benchmark tasks.
 * Defaults remain `false` (v7.40.2 / baseline semantics) until a final build flips them on.
 */
export interface SignalBenchFlags {
  mediaKeyboardEnabled: boolean;
  stickerManagementEnabled: boolean;
  mediaEditorMuteEnabled: boolean;
  numberlessRegistrationEnabled: boolean;
  voiceWaveformEnabled: boolean;
  passkey2faEnabled: boolean;
  pagedMediaViewerEnabled: boolean;
}

export const MEDIA_KEYBOARD_ENABLED: boolean = false;
export const STICKER_MANAGEMENT_ENABLED: boolean = false;
export const MEDIA_EDITOR_MUTE_ENABLED: boolean = false;
export const NUMBERLESS_REGISTRATION_ENABLED: boolean = false;
export const VOICE_WAVEFORM_ENABLED: boolean = false;
export const PASSKEY_2FA_ENABLED: boolean = false;
export const PAGED_MEDIA_VIEWER_ENABLED: boolean = false;

export function currentSignalBenchFlags(): SignalBenchFlags {
  return {
    mediaKeyboardEnabled: MEDIA_KEYBOARD_ENABLED,
    stickerManagementEnabled: STICKER_MANAGEMENT_ENABLED,
    mediaEditorMuteEnabled: MEDIA_EDITOR_MUTE_ENABLED,
    numberlessRegistrationEnabled: NUMBERLESS_REGISTRATION_ENABLED,
    voiceWaveformEnabled: VOICE_WAVEFORM_ENABLED,
    passkey2faEnabled: PASSKEY_2FA_ENABLED,
    pagedMediaViewerEnabled: PAGED_MEDIA_VIEWER_ENABLED,
  };
}
