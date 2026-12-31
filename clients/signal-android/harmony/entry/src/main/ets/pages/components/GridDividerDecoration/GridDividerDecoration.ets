/** ArkUI spacing equivalent to Android GridDividerDecoration(spanCount, space). */

export const GRID_DIVIDER_SPAN_COUNT: number = 4;

export const GRID_DIVIDER_SPACE_VP: number = 16;

export function gridDividerColumnsTemplate(spanCount: number = GRID_DIVIDER_SPAN_COUNT): string {
  return Array(spanCount).fill('1fr').join(' ');
}