import { userContribAlias } from './UserContribAliases'

export class UserContribFilterOption {
  code: number
  title: ResourceStr
  icon?: Resource
  constructor(code: number, title: ResourceStr, icon?: Resource) {
    this.code = code
    this.title = title
    this.icon = icon
  }
}

// Namespace.MAIN, TALK, USER and USER_TALK in page/Namespace.kt.
export function userContribNamespaces(appLanguageCode: string): UserContribFilterOption[] {
  return [
    new UserContribFilterOption(0, $r('app.string.namespace_article'), $r('app.media.ic_article_ltr_ooui')),
    new UserContribFilterOption(1, userContribAlias(0, appLanguageCode), $r('app.media.ic_notification_article_talk')),
    new UserContribFilterOption(2, userContribAlias(1, appLanguageCode), $r('app.media.ic_user_avatar')),
    new UserContribFilterOption(3, userContribAlias(2, appLanguageCode), $r('app.media.ic_notification_user_talk'))
  ]
}
