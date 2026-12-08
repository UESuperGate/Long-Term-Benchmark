/*
 * ArkTS port of ui/postsrs/PostRsListTab.kt (WordPress Android 27.0).
 */
import { RsPostStatus, WpApiParamOrder } from '../../sdk/Sdk';

export enum PostRsListTab {
  PUBLISHED = 'PUBLISHED',
  DRAFTS = 'DRAFTS',
  SCHEDULED = 'SCHEDULED',
  TRASHED = 'TRASHED'
}

export const ALL_POST_RS_TABS: PostRsListTab[] = [
  PostRsListTab.PUBLISHED,
  PostRsListTab.DRAFTS,
  PostRsListTab.SCHEDULED,
  PostRsListTab.TRASHED
];

export function tabStatuses(tab: PostRsListTab): RsPostStatus[] {
  switch (tab) {
    case PostRsListTab.PUBLISHED:
      return [RsPostStatus.PUBLISH, RsPostStatus.PRIVATE];
    case PostRsListTab.DRAFTS:
      return [RsPostStatus.DRAFT, RsPostStatus.PENDING];
    case PostRsListTab.SCHEDULED:
      return [RsPostStatus.FUTURE];
    default:
      return [RsPostStatus.TRASH];
  }
}

export function tabOrder(tab: PostRsListTab): WpApiParamOrder {
  return tab === PostRsListTab.SCHEDULED ? WpApiParamOrder.ASC : WpApiParamOrder.DESC;
}

export function allPostStatuses(): RsPostStatus[] {
  return [
    RsPostStatus.PUBLISH,
    RsPostStatus.PRIVATE,
    RsPostStatus.DRAFT,
    RsPostStatus.PENDING,
    RsPostStatus.FUTURE,
    RsPostStatus.TRASH
  ];
}
