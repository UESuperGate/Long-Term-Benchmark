/** Integration callbacks wired by MainShell / NavRouteCatalog. */
export class NotificationListNavigationBridge {
  openDetail: (noteId: string, filter: string) => void = () => {};
  requestPermission: () => void = () => {};
  openTerms: () => void = () => {};
  openFaq: () => void = () => {};
}

export const notificationListNavigation: NotificationListNavigationBridge =
  new NotificationListNavigationBridge();