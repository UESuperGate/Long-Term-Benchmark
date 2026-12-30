import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { common } from '@kit.AbilityKit';

export class FullReminderDevice {
  static async ensureNotifications(context: common.UIAbilityContext): Promise<boolean> {
    try {
      if (await notificationManager.isNotificationEnabled()) return true;
      await notificationManager.requestEnableNotification(context);
      return await notificationManager.isNotificationEnabled();
    } catch (error) { return false; }
  }
  static async openSettings(context: common.UIAbilityContext): Promise<boolean> {
    try { await notificationManager.openNotificationSettings(context); return true; }
    catch (error) { return false; }
  }
  static async schedule(day: number, hour: number, minute: number, title: string): Promise<number> {
    const request: reminderAgentManager.ReminderRequestAlarm = {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_ALARM,
      hour: hour, minute: minute, daysOfWeek: [day], title: title,
      content: 'Time to write a post for ' + title
    };
    return await reminderAgentManager.publishReminder(request);
  }
  static async cancel(id: number): Promise<void> { await reminderAgentManager.cancelReminder(id); }
}
