import { ColorMetrics } from '@kit.ArkUI'

// IconTint — Android `tint` / Compose `Icon(tint = c)` (ColorFilter SRC_IN) for raster, fill or stroke icons.
// Shipped by a2h-ui-transfer (assets/IconTint.ets) next to ColorUtils.ets; the foundation step copies it into the
// project. Never rewrite it in place, and never keep a second tint helper next to it.
//
// Why it exists: `.fillColor()` only works on SVG fills, so bitmap icons are tinted with a 4x5 colour matrix, and the
// matrix offsets are normalised: 0..1, not 0..255 (FAQ「通过colorFilter和颜色矩阵修改Image的颜色」:「运算时需将值归一化至
// 0.0–1.0范围（1.0对应255）」). With 0..255 offsets every channel above 0 clamps to 1, so black and white icons still look
// right while a #999999 icon turns white (ydweather card-sort page: drag handles invisible on white cards).
// Usage: Image($r('app.media.ic_x')).supportSvg2(true).colorFilter(tintFilter($r('app.color.color_999999')))
// supportSvg2(true) is required for SVG sources (without it the filter does not apply and the SVG keeps its own colour,
// black for converted Android vectors); it has no effect on bitmaps, so always write it (rule colorfilter-svg-without-supportsvg2).


// SRC_IN matrix: RGB replaced by the tint, source alpha multiplied by the tint's own alpha (Compose copy(alpha = x)).
export function tintMatrix(color: ResourceColor): number[] {
  const m: ColorMetrics = ColorMetrics.resourceColor(color)
  return [
    0, 0, 0, 0, m.red / 255,
    0, 0, 0, 0, m.green / 255,
    0, 0, 0, 0, m.blue / 255,
    0, 0, 0, m.alpha / 255, 0
  ]
}

export function tintFilter(color: ResourceColor): ColorFilter {
  return new ColorFilter(tintMatrix(color))
}
