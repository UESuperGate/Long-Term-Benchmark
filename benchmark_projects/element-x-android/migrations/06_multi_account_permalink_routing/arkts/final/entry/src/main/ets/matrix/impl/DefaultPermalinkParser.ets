/*
 * ArkTS port of DefaultMatrixToConverter.kt and DefaultPermalinkParser.kt.
 */
import { PermalinkData, PermalinkParser, RoomIdOrAlias } from '../MatrixApi';

const MATRIX_TO_BASE_URL = 'https://matrix.to/#/';
const MATRIX_TO_CUSTOM_SCHEME_BASE_URL = 'element://';
const SUPPORTED_PATHS: string[] = ['/#/room/', '/#/user/', '/#/group/'];

export class DefaultMatrixToConverter {
  convert(uriString: string): string | null {
    const normalized = uriString.startsWith(MATRIX_TO_CUSTOM_SCHEME_BASE_URL)
      ? 'https://app.element.io/#/' + uriString.substring(MATRIX_TO_CUSTOM_SCHEME_BASE_URL.length)
      : uriString;
    if (normalized.startsWith(MATRIX_TO_BASE_URL)) {
      return normalized;
    }
    for (let i = 0; i < SUPPORTED_PATHS.length; i++) {
      const path = SUPPORTED_PATHS[i];
      const idx = normalized.indexOf(path);
      if (idx >= 0) {
        return MATRIX_TO_BASE_URL + normalized.substring(idx + path.length);
      }
    }
    return null;
  }
}

export class DefaultPermalinkParser implements PermalinkParser {
  private converter: DefaultMatrixToConverter;

  constructor(converter: DefaultMatrixToConverter = new DefaultMatrixToConverter()) {
    this.converter = converter;
  }

  parse(uriString: string): PermalinkData {
    if (uriString.startsWith('matrix:')) {
      return this.parseMatrixScheme(uriString);
    }
    const matrixTo = this.converter.convert(uriString);
    if (matrixTo === null) {
      return PermalinkData.fallback(uriString);
    }
    const fragmentIndex = matrixTo.indexOf('#');
    if (fragmentIndex < 0) {
      return PermalinkData.fallback(uriString);
    }
    let fragment = matrixTo.substring(fragmentIndex + 1);
    if (fragment.startsWith('/')) {
      fragment = fragment.substring(1);
    }
    if (fragment.length === 0) {
      return PermalinkData.fallback(uriString);
    }

    const qIndex = fragment.indexOf('?');
    const pathRaw = qIndex >= 0 ? fragment.substring(0, qIndex) : fragment;
    const queryRaw = qIndex >= 0 ? fragment.substring(qIndex + 1) : '';
    const params = this.parseQuery(queryRaw);
    const viaParameters = params.get('via') ?? [];

    const decodedPath = this.decode(pathRaw);
    if (decodedPath.startsWith('@') && this.isValidUserId(decodedPath)) {
      return PermalinkData.userLink(decodedPath);
    }

    const rawSegments = pathRaw.split('/');
    const segments: string[] = [];
    for (let i = 0; i < rawSegments.length; i++) {
      if (rawSegments[i].length > 0) {
        segments.push(this.decode(rawSegments[i]));
      }
    }
    if (segments.length === 0) {
      return PermalinkData.fallback(uriString);
    }

    const head = segments[0];
    if (head.startsWith('@') && segments.length === 1 && this.isValidUserId(head)) {
      return PermalinkData.userLink(head);
    }

    const emailList = params.get('email');
    const signUrlList = params.get('signurl');
    const tokenList = params.get('token');
    if (
      head.startsWith('!') &&
      this.isValidRoomOrAlias(head, '!') &&
      emailList !== undefined && emailList.length > 0 &&
      signUrlList !== undefined && signUrlList.length > 0 &&
      tokenList !== undefined && tokenList.length > 0
    ) {
      return PermalinkData.emailInvite(head, emailList[0], signUrlList[0], tokenList[0]);
    }

    let roomIdOrAlias: RoomIdOrAlias | null = null;
    if (this.isValidRoomOrAlias(head, '!')) {
      roomIdOrAlias = RoomIdOrAlias.fromId(head);
    } else if (this.isValidRoomOrAlias(head, '#')) {
      roomIdOrAlias = RoomIdOrAlias.fromAlias(head);
    }
    if (roomIdOrAlias === null) {
      return PermalinkData.fallback(uriString);
    }

    if (segments.length === 1) {
      return PermalinkData.roomLink(roomIdOrAlias, null, null, viaParameters);
    }
    if (segments.length === 2) {
      const ev = segments[1];
      if (!this.isValidEventId(ev)) {
        return PermalinkData.fallback(uriString);
      }
      return PermalinkData.roomLink(roomIdOrAlias, ev, null, viaParameters);
    }
    if (segments.length === 3) {
      const th = segments[1];
      const ev = segments[2];
      if (!this.isValidEventId(th) || !this.isValidEventId(ev)) {
        return PermalinkData.fallback(uriString);
      }
      return PermalinkData.roomLink(roomIdOrAlias, ev, th, viaParameters);
    }
    return PermalinkData.fallback(uriString);
  }

  private parseMatrixScheme(uriString: string): PermalinkData {
    const body = uriString.substring('matrix:'.length);
    const qIndex = body.indexOf('?');
    const pathRaw = qIndex >= 0 ? body.substring(0, qIndex) : body;
    const queryRaw = qIndex >= 0 ? body.substring(qIndex + 1) : '';
    const via = this.parseQuery(queryRaw).get('via') ?? [];
    const rawParts = pathRaw.split('/');
    const parts: string[] = [];
    for (let i = 0; i < rawParts.length; i++) {
      if (rawParts[i].length > 0) {
        parts.push(this.decode(rawParts[i]));
      }
    }
    if (parts.length < 2) {
      return PermalinkData.fallback(uriString);
    }
    if (parts[0] === 'u') {
      const uid = '@' + parts[1];
      return this.isValidUserId(uid) ? PermalinkData.userLink(uid) : PermalinkData.fallback(uriString);
    }
    if (parts[0] === 'r') {
      const alias = '#' + parts[1];
      return this.isValidRoomOrAlias(alias, '#')
        ? PermalinkData.roomLink(RoomIdOrAlias.fromAlias(alias), null, null, via)
        : PermalinkData.fallback(uriString);
    }
    if (parts[0] === 'roomid') {
      const rid = '!' + parts[1];
      return this.isValidRoomOrAlias(rid, '!')
        ? PermalinkData.roomLink(RoomIdOrAlias.fromId(rid), null, null, via)
        : PermalinkData.fallback(uriString);
    }
    return PermalinkData.fallback(uriString);
  }

  private parseQuery(query: string): Map<string, string[]> {
    const result = new Map<string, string[]>();
    if (query.length === 0) {
      return result;
    }
    const pairs = query.split('&');
    for (let i = 0; i < pairs.length; i++) {
      const pair = pairs[i];
      if (pair.length === 0) {
        continue;
      }
      const eq = pair.indexOf('=');
      const k = this.decode(eq >= 0 ? pair.substring(0, eq) : pair);
      const v = this.decode(eq >= 0 ? pair.substring(eq + 1) : '');
      const existing = result.get(k);
      if (existing !== undefined) {
        existing.push(v);
      } else {
        result.set(k, [v]);
      }
    }
    return result;
  }

  private decode(value: string): string {
    try {
      return decodeURIComponent(value.split('+').join(' '));
    } catch (_e) {
      return value;
    }
  }

  private isValidUserId(value: string): boolean {
    const colon = value.indexOf(':');
    return value.startsWith('@') && colon > 1 && colon < value.length - 1;
  }

  private isValidRoomOrAlias(value: string, sigil: string): boolean {
    const colon = value.indexOf(':');
    return value.startsWith(sigil) && colon > 1 && colon < value.length - 1;
  }

  private isValidEventId(value: string): boolean {
    return value.startsWith('$') && value.length > 1;
  }
}
