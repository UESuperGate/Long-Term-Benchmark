import {
  AudioWaveformAccumulator,
  decodeAudioWaveform,
  encodeAudioWaveform,
  renderAudioWaveform,
} from './AudioWaveform';
import { MediaEditorStore } from './MediaEditor';
import { MediaKeyboardStore } from './MediaKeyboard';
import { NumberlessRegistrationStore } from './NumberlessRegistration';
import { PagedMediaViewerStore } from './PagedMediaViewer';
import { Passkey2faLifecycleStore } from './Passkey2faLifecycle';
import {
  MEDIA_EDITOR_MUTE_ENABLED,
  MEDIA_KEYBOARD_ENABLED,
  NUMBERLESS_REGISTRATION_ENABLED,
  PAGED_MEDIA_VIEWER_ENABLED,
  PASSKEY_2FA_ENABLED,
  STICKER_MANAGEMENT_ENABLED,
  VOICE_WAVEFORM_ENABLED,
} from './SignalBenchProfile';
import { StickerManagementStore } from './StickerManagement';

export interface SignalBenchActionResult {
  taskKey: string;
  enabled: boolean;
  statusTag: string;
  summary: string;
}

export function runMediaKeyboardBenchAction(): SignalBenchActionResult {
  const store = new MediaKeyboardStore(MEDIA_KEYBOARD_ENABLED, {
    repositoryTabs: ['GIF', 'EMOJI', 'STICKER'],
    sticker: { packId: 'pack-hero', stickerId: 7 },
  });
  if (!MEDIA_KEYBOARD_ENABLED) {
    try {
      store.dispatch({ name: 'initialize' });
    } catch (_err) {
      return {
        taskKey: '01_media_keyboard',
        enabled: false,
        statusTag: 'BASE_LEGACY',
        summary: 'Legacy media keyboard (base: product tab ordering & 2-step sticker confirm absent)',
      };
    }
  }
  const initState = store.dispatch({ name: 'initialize' });
  const confirmState = store.dispatch({ name: 'tapSticker' });
  const tabs = initState.availableTabs.join('>');
  return {
    taskKey: '01_media_keyboard',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'MediaKeyboard tabs=' + tabs + ' selected=' + String(initState.selectedTab) + ' confirm=' + String(Boolean(confirmState.confirmation)),
  };
}

export function runStickerManagementBenchAction(): SignalBenchActionResult {
  const store = new StickerManagementStore(STICKER_MANAGEMENT_ENABLED, {
    installedPackIds: ['pack-a', 'pack-b'],
    availablePackIds: ['pack-c'],
    availablePack: { id: 'pack-c', title: 'Signal Waves' },
    linkedDevices: true,
  });
  if (!STICKER_MANAGEMENT_ENABLED) {
    try {
      store.dispatch({ name: 'setMultiSelectEnabled', enabled: true });
    } catch (_err) {
      return {
        taskKey: '02_sticker_management',
        enabled: false,
        statusTag: 'BASE_LEGACY',
        summary: 'Legacy sticker settings (base: multi-select & batch uninstall propagation absent)',
      };
    }
  }
  const installed = store.dispatch({ name: 'installPack' });
  const reordered = store.dispatch({ name: 'completeDrag', fromIndex: 0, toIndex: 1 });
  const multi = store.dispatch({ name: 'toggleSelectAll' });
  return {
    taskKey: '02_sticker_management',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'StickerMgmt status=' + String(installed.downloadStatus) + ' order=' + reordered.installedPackIds.join(',') + ' multiSelect=' + String(multi.multiSelectEnabled),
  };
}

export function runMediaEditorBenchAction(): SignalBenchActionResult {
  const store = new MediaEditorStore(MEDIA_EDITOR_MUTE_ENABLED, {
    focusedItemId: 'vid-1',
    editorStateByItem: { 'vid-1': { isMuted: false, isDurationEdited: false } },
    preparedVideo: { videoTrack: true, audioTrack: true, transformProperties: { videoMuted: true } },
  });
  if (!MEDIA_EDITOR_MUTE_ENABLED) {
    try {
      store.dispatch({ name: 'toggleVideoMuted' });
    } catch (_err) {
      return {
        taskKey: '03_media_editor',
        enabled: false,
        statusTag: 'BASE_LEGACY',
        summary: 'Legacy media editor (base: per-video audio mute toggle & skipAudio absent)',
      };
    }
  }
  const muted = store.dispatch({ name: 'toggleVideoMuted' });
  const transcoded = store.dispatch({ name: 'transcodePreparedVideo' });
  const mutedFlag = Boolean(muted['focusedEditorState'] && muted['focusedEditorState']['isMuted']);
  const audioTrack = Boolean(transcoded['output'] && transcoded['output']['audioTrack']);
  return {
    taskKey: '03_media_editor',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'MediaEditor muted=' + String(mutedFlag) + ' outputAudioTrack=' + String(audioTrack),
  };
}

export function runNumberlessRegistrationBenchAction(): SignalBenchActionResult {
  const store = new NumberlessRegistrationStore(NUMBERLESS_REGISTRATION_ENABLED, {
    paymentAvailability: 'PaymentAvailability.Available',
    billingProduct: { purchaseOptionId: 'sig-sub-1', formattedPrice: '$1.99' },
  });
  if (!NUMBERLESS_REGISTRATION_ENABLED) {
    try {
      store.dispatch({ name: 'initializeSignalLoginPayment' });
    } catch (_err) {
      return {
        taskKey: '06_numberless_registration',
        enabled: false,
        statusTag: 'BASE_LEGACY',
        summary: 'v8.26.4 registration (base: username-skip guard & login purchase flow absent)',
      };
    }
  }
  const initRes = store.dispatch({ name: 'initializeSignalLoginPayment' });
  const buyRes = store.dispatch({ name: 'continuePurchase' });
  return {
    taskKey: '06_numberless_registration',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'NumberlessReg option=' + String(initRes['selectedOption']) + ' step=' + String(buyRes['purchaseStep']),
  };
}

export function runVoiceWaveformBenchAction(): SignalBenchActionResult {
  if (!VOICE_WAVEFORM_ENABLED) {
    return {
      taskKey: '07_voice_note_waveforms',
      enabled: false,
      statusTag: 'BASE_LEGACY',
      summary: 'v7.40.2 waveform (base: portable 100-bar PCM generator 8300 disabled)',
    };
  }
  const acc = new AudioWaveformAccumulator(1000000, 1000, 1);
  const pcm = new Int16Array(1000);
  for (let i = 0; i < pcm.length; i++) {
    pcm[i] = i % 2 === 0 ? 16384 : -16384;
  }
  acc.accumulate(pcm, 0);
  const bars = acc.waveform();
  const encoded = encodeAudioWaveform({ durationUs: 1000000, bars, senderProvided: false });
  const decoded = decodeAudioWaveform(encoded);
  const rendered = renderAudioWaveform(decoded.bars);
  return {
    taskKey: '07_voice_note_waveforms',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'PortableWaveform bars=' + String(decoded.bars.length) + ' rendered=' + String(rendered.length) + ' durUs=' + String(decoded.durationUs),
  };
}

export function runPasskey2faBenchAction(): SignalBenchActionResult {
  const store = new Passkey2faLifecycleStore(PASSKEY_2FA_ENABLED, {
    setupService: {
      start: 'success',
      finish: 'success',
      passkeyId: 'pk-bench-01',
      relyingPartyId: 'signal.org',
      createdAt: 1700000,
    },
    account: { phoneNumberless: true, hasTwoFactorMethods: true },
    reminder: { verifiedBefore: false, lastVerifiedAgeDays: 14, snoozed: false },
  });
  if (!PASSKEY_2FA_ENABLED) {
    try {
      store.dispatch({ name: 'setUpPasskey' });
    } catch (_err) {
      return {
        taskKey: '08_passkey_2fa_lifecycle',
        enabled: false,
        statusTag: 'BASE_LEGACY',
        summary: 'v8.30.3 auth (base: passkey 2FA setup & verification lifecycle absent)',
      };
    }
  }
  store.dispatch({ name: 'setUpPasskey' });
  const doneRes = store.dispatch({ name: 'completeCreationCeremony', result: 'success', attestationObject: 'att', clientDataJson: 'cdj' });
  const remRes = store.dispatch({ name: 'evaluateReminder' });
  const actionObj = doneRes['action'] as Record<string, unknown> | null;
  return {
    taskKey: '08_passkey_2fa_lifecycle',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'Passkey2FA action=' + String(actionObj ? actionObj['name'] : 'none') + ' reminderVisible=' + String(remRes['visible']),
  };
}

export function runPagedMediaViewerBenchAction(): SignalBenchActionResult {
  const store = new PagedMediaViewerStore(PAGED_MEDIA_VIEWER_ENABLED, {
    startingAttachmentId: 20,
    page: [{ id: 10 }, { id: 20 }, { id: 30 }],
  });
  if (!PAGED_MEDIA_VIEWER_ENABLED) {
    try {
      store.dispatch({ name: 'applyPagedData' });
    } catch (_err) {
      return {
        taskKey: '09_paged_media_viewer',
        enabled: false,
        statusTag: 'BASE_LEGACY',
        summary: 'v8.31.2 media viewer (base: paged anchoring & drag dismiss absent)',
      };
    }
  }
  const paged = store.dispatch({ name: 'applyPagedData' });
  const selected = store.dispatch({ name: 'railItemClicked', attachmentId: 30 });
  const dismissed = store.dispatch({ name: 'dragDismissed', toSharedElement: true });
  const dismissAction = dismissed['action'] as Record<string, unknown> | null;
  return {
    taskKey: '09_paged_media_viewer',
    enabled: true,
    statusTag: 'FINAL_ACTIVE',
    summary: 'PagedViewer anchoredPos=' + String(paged['position']) + ' selected=' + String(selected['currentAttachmentId']) + ' dismiss=' + String(dismissAction ? dismissAction['name'] : 'none'),
  };
}
