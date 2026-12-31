export class FeatureAnnouncementItemModel {
  title: string = '';
  subtitle: string = '';
  iconUrl: string = '';
  iconBase64: string = '';
}

export enum FeatureAnnouncementPendingAction {
  NONE = 0,
  DISMISS = 1,
  OPEN_DETAILS_URL = 2
}