import { ExclusiveBottomSheetPresenter, HostedDialog } from '../../page/ExclusiveBottomSheetPresenter';
import { HostedActivity } from '../../sdk/Sdk';
import { L10nUtil } from '../../util/L10nUtil';
import { UriUtil } from '../../util/UriUtil';
import { SearchActivity } from '../SearchActivity';
import { SemanticSearchAbTest } from './SemanticSearchAbTest';
import { SemanticSearchResultsViewModel } from './SemanticSearchResultsViewModel';

export class SemanticSearchInfoDialog implements HostedDialog {
  private static readonly LEARN_MORE_URL: string = 'https://www.mediawiki.org/wiki/Readers/Information_Retrieval/Phase_2';

  private readonly hostActivity: HostedActivity | null;
  readonly languageCode: string;

  constructor(hostActivity: HostedActivity | null, languageCode: string) {
    this.hostActivity = hostActivity;
    this.languageCode = languageCode;
  }

  getHostActivity(): HostedActivity | null {
    return this.hostActivity;
  }

  layoutDirection(): string {
    return L10nUtil.isLangRTL(this.languageCode) ? 'rtl' : 'ltr';
  }

  quotationMark(): string {
    return SemanticSearchResultsViewModel.getQuotationMark(this.languageCode);
  }

  showLastUpdatedTime(): boolean {
    return this.languageCode === 'ar';
  }

  sampleTitle(): string {
    if (this.languageCode === 'ja') {
      return '月';
    }
    if (this.languageCode === 'fr') {
      return 'Lune';
    }
    if (this.languageCode === 'ar') {
      return 'القمر';
    }
    return 'Moon';
  }

  onCreateView(): void {
    new SemanticSearchAbTest().runIfEligible(() => {
      if (this.hostActivity instanceof SearchActivity) {
        const inst = (this.hostActivity as SearchActivity).instrument;
        if (inst !== null) {
          inst.submitInteraction('impression', null, 'feature_info', 'feature_info');
        }
      }
    });
  }

  clickClose(): void {
    new SemanticSearchAbTest().runIfEligible(() => {
      if (this.hostActivity instanceof SearchActivity) {
        const inst = (this.hostActivity as SearchActivity).instrument;
        if (inst !== null) {
          inst.submitInteraction('click', null, 'feature_info', 'close_info_button');
        }
      }
    });
    ExclusiveBottomSheetPresenter.dismiss(this);
  }

  clickLearnMore(): void {
    new SemanticSearchAbTest().runIfEligible(() => {
      if (this.hostActivity instanceof SearchActivity) {
        const inst = (this.hostActivity as SearchActivity).instrument;
        if (inst !== null) {
          inst.submitInteraction('click', null, 'feature_info', 'learn_more_button');
        }
      }
    });
    UriUtil.visitInExternalBrowser(SemanticSearchInfoDialog.LEARN_MORE_URL);
    ExclusiveBottomSheetPresenter.dismiss(this);
  }

  static newInstance(hostActivity: HostedActivity | null, languageCode: string): SemanticSearchInfoDialog {
    return new SemanticSearchInfoDialog(hostActivity, languageCode);
  }
}
