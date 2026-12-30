// ColorUtils — vetted port of android.graphics.Color / androidx.core.graphics.ColorUtils.
// Shipped by a2h-ui-transfer (assets/ColorUtils.ets) and covered by
// scripts/tests/color_utils_asset.test.mjs. Copy this file verbatim into
// <module>/src/main/ets/common/ColorUtils.ets; never rewrite or "fix" it in place.
//
// Colors are ArkUI strings: '#RGB' | '#ARGB' | '#RRGGBB' | '#AARRGGBB' (alpha first, as on
// Android). Output is always '#AARRGGBB'.

export interface ArgbChannels {
  alpha: number
  red: number
  green: number
  blue: number
}

const HEX_DIGITS: string = '0123456789ABCDEF'

function hexByte(v: number): string {
  const c: number = Math.min(255, Math.max(0, Math.floor(v)))
  return HEX_DIGITS.charAt(Math.floor(c / 16)) + HEX_DIGITS.charAt(c % 16)
}

function expandShort(digits: string): string {
  let out: string = ''
  for (let i: number = 0; i < digits.length; i++) {
    out += digits.charAt(i) + digits.charAt(i)
  }
  return out
}

// Android Color.parseColor: throws on anything it cannot read, so a bad input fails loudly
// instead of rendering as an ignored (transparent) color.
export function parseColor(color: string): ArgbChannels {
  if (!/^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{4}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/.test(color)) {
    throw new Error('ColorUtils.parseColor: unsupported color "' + color + '"')
  }
  let digits: string = color.slice(1)
  if (digits.length <= 4) {
    digits = expandShort(digits)
  }
  if (digits.length === 6) {
    digits = 'FF' + digits
  }
  return {
    alpha: parseInt(digits.slice(0, 2), 16),
    red: parseInt(digits.slice(2, 4), 16),
    green: parseInt(digits.slice(4, 6), 16),
    blue: parseInt(digits.slice(6, 8), 16)
  }
}

export function colorToHex(c: ArgbChannels): string {
  return '#'.concat(hexByte(c.alpha), hexByte(c.red), hexByte(c.green), hexByte(c.blue))
}

// ColorUtils.blendARGB(color1, color2, ratio): ratio is the weight of color2. Mirrors the
// Java float arithmetic and the (int) truncation, so results match Android bit for bit
// (blend('#FFFFFFFF', '#FFE5E5EA', 0.62f) = #FFEEEEF1, rounding would give #FFEFEFF2).
export function blendARGB(color1: string, color2: string, ratio: number): string {
  const a: ArgbChannels = parseColor(color1)
  const b: ArgbChannels = parseColor(color2)
  const r: number = Math.fround(ratio)
  const inverse: number = Math.fround(1 - r)
  const mix = (x: number, y: number): number =>
    Math.trunc(Math.fround(Math.fround(x * inverse) + Math.fround(y * r)))
  return colorToHex({
    alpha: mix(a.alpha, b.alpha),
    red: mix(a.red, b.red),
    green: mix(a.green, b.green),
    blue: mix(a.blue, b.blue)
  })
}

// ColorUtils.setAlphaComponent(color, alpha), alpha 0..255.
// A computed alpha such as 0.3 * 255 (= 76.5) is rounded to the nearest byte rather than rejected: throwing
// here would turn a slightly-off color into a runtime crash. Compose `copy(alpha = 0.5f)` is 0..1: use withAlpha()
// below, never setAlphaComponent(c, 0.5) (0.5 would round to 01, almost transparent); GATE alpha-scale-mismatch
// catches that literal form.
export function setAlphaComponent(color: string, alpha: number): string {
  if (!(alpha >= 0 && alpha <= 255)) {
    throw new Error('ColorUtils.setAlphaComponent: alpha must be 0..255, got ' + alpha)
  }
  const c: ArgbChannels = parseColor(color)
  return colorToHex({ alpha: Math.round(alpha), red: c.red, green: c.green, blue: c.blue })
}

// Compose Color.copy(alpha = fraction), fraction 0..1. Compose stores alpha as a float and
// converts it to 8 bits with round-half-up (Color.toArgb: (alpha * 255 + 0.5).toInt()).
export function withAlpha(color: string, fraction: number): string {
  if (fraction < 0 || fraction > 1) {
    throw new Error('ColorUtils.withAlpha: fraction must be 0..1, got ' + fraction)
  }
  const c: ArgbChannels = parseColor(color)
  return colorToHex({ alpha: Math.floor(fraction * 255 + 0.5), red: c.red, green: c.green, blue: c.blue })
}

function srgbToLinear(v: number): number {
  const c: number = v / 255
  return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4)
}

function linearToSrgb(v: number): number {
  const c: number = v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055
  return Math.floor(Math.min(1, Math.max(0, c)) * 255 + 0.5)
}

function toOklab(c: ArgbChannels): number[] {
  const r: number = srgbToLinear(c.red)
  const g: number = srgbToLinear(c.green)
  const b: number = srgbToLinear(c.blue)
  const l: number = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  const m: number = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  const s: number = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return [
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
  ]
}

function fromOklab(lab: number[], alpha: number): ArgbChannels {
  const l: number = Math.pow(lab[0] + 0.3963377774 * lab[1] + 0.2158037573 * lab[2], 3)
  const m: number = Math.pow(lab[0] - 0.1055613458 * lab[1] - 0.0638541728 * lab[2], 3)
  const s: number = Math.pow(lab[0] - 0.0894841775 * lab[1] - 1.2914855480 * lab[2], 3)
  return {
    alpha: alpha,
    red: linearToSrgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    green: linearToSrgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    blue: linearToSrgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
  }
}

// Compose lerp(start, stop, fraction) (androidx.compose.ui.graphics.lerp): interpolates in the Oklab colour
// space, not channel by channel, so blendARGB gives a different colour (lerp(#465CFF, White, 0.15f) is
// #FF5C79FF, blendARGB gives #FF6174FF). Use it for a Compose colour derived from a runtime theme slot
// (`val X: Color get() = lerp(Primary, Color.White, 0.15f)`). Alpha is interpolated linearly. Results match
// Compose within one step per channel (Compose computes in float).
export function lerpColor(start: string, stop: string, fraction: number): string {
  if (fraction < 0 || fraction > 1) {
    throw new Error('ColorUtils.lerpColor: fraction must be 0..1, got ' + fraction)
  }
  const a: ArgbChannels = parseColor(start)
  const b: ArgbChannels = parseColor(stop)
  const la: number[] = toOklab(a)
  const lb: number[] = toOklab(b)
  const mixed: number[] = [0, 1, 2].map((i: number): number => la[i] + (lb[i] - la[i]) * fraction)
  return colorToHex(fromOklab(mixed, Math.floor(a.alpha + (b.alpha - a.alpha) * fraction + 0.5)))
}
