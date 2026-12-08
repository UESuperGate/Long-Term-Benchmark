/*
 * ArkTS port of features/announcement/{api,impl} (Element X Android v26.10.1, PR #7865 & #7904).
 */
import { AnnouncementPreferencesStore, PrefsListener } from '../matrix/MatrixApi';

export enum AnnouncementStatus {
  NeverShown = 0,
  Show = 1,
  Shown = 2
}

export function statusName(status: AnnouncementStatus): string {
  if (status === AnnouncementStatus.Show) {
    return 'Show';
  }
  if (status === AnnouncementStatus.Shown) {
    return 'Shown';
  }
  return 'NeverShown';
}

export enum Announcement {
  Space = 'Space',
  NewNotificationSound = 'NewNotificationSound',
  MultiAccount = 'MultiAccount',
  SwipeAvatarToSwitchAccount = 'SwipeAvatarToSwitchAccount'
}

export interface AnnouncementStore {
  getAnnouncementStatus(announcement: Announcement): AnnouncementStatus;
  setAnnouncementStatus(announcement: Announcement, status: AnnouncementStatus): void;
  reset(): void;
  addListener(listener: PrefsListener): void;
}

export interface AnnouncementService {
  showAnnouncement(announcement: Announcement): void;
  onAnnouncementDismissed(announcement: Announcement): void;
  announcementsToShow(): Announcement[];
  statusOf(announcement: Announcement): AnnouncementStatus;
  allStatuses(): Map<string, AnnouncementStatus>;
  addListener(listener: PrefsListener): void;
}

export class DefaultAnnouncementStore implements AnnouncementStore {
  private prefs: AnnouncementPreferencesStore;

  constructor(prefs: AnnouncementPreferencesStore) {
    this.prefs = prefs;
  }

  getAnnouncementStatus(announcement: Announcement): AnnouncementStatus {
    let defaultStatus = AnnouncementStatus.Shown;
    if (announcement === Announcement.MultiAccount || announcement === Announcement.SwipeAvatarToSwitchAccount) {
      defaultStatus = AnnouncementStatus.NeverShown;
    }
    const ordinal = this.prefs.getStatusOrdinal(announcement as string);
    if (ordinal === null) {
      return defaultStatus;
    }
    if (ordinal === 0) {
      return AnnouncementStatus.NeverShown;
    }
    if (ordinal === 1) {
      return AnnouncementStatus.Show;
    }
    if (ordinal === 2) {
      return AnnouncementStatus.Shown;
    }
    return defaultStatus;
  }

  setAnnouncementStatus(announcement: Announcement, status: AnnouncementStatus): void {
    this.prefs.setStatusOrdinal(announcement as string, status as number);
  }

  reset(): void {
    this.prefs.clear();
  }

  addListener(listener: PrefsListener): void {
    this.prefs.addListener(listener);
  }
}

export class DefaultAnnouncementService implements AnnouncementService {
  private announcementStore: AnnouncementStore;

  constructor(announcementStore: AnnouncementStore) {
    this.announcementStore = announcementStore;
  }

  showAnnouncement(announcement: Announcement): void {
    if (announcement === Announcement.NewNotificationSound) {
      this.announcementStore.setAnnouncementStatus(Announcement.NewNotificationSound, AnnouncementStatus.Show);
      return;
    }
    const currentValue = this.announcementStore.getAnnouncementStatus(announcement);
    if (currentValue === AnnouncementStatus.NeverShown) {
      this.announcementStore.setAnnouncementStatus(announcement, AnnouncementStatus.Show);
    }
  }

  onAnnouncementDismissed(announcement: Announcement): void {
    this.announcementStore.setAnnouncementStatus(announcement, AnnouncementStatus.Shown);
  }

  announcementsToShow(): Announcement[] {
    const result: Announcement[] = [];
    if (this.announcementStore.getAnnouncementStatus(Announcement.NewNotificationSound) === AnnouncementStatus.Show) {
      result.push(Announcement.NewNotificationSound);
    }
    if (this.announcementStore.getAnnouncementStatus(Announcement.MultiAccount) !== AnnouncementStatus.Shown) {
      result.push(Announcement.MultiAccount);
    }
    if (this.announcementStore.getAnnouncementStatus(Announcement.SwipeAvatarToSwitchAccount) !==
      AnnouncementStatus.Shown) {
      result.push(Announcement.SwipeAvatarToSwitchAccount);
    }
    return result;
  }

  statusOf(announcement: Announcement): AnnouncementStatus {
    return this.announcementStore.getAnnouncementStatus(announcement);
  }

  allStatuses(): Map<string, AnnouncementStatus> {
    const map = new Map<string, AnnouncementStatus>();
    map.set(Announcement.Space as string, this.announcementStore.getAnnouncementStatus(Announcement.Space));
    map.set(Announcement.NewNotificationSound as string,
      this.announcementStore.getAnnouncementStatus(Announcement.NewNotificationSound));
    map.set(Announcement.MultiAccount as string,
      this.announcementStore.getAnnouncementStatus(Announcement.MultiAccount));
    map.set(Announcement.SwipeAvatarToSwitchAccount as string,
      this.announcementStore.getAnnouncementStatus(Announcement.SwipeAvatarToSwitchAccount));
    return map;
  }

  addListener(listener: PrefsListener): void {
    this.announcementStore.addListener(listener);
  }
}
