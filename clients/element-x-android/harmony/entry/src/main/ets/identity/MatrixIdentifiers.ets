/** Shared Matrix identifier checks aligned with Android MatrixPatterns. */
export class MatrixIdentifiers {
  private static readonly MAX_LENGTH: number = 255
  private static readonly DOMAIN: string = ':[A-Za-z0-9.-]+(:[0-9]{2,5})?'

  private static withinLimit(value: string | null | undefined): boolean {
    return value !== null && value !== undefined && value.length <= MatrixIdentifiers.MAX_LENGTH
  }

  static isUserId(value: string | null | undefined): boolean {
    return MatrixIdentifiers.withinLimit(value) &&
      new RegExp('^@\\S*?' + MatrixIdentifiers.DOMAIN + '$').test(value as string)
  }

  static isRoomId(value: string | null | undefined): boolean {
    if (!MatrixIdentifiers.withinLimit(value)) { return false }
    const identifier = value as string
    return /^![0-9A-Za-z/\-_]+$/.test(identifier) ||
      new RegExp('^![\\s\\S]+' + MatrixIdentifiers.DOMAIN + '$').test(identifier)
  }

  static isRoomAlias(value: string | null | undefined): boolean {
    return MatrixIdentifiers.withinLimit(value) &&
      new RegExp('^#\\S+' + MatrixIdentifiers.DOMAIN + '$', 'i').test(value as string)
  }

  static isEventId(value: string | null | undefined): boolean {
    if (!MatrixIdentifiers.withinLimit(value)) { return false }
    const identifier = value as string
    return /^\$[0-9A-Za-z/\+=]+$/.test(identifier) ||
      /^\$[0-9A-Za-z/\-_]+$/.test(identifier) ||
      new RegExp('^\\$.+' + MatrixIdentifiers.DOMAIN + '$').test(identifier)
  }

  static isThreadId(value: string | null | undefined): boolean {
    return MatrixIdentifiers.isEventId(value)
  }

  static roomIdOrAlias(value: string | null | undefined): 'id' | 'alias' | null {
    if (MatrixIdentifiers.isRoomId(value)) { return 'id' }
    if (MatrixIdentifiers.isRoomAlias(value)) { return 'alias' }
    return null
  }
}
