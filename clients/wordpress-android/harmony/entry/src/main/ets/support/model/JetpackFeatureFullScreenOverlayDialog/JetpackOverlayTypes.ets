/** Mirrors JetpackFeatureRemovalOverlayUtil.JetpackFeatureCollectionOverlaySource. */
export enum JetpackFeatureCollectionOverlaySource {
  FEATURE_CARD = 'card',
  APP_OPEN = 'app_open',
  DISABLED_ENTRY_POINT = 'disabled_entry_point',
  UNSPECIFIED = 'unspecified'
}

export function overlaySourceFromLabel(label: string): JetpackFeatureCollectionOverlaySource {
  if (label === JetpackFeatureCollectionOverlaySource.FEATURE_CARD) {
    return JetpackFeatureCollectionOverlaySource.FEATURE_CARD;
  }
  if (label === JetpackFeatureCollectionOverlaySource.APP_OPEN) {
    return JetpackFeatureCollectionOverlaySource.APP_OPEN;
  }
  if (label === JetpackFeatureCollectionOverlaySource.DISABLED_ENTRY_POINT) {
    return JetpackFeatureCollectionOverlaySource.DISABLED_ENTRY_POINT;
  }
  return JetpackFeatureCollectionOverlaySource.UNSPECIFIED;
}

export enum JetpackOverlayPendingAction {
  NONE = 'none',
  DISMISS = 'dismiss',
  OPEN_PLAY_STORE = 'open_play_store',
  FORWARD_TO_JETPACK = 'forward_to_jetpack'
}