/*
 * ArkTS port of appnav/intent/IntentResolver.kt.
 */
import { PermalinkData, PermalinkKind, PermalinkParser } from '../../matrix/MatrixApi';

export class ResolvedPermalinkIntent {
  permalinkData: PermalinkData;

  constructor(permalinkData: PermalinkData) {
    this.permalinkData = permalinkData;
  }
}

export class IntentResolver {
  private permalinkParser: PermalinkParser;

  constructor(permalinkParser: PermalinkParser) {
    this.permalinkParser = permalinkParser;
  }

  resolve(actionViewData: string | null): ResolvedPermalinkIntent | null {
    if (actionViewData === null) {
      return null;
    }
    const parsed = this.permalinkParser.parse(actionViewData);
    if (parsed.kind === PermalinkKind.FallbackLink) {
      return null;
    }
    return new ResolvedPermalinkIntent(parsed);
  }
}
