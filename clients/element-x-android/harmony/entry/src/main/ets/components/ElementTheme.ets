import { common, ConfigurationConstant } from '@kit.AbilityKit'

@ObservedV2
export class ElementTheme {
  @Trace mode: string = 'System'

  select(context: common.UIAbilityContext, mode: string): void {
    this.mode = mode
    context.getApplicationContext().setColorMode(mode === 'System' ? ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET :
      mode === 'Light' ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT : ConfigurationConstant.ColorMode.COLOR_MODE_DARK)
  }

  canvas(): ResourceColor {
    return this.mode === 'Black' ? Color.Black : $r('app.color.compound_bg_canvas_default')
  }
}

export const elementTheme: ElementTheme = new ElementTheme()
