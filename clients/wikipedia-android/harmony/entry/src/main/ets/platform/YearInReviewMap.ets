import common from '@ohos.app.ability.common';
import webview from '@ohos.web.webview';
import { YirMapData } from '../core/YearInReview';
import { Runtime } from '../app/Runtime';
import { placesMapOrigin, placesMapResource, placesMapUrl } from './PlacesMapResources';

interface ReviewMapMessage { type: string; value: number | string | boolean; }
interface ReviewMapConfiguration { data: YirMapData; dark: boolean; images: boolean; }

class ReviewMapBridge {
  receive: (value: string) => void = (_value: string): void => {};
  postMessage(value: string): void { if (value.length <= 1024) this.receive(value); }
}

@Component
export struct YearInReviewMap {
  @Prop data: YirMapData | null = null;
  @Prop dark: boolean = false;
  @Prop images: boolean = true;
  onRendered: () => void = (): void => {};
  @State private markerCount: number = 0;
  @State private failed: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();
  private bridge: ReviewMapBridge = new ReviewMapBridge();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private initialLoad: boolean = true;
  private active: boolean = false;

  aboutToAppear(): void {
    this.active = true;
    this.bridge.receive = (value: string): void => this.onMessage(value);
  }

  aboutToDisappear(): void {
    this.active = false;
    this.bridge.receive = (_value: string): void => {};
  }

  private onMessage(raw: string): void {
    if (!this.active || !this.data) return;
    try {
      const message = JSON.parse(raw) as ReviewMapMessage;
      if (message.type === 'ready') {
        const configuration: ReviewMapConfiguration = { data: this.data, dark: this.dark, images: this.images };
        this.controller.runJavaScript('window.WikipediaPlaces.review(' + JSON.stringify(configuration) + ')')
          .catch(() => { if (this.active) this.failed = true; });
      } else if (message.type === 'review-ready' && typeof message.value === 'number' &&
        message.value > 0 && message.value === this.data.pages.length) {
        this.markerCount = message.value;
        this.failed = false;
        this.onRendered();
      } else if (message.type === 'error' && this.markerCount === 0) {
        this.failed = true;
      }
    } catch (_) { this.failed = true; }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Web({ src: placesMapUrl, controller: this.controller }).id('yir-map').javaScriptAccess(true)
        .domStorageAccess(false).fileAccess(false).onlineImageAccess(true)
        .accessibilityText(this.markerCount > 0 ? 'Article map, ' + this.markerCount + ' places' : 'Article map')
        .javaScriptProxy({ object: this.bridge, name: 'WikipediaPlacesBridge', methodList: ['postMessage'], controller: this.controller })
        .onInterceptRequest((event) => { if (event && event.request.getRequestUrl().startsWith(placesMapOrigin)) return placesMapResource(this.context, event.request.getRequestUrl()); return null; })
        .onLoadIntercept((event) => {
          if (!event) return true;
          const url = event.data.getRequestUrl();
          if (this.initialLoad && url === placesMapUrl) { this.initialLoad = false; return false; }
          if (/^https:\/\/(www\.)?(wikimedia\.org|openstreetmap\.org|openfreemap\.org|openmaptiles\.org|maplibre\.org)\//.test(url)) {
            Runtime.external(url);
          }
          return url !== 'about:blank';
        })
        .onErrorReceive((event) => { if (event?.request.isMainFrame()) this.failed = true; })
        .width('100%').height('100%')
      if (this.markerCount === 0) {
        Text(this.failed ? 'Map unavailable' : 'Loading map…').id('yir-map-status')
      }
    }.width('100%').aspectRatio(1.75).borderRadius(16).clip(true)
  }
}
