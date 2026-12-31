import { common } from '@kit.AbilityKit';

/** Best-effort HarmonyOS storage settings, mirroring Settings.ACTION_INTERNAL_STORAGE_SETTINGS when resolvable. */
export function openInternalStorageSettings(context: common.UIAbilityContext): void {
  context.startAbility({
    bundleName: 'com.huawei.hmos.settings',
    abilityName: 'com.huawei.hmos.settings.MainAbility',
    uri: 'storage_info_entry'
  }).catch(() => {
    // Host may fall back to app settings if system storage UI is unavailable.
  });
}