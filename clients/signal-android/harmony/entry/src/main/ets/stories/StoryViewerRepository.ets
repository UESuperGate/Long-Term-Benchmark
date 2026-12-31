import { AppDependencies } from '../account/AppDependencies';
import { SignalDatabase } from '../persistence/SignalDatabase';
import { StoryViewerArgs } from './StoryViewerArgs';
import {
  StoryAttachmentTransferState,
  StoryPostRecord,
  StoryRecipientLane,
  StoryReplyState,
} from './StoryViewerTypes';

export class StoryViewerRepository {
  async loadLanes(args: StoryViewerArgs): Promise<StoryRecipientLane[]> {
    const db = SignalDatabase.get();
    const recipientIds: string[] =
      args.recipientIds !== undefined && args.recipientIds.length > 0 ?
        args.recipientIds :
        await db.stories.listStoryRecipientIds(args.isInHiddenStoryMode === true);
    if (recipientIds.length === 0) {
      return [];
    }
    const lanes: StoryRecipientLane[] = [];
    for (const recipientId of recipientIds) {
      const posts = await db.stories.getPostsForRecipient(recipientId);
      if (posts.length === 0 && args.isInHiddenStoryMode !== true) {
        continue;
      }
      const displayName =
        AppDependencies.getRecipientCache().get(recipientId)?.displayName ?? recipientId;
      lanes.push({ recipientId, displayName, posts });
    }
    return lanes;
  }

  resolveStartLaneIndex(lanes: StoryRecipientLane[], args: StoryViewerArgs): number {
    const idx = lanes.findIndex((lane) => lane.recipientId === args.recipientId);
    return idx >= 0 ? idx : 0;
  }

  async markPostViewed(post: StoryPostRecord): Promise<void> {
    if (post.outgoing || post.viewed) {
      return;
    }
  if (post.transferState === StoryAttachmentTransferState.PENDING ||
      post.transferState === StoryAttachmentTransferState.FAILED) {
      return;
    }
    await SignalDatabase.get().stories.markStoryViewed(post.messageId);
  }

  computeReplyState(lane: StoryRecipientLane, post: StoryPostRecord, isSelf: boolean): StoryReplyState {
    if (post.outgoing) {
      return StoryReplyState.OUTGOING;
    }
    if (isSelf) {
      return StoryReplyState.SELF;
    }
    if (lane.posts.length > 0 && lane.recipientId.startsWith('group:')) {
      return StoryReplyState.GROUP;
    }
    return StoryReplyState.DIRECT;
  }
}