import { ParentOption } from '../TermsCreatePage/ParentOption';

export { ParentOption };

export interface TermsDetailParams {
  term_id?: number;
  name?: string;
  slug?: string;
  description?: string;
  parent_id?: number | null;
  available_parents?: ParentOption[] | null;
  taxonomy_slug?: string;
  is_hierarchical?: boolean;
}