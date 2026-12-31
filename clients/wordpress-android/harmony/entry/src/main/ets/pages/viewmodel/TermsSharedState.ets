import { ParentOption } from '../model/TermsCreatePage/ParentOption';
import { RemoteTerm } from '../../connectivity/TermsRestService';
import { TermsListRawTerm } from './TermsListPageViewModel';

/** Shared remote term list between list/create/detail routes in one taxonomy session. */
export class TermsSharedState {
  private static currentTerms: RemoteTerm[] = [];

  static setCurrentTerms(terms: RemoteTerm[]): void {
    TermsSharedState.currentTerms = terms.slice();
  }

  static getCurrentTerms(): RemoteTerm[] {
    return TermsSharedState.currentTerms.slice();
  }

  static toRawTerms(terms: RemoteTerm[]): TermsListRawTerm[] {
    const raw: TermsListRawTerm[] = [];
    for (let i = 0; i < terms.length; i++) {
      const t = terms[i];
      const row: TermsListRawTerm = {
        id: t.id,
        name: t.name,
        count: t.count,
        parentId: t.parent
      };
      raw.push(row);
    }
    return raw;
  }

  static parentOptions(terms: RemoteTerm[], excludeId?: number): ParentOption[] {
    const excluded = TermsSharedState.collectDescendantIds(terms, excludeId ?? -1);
    if (excludeId !== undefined && excludeId >= 0) {
      excluded.add(excludeId);
    }
    const options: ParentOption[] = [];
    for (let i = 0; i < terms.length; i++) {
      const t = terms[i];
      if (excluded.has(t.id)) {
        continue;
      }
      const option: ParentOption = { id: t.id, name: t.name };
      options.push(option);
    }
    return options;
  }

  private static collectDescendantIds(terms: RemoteTerm[], rootId: number): Set<number> {
    const ids: Set<number> = new Set();
    if (rootId < 0) {
      return ids;
    }
    const walk = (parentId: number): void => {
      for (let i = 0; i < terms.length; i++) {
        const term = terms[i];
        if (term.parent === parentId && !ids.has(term.id)) {
          ids.add(term.id);
          walk(term.id);
        }
      }
    };
    walk(rootId);
    return ids;
  }
}