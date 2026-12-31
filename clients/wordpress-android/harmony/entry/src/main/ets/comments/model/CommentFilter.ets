export enum CommentFilter {
  ALL = 0,
  PENDING = 1,
  UNREPLIED = 2,
  APPROVED = 3,
  SPAM = 4,
  TRASHED = 5
}

export function cacheStatusesForFilter(filter: CommentFilter): string[] {
  switch (filter) {
    case CommentFilter.PENDING:
      return ['hold', 'unapproved'];
    case CommentFilter.APPROVED:
      return ['approved', 'approve'];
    case CommentFilter.SPAM:
      return ['spam'];
    case CommentFilter.TRASHED:
      return ['trash'];
    case CommentFilter.ALL:
    case CommentFilter.UNREPLIED:
    default:
      return ['approved', 'approve', 'hold', 'unapproved'];
  }
}

export function wpComV11StatusForFilter(filter: CommentFilter): string | undefined {
  switch (filter) {
    case CommentFilter.PENDING:
      return 'hold';
    case CommentFilter.APPROVED:
      return 'approved';
    case CommentFilter.SPAM:
      return 'spam';
    case CommentFilter.TRASHED:
      return 'trash';
    case CommentFilter.ALL:
    case CommentFilter.UNREPLIED:
    default:
      return 'approved';
  }
}

export function wpV2StatusForFilter(filter: CommentFilter): string | undefined {
  switch (filter) {
    case CommentFilter.PENDING:
      return 'hold';
    case CommentFilter.APPROVED:
      return 'approve';
    case CommentFilter.SPAM:
      return 'spam';
    case CommentFilter.TRASHED:
      return 'trash';
    case CommentFilter.ALL:
    case CommentFilter.UNREPLIED:
    default:
      return 'all';
  }
}

export function pageSizeForFilter(filter: CommentFilter): number {
  return filter === CommentFilter.UNREPLIED ? 100 : 30;
}