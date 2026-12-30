import { common } from '@kit.AbilityKit'
import { notificationManager } from '@kit.NotificationKit'
import { CommunityPreferences } from '../../shared/CommunityPreferences'

@ObservedV2
export class NotificationSettingsPageViewModel {
  @Trace hideReadNotifications: boolean = false
  private context?: common.Context

  async load(context: common.Context): Promise<void> {
    this.context = context
    this.hideReadNotifications = await CommunityPreferences.boolean(context, 'hideReadNotifications')
  }

  async setHideRead(value: boolean): Promise<void> {
    if (!this.context) return
    await CommunityPreferences.saveBoolean(this.context, 'hideReadNotifications', value)
    this.hideReadNotifications = value
  }

  async customizePush(context: common.UIAbilityContext): Promise<void> {
    try {
      await notificationManager.openNotificationSettings(context)
    } catch (error) {
      console.error('Unable to open notification settings', error)
    }
  }
}

export const notificationSettings = new NotificationSettingsPageViewModel()
