import { ColorMetrics } from '@kit.ArkUI'
import { colorToHex } from './ColorUtils'

// ThemeColor — Compose `Color.copy(alpha = x)` for any ArkUI ResourceColor, including a runtime theme slot.
// Shipped by a2h-ui-transfer (assets/ThemeColor.ets) next to ColorUtils.ets; the foundation step copies both
// into the project. Covered by scripts/tests/color_utils_asset.test.mjs. Never rewrite it in place.
//
// Why it exists: `MaterialTheme.colorScheme.primary.copy(alpha = 0.1f)` has a runtime primary, so it is neither a
// resource nor a literal. Without a helper agents drew it as a '100%' tint layer with .opacity(0.1) inside a Stack,
// and that layer stretched every chip / button to the full row (CoolMall ds-1207: 综合 sort chip, 筛选 chips, 发送).
// Write the colour on the content-sized container instead:
//   .backgroundColor(selected ? withAlphaOf(this.theme.primary, 0.1) : $r('app.color.background'))
// It is evaluated in build(), so it follows the theme state like any other read.


// Compose Color.copy(alpha = fraction), fraction 0..1: replaces the alpha, keeps RGB, '#AARRGGBB'.
// ColorMetrics.resourceColor (API 12) resolves a Resource, a Color enum, a number or a string; it throws
// BusinessError 180003 when a resource cannot be read, which fails loudly instead of drawing a transparent colour.
export function withAlphaOf(color: ResourceColor, fraction: number): string {
  if (fraction < 0 || fraction > 1) {
    throw new Error('ThemeColor.withAlphaOf: fraction must be 0..1, got ' + fraction)
  }
  const m: ColorMetrics = ColorMetrics.resourceColor(color)
  return colorToHex({ alpha: Math.floor(fraction * 255 + 0.5), red: m.red, green: m.green, blue: m.blue })
}
