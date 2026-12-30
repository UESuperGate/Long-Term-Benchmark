export class NoticeKind {
  code: string
  label: Resource
  icon: Resource
  constructor(code: string, label: Resource, icon: Resource) {
    this.code = code
    this.label = label
    this.icon = icon
  }

  mentions(): boolean {
    return ['mention', 'edit-user-talk', 'emailuser', 'user-rights', 'reverted'].includes(this.code)
  }
}

const kinds: NoticeKind[] = [
  new NoticeKind('system', $r('app.string.preference_title_notification_system'),
    $r('app.media.ic_settings_black_24dp')),
  new NoticeKind('thank-you-edit', $r('app.string.preference_title_notification_milestone'),
    $r('app.media.ic_notification_milestone')),
  new NoticeKind('edit-user-talk', $r('app.string.preference_title_notification_user_talk'),
    $r('app.media.ic_notification_user_talk')),
  new NoticeKind('edit-thank', $r('app.string.preference_title_notification_thanks'),
    $r('app.media.ic_notification_thanks')),
  new NoticeKind('reverted', $r('app.string.preference_title_notification_revert'),
    $r('app.media.ic_notification_reverted_edit')),
  new NoticeKind('login-fail', $r('app.string.preference_title_notification_login_fail'),
    $r('app.media.ic_notification_alert')),
  new NoticeKind('mention', $r('app.string.preference_title_notification_mention'),
    $r('app.media.ic_notification_mention')),
  new NoticeKind('emailuser', $r('app.string.preference_title_notification_email_user'),
    $r('app.media.ic_notification_email')),
  new NoticeKind('user-rights', $r('app.string.preference_title_notification_user_rights'),
    $r('app.media.ic_notification_user_rights')),
  new NoticeKind('article-linked', $r('app.string.preference_title_notification_article_linked'),
    $r('app.media.ic_notification_page_link')),
  new NoticeKind('alpha-builder-checker', $r('app.string.alpha_update_notification_title'),
    $r('app.media.ic_w_transparent')),
  new NoticeKind('reading-list-syncing', $r('app.string.notification_syncing_reading_list_channel_title'),
    $r('app.media.refresh_24dp')),
  new NoticeKind('syncing', $r('app.string.notification_channel_title'),
    $r('app.media.ic_download_24px')),
  new NoticeKind('recommended-reading-lists', $r('app.string.recommended_reading_list_title'),
    $r('app.media.ic_bookmark_white_24dp')),
  new NoticeKind('games', $r('app.string.on_this_day_game_feed_entry_card_heading'),
    $r('app.media.ic_dice_24'))
]

export class NoticeLink {
  label: string
  title: string
  url: string
  icon: string
  tooltip: string
  external: boolean
  revision: number
  userPage: boolean
  constructor(label: string, title: string, url: string, icon: string = '',
    tooltip: string = '', external: boolean = false, revision: number = 0,
    userPage: boolean = false) {
    this.label = label
    this.title = title
    this.url = url
    this.icon = icon
    this.tooltip = tooltip
    this.external = external
    this.revision = revision
    this.userPage = userPage
  }

  image(fallback: Resource): Resource {
    switch (this.icon) {
      case 'userAvatar': return $r('app.media.ic_user_avatar')
      case 'changes': return $r('app.media.ic_icon_revision_history_apps')
      case 'speechBubbles':
      case 'userSpeechBubble': return $r('app.media.ic_notification_article_talk')
      default: return fallback
    }
  }
}

// Presentation model after decoding the notification contents and wiki name.
export class Notice {
  id: number
  wiki: string
  category: string
  header: string
  body: string
  source: string
  timeLabel: string
  unread: boolean
  primary?: NoticeLink
  secondary: NoticeLink[]
  validLanguage: boolean
  rtl: boolean
  constructor(id: number, wiki: string, category: string, header: string,
    body: string, source: string, timeLabel: string, unread: boolean,
    primary?: NoticeLink, secondary: NoticeLink[] = [], validLanguage: boolean = true,
    rtl: boolean = false) {
    this.id = id
    this.wiki = wiki
    this.category = category
    this.header = header
    this.body = body
    this.source = source
    this.timeLabel = timeLabel
    this.unread = unread
    this.primary = primary
    this.secondary = secondary
    this.validLanguage = validLanguage
    this.rtl = rtl
  }

  kind(): NoticeKind {
    return kinds.find((item: NoticeKind) => this.category.startsWith(item.code)) ?? kinds[0]
  }

  key(): string {
    return this.wiki + ':' + this.id
  }
}

export class NoticeFilters {
  notificationExcludedWikiCodes: string[] = []
  notificationExcludedTypeCodes: string[] = []
  hideReadNotifications: boolean = false
}

export interface NoticePageArgs {
  title: string
  'org.wikipedia.history.historyentry': NoticeHistory
}

export interface NoticeHistory {
  title: string
  source: number
}

export interface NoticeDiffArgs {
  articleTitle: string
  pageId: number
  revisionFrom: number
  revisionTo: number
  invokeSource: string
}

export interface NoticeTalkArgs {
  title: string
  goToTopic: boolean
  invokeSource: string
}
