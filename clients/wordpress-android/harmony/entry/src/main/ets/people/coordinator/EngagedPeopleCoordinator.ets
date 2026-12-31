import { EngagedPerson, EngagedLikedItem } from '../../notifications/components/NotificationsDetailPage/EngagedPeopleContent';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { LIKES_PAGE_SIZE, LikesApi, LikesTargetKind } from '../data/LikesApi';

export interface EngagedListHeaderData {
  numLikes: number;
}

export interface EngagedListScenario {
  kind: LikesTargetKind;
  siteId: number;
  itemId: number;
  headerData: EngagedListHeaderData;
}

@ObservedV2
export class EngagedPeopleCoordinator {
  @Trace likeCount: number = 0;
  @Trace header: EngagedLikedItem | undefined = undefined;
  @Trace people: EngagedPerson[] = [];
  @Trace loading: boolean = true;
  @Trace loadingMore: boolean = false;
  @Trace hasMore: boolean = false;
  @Trace showEmpty: boolean = false;
  private scenario?: EngagedListScenario;
  private before?: string;
  private excludeIds: string[] = [];
  private cachedPeople: EngagedPerson[] = [];

  initialize(scenario: EngagedListScenario | undefined, header: EngagedLikedItem | undefined, seedPeople?: EngagedPerson[]): void {
    if (scenario !== undefined) {
      this.scenario = scenario;
      this.likeCount = scenario.headerData.numLikes;
    }
    if (header !== undefined) {
      this.header = header;
    }
    if (seedPeople !== undefined && seedPeople.length > 0) {
      this.people = seedPeople;
      this.cachedPeople = seedPeople.slice();
      this.loading = false;
    }
  }

  async refresh(): Promise<void> {
    if (this.scenario === undefined) {
      this.loading = false;
      return;
    }
    this.loading = true;
    this.showEmpty = false;
    this.before = undefined;
    this.excludeIds = [];
    try {
      if (!isNetworkAvailable() && this.cachedPeople.length > 0) {
        this.people = this.cachedPeople.slice();
        this.hasMore = false;
        return;
      }
      const result = await LikesApi.fetchLikes(this.scenario.kind, this.scenario.siteId, this.scenario.itemId);
      this.people = result.people;
      this.cachedPeople = result.people.slice();
      this.hasMore = result.hasMore;
      this.showEmpty = result.people.length === 0;
    } catch (_e) {
      if (this.cachedPeople.length > 0) {
        this.people = this.cachedPeople.slice();
        this.showEmpty = false;
      } else {
        this.people = [];
        this.showEmpty = true;
      }
    } finally {
      this.loading = false;
    }
  }

  async loadMore(): Promise<void> {
    if (this.scenario === undefined || !this.hasMore || this.loadingMore) {
      return;
    }
    const last = this.people[this.people.length - 1];
    if (last === undefined) {
      return;
    }
    this.loadingMore = true;
    try {
      const sameDay = this.people.filter((p: EngagedPerson) => true);
      const exclude = this.people
        .filter((p: EngagedPerson) => p.id.length > 0)
        .map((p: EngagedPerson) => p.id)
        .slice(-LIKES_PAGE_SIZE);
      const result = await LikesApi.fetchLikes(
        this.scenario.kind,
        this.scenario.siteId,
        this.scenario.itemId,
        undefined,
        exclude
      );
      const merged = this.people.slice();
      for (let i = 0; i < result.people.length; i++) {
        if (!merged.some((p: EngagedPerson) => p.id === result.people[i].id)) {
          merged.push(result.people[i]);
        }
      }
      this.people = merged;
      this.cachedPeople = merged.slice();
      this.hasMore = result.hasMore;
    } catch (_e) {
      // keep current list
    } finally {
      this.loadingMore = false;
    }
  }
}