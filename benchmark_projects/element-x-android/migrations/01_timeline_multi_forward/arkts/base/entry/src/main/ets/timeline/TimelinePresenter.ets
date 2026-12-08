/*
 * ArkTS port of features/messages/impl/.../timeline/{TimelineEvent,TimelineState,TimelinePresenter}.kt
 * (Element X Android v26.09.4).
 */
import { FeatureFlagService } from '../featureflag/FeatureFlags';
import { Timeline, TimelineItem } from './Timeline';

export class JumpToLive {
}

export type TimelineEvent = JumpToLive;

export class TimelineState {
  timelineItems: TimelineItem[];
  isLive: boolean;

  constructor(timelineItems: TimelineItem[], isLive: boolean) {
    this.timelineItems = timelineItems;
    this.isLive = isLive;
  }
}

export class TimelinePresenter {
  private timelineItems: TimelineItem[];
  private isLive: boolean = true;
  private featureFlagService: FeatureFlagService;

  constructor(timeline: Timeline, featureFlagService: FeatureFlagService) {
    this.featureFlagService = featureFlagService;
    this.timelineItems = timeline.items;
    timeline.addListener((items: TimelineItem[]) => {
      this.timelineItems = items;
    });
  }

  get state(): TimelineState {
    return new TimelineState(this.timelineItems, this.isLive);
  }

  handleEvent(event: TimelineEvent): void {
    if (event instanceof JumpToLive) {
      this.isLive = true;
    }
  }
}
