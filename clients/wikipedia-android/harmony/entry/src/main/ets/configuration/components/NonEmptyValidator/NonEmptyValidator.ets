export function nonEmptyValidator(visibleInputs: string[]): boolean {
  return visibleInputs.every((text: string) => text.length > 0)
}
