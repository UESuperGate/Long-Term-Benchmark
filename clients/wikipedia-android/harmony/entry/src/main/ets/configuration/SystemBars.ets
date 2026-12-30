import { window } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'

export type SystemBarSnapshot = window.SystemBarProperties

export async function showDarkSystemBars(context: common.UIAbilityContext): Promise<SystemBarSnapshot | undefined> {
  try {
    const host = await window.getLastWindow(context)
    const previous = host.getWindowSystemBarProperties()
    const black = '#' + (context.resourceManager.getColorSync($r('app.color.system_bar_black')) >>> 0)
      .toString(16).padStart(8, '0')
    await host.setWindowSystemBarProperties({
      statusBarColor: black, navigationBarColor: black,
      isStatusBarLightIcon: true, isNavigationBarLightIcon: true
    })
    return previous
  } catch (_) {
    return undefined
  }
}

export async function restoreSystemBars(context: common.UIAbilityContext,
  previous?: SystemBarSnapshot): Promise<void> {
  if (!previous) return
  try {
    const host = await window.getLastWindow(context)
    await host.setWindowSystemBarProperties(previous)
  } catch (_) {}
}
