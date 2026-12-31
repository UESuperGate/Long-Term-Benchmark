import { ParentOption } from './ParentOption';

export interface TermsCreateParams {
  taxonomy_slug?: string;
  is_hierarchical?: boolean;
  available_parents?: ParentOption[] | null;
}