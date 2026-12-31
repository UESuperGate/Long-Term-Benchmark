import { SubscriberListItem } from '../../people/viewmodel/SubscribersListPageViewModel';

export class SubscriberDetailPlan {
  title: string = '';
}

export class SubscriberDetailData {
  displayName: string = '';
  emailAddress: string = '';
  avatar: string = '';
  dateSubscribed: string = '';
  subscriptionStatus: string = '';
  userId: number = 0;
  subscriptionId: number = 0;
  subscriptionType: string = '';
  country: string = '';
  url: string = '';
  rawSubscriber?: SubscriberListItem;
  // STATE-CONST: default until a selected subscriber is supplied by the host.
  plans: SubscriberDetailPlan[] = [];
  hasStats: boolean = false;
  emailsSent: number = 0;
  uniqueOpens: number = 0;
  uniqueClicks: number = 0;
}

export interface SubscriberDetailParams {
  subscriber?: SubscriberDetailData;
}

@ObservedV2
export class SubscribersDetailPageViewModel {
  // TODO(data-layer): the host supplies the selected subscriber and optional statistics.
  @Trace subscriber: SubscriberDetailData | undefined = undefined;

  initialize(params: SubscriberDetailParams | undefined): void {
    this.subscriber = params?.subscriber;
  }
}
