import { WikipediaApp } from '../../WikipediaApp';
import { Funnel, Instrument } from '../../sdk/Sdk';
import { WikiSite } from '../../dataclient/WikiSite';
import { SemanticSearchFeedbackDialog } from './SemanticSearchFeedbackDialog';

export class SemanticSearchFeedbackViewModel {
  readonly languageCode: string;
  readonly searchIdSemantic: string;
  readonly instrument: Instrument;
  selectedRating: boolean | null = null;

  constructor(languageCodeArg: string, searchIdSemantic: string, funnel: Funnel | null) {
    this.languageCode = languageCodeArg.length > 0
      ? languageCodeArg
      : WikipediaApp.instance().languageState.appLanguageCode;
    this.searchIdSemantic = searchIdSemantic;
    this.instrument = SemanticSearchFeedbackDialog.newInstrument(funnel, WikiSite.forLanguageCode(this.languageCode));
  }

  selectRating(isPositive: boolean): void {
    this.selectedRating = isPositive;
  }
}
