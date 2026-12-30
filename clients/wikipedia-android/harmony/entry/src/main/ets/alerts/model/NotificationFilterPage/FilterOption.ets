export class FilterOption {
  code: string
  label: ResourceStr
  icon?: Resource
  kind: string
  constructor(code: string, label: ResourceStr, icon?: Resource, kind: string = 'category') {
    this.code = code
    this.label = label
    this.icon = icon
    this.kind = kind
  }
}

// NotificationCategory.FILTERS_GROUP order in NotificationCategory.kt:50.
export const notificationCategories: FilterOption[] = [
  new FilterOption('edit-user-talk', $r('app.string.preference_title_notification_user_talk'), $r('app.media.ic_notification_user_talk')),
  new FilterOption('mention', $r('app.string.preference_title_notification_mention'), $r('app.media.ic_notification_mention')),
  new FilterOption('emailuser', $r('app.string.preference_title_notification_email_user'), $r('app.media.ic_notification_email')),
  new FilterOption('reverted', $r('app.string.preference_title_notification_revert'), $r('app.media.ic_notification_reverted_edit')),
  new FilterOption('user-rights', $r('app.string.preference_title_notification_user_rights'), $r('app.media.ic_notification_user_rights')),
  new FilterOption('edit-thank', $r('app.string.preference_title_notification_thanks'), $r('app.media.ic_notification_thanks')),
  new FilterOption('thank-you-edit', $r('app.string.preference_title_notification_milestone'), $r('app.media.ic_notification_milestone')),
  new FilterOption('login-fail', $r('app.string.preference_title_notification_login_fail'), $r('app.media.ic_notification_alert')),
  new FilterOption('system', $r('app.string.preference_title_notification_system'), $r('app.media.ic_settings_black_24dp')),
  new FilterOption('article-linked', $r('app.string.preference_title_notification_article_linked'), $r('app.media.ic_notification_page_link'))
]
