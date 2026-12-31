export enum MainActionType {
  NO_ACTION = 'NO_ACTION',
  CREATE_NEW_PAGE = 'CREATE_NEW_PAGE',
  CREATE_NEW_PAGE_FROM_PAGES_CARD = 'CREATE_NEW_PAGE_FROM_PAGES_CARD',
  CREATE_NEW_POST = 'CREATE_NEW_POST',
  ANSWER_BLOGGING_PROMPT = 'ANSWER_BLOGGING_PROMPT',
  CREATE_NEW_POST_FROM_AUDIO = 'CREATE_NEW_POST_FROM_AUDIO'
}

export enum BloggingPromptAttributionKind {
  NONE = 'NONE',
  DAY_ONE = 'DAY_ONE',
  BLOGANUARY = 'BLOGANUARY'
}

export interface CreateActionItem {
  kind: 'create';
  actionType: MainActionType;
  icon?: Resource;
  label: Resource;
  clickable: boolean;
}

export interface AnswerBloggingPromptItem {
  kind: 'prompt';
  actionType: MainActionType.ANSWER_BLOGGING_PROMPT;
  promptTitle: string;
  isAnswered: boolean;
  promptId: number;
  attribution: BloggingPromptAttributionKind;
}

export type MainBottomSheetListItem = CreateActionItem | AnswerBloggingPromptItem;

export interface MainBottomSheetParams {
  showBloggingPrompt?: boolean;
  bloggingPromptAnswered?: boolean;
  bloggingPromptAttribution?: BloggingPromptAttributionKind;
  /** When false, omit page row (SiteUtils full access). */
  canCreatePage?: boolean;
  /** WordPress release — voice action omitted. */
  showVoiceAction?: boolean;
}