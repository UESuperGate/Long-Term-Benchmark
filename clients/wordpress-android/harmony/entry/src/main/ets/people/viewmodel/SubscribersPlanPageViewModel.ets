export class SubscriberPlanData {
  title: string = '';
  status: string = '';
  isGift: boolean = false;
  startDate: string = '';
  endDate: string = '';
  currency: string = '';
  renewalPrice: number = 0;
  formattedPrice: string = '';
  renewInterval: string = '';
  inactiveRenewInterval: string = '';
}

export interface SubscriberPlanParams {
  plan?: SubscriberPlanData;
}

@ObservedV2
export class SubscribersPlanPageViewModel {
  // TODO(data-layer): the host supplies the selected subscription plan and formatted dates.
  @Trace plan: SubscriberPlanData | undefined = undefined;

  initialize(params: SubscriberPlanParams | undefined): void {
    this.plan = params?.plan;
  }
}
