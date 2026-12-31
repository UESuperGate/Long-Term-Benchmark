export interface PurchaseDomainParams {
  picked_product_id?: number;
  picked_domain_key?: string;
  picked_domain_privacy?: boolean;
}

@ObservedV2
export class PurchaseDomainPageViewModel {
  @Trace state: string = 'initial';
  domain: string = '';
  productId: number = 0;
  privacy: boolean = false;

  initialize(params: PurchaseDomainParams): void {
    this.productId = params.picked_product_id ?? 0;
    this.domain = params.picked_domain_key ?? '';
    this.privacy = params.picked_domain_privacy ?? false;
  }

  submit(siteSelected: boolean): void {
    this.state = siteSelected ? 'submittingSiteDomainCart' : 'submittingJustDomainCart';
    // CreateCartUseCase wiring is owned by the registration shell; VM validates selection only.
    // Until the cart service is connected, report the source's cart error state.
    this.state = 'error';
  }

  retry(): void { this.state = 'initial'; }
}
