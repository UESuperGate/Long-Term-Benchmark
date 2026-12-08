import { Callback, FeedPageModel, GeoPageModel, OnThisDayResponse } from '../sdk/Sdk';
import { WikipediaApp } from '../WikipediaApp';
import { WikiSite } from './WikiSite';

export class WikiSiteService {
  private wikiSite: WikiSite;

  constructor(wikiSite: WikiSite) {
    this.wikiSite = wikiSite;
  }

  getArticlesByTopic(topicId: string, limit: number, callback: Callback<FeedPageModel[]>): void {
    WikipediaApp.getInstance().service.getArticlesByTopic(this.wikiSite.languageCode, topicId, limit, callback);
  }

  searchMoreLike(term: string, limit: number, callback: Callback<FeedPageModel[]>): void {
    WikipediaApp.getInstance().service.searchMoreLike(this.wikiSite.languageCode, term, limit, callback);
  }

  getInfoWithExtractsByPageTitles(titles: string, callback: Callback<FeedPageModel[]>): void {
    WikipediaApp.getInstance().service.getInfoWithExtractsByPageTitles(this.wikiSite.languageCode, titles, callback);
  }

  getGeoSearchWithExtracts(
    coordinates: string,
    radiusMeters: number,
    limit: number,
    callback: Callback<GeoPageModel[]>
  ): void {
    WikipediaApp.getInstance().service.getGeoSearchWithExtracts(
      this.wikiSite.languageCode,
      coordinates,
      radiusMeters,
      limit,
      callback
    );
  }

  getOnThisDay(month: number, day: number, callback: Callback<OnThisDayResponse>): void {
    WikipediaApp.getInstance().service.getOnThisDay(this.wikiSite.languageCode, month, day, callback);
  }
}

export class ServiceFactory {
  static get(wikiSite: WikiSite): WikiSiteService {
    return new WikiSiteService(wikiSite);
  }

  static getRest(wikiSite: WikiSite): WikiSiteService {
    return new WikiSiteService(wikiSite);
  }
}
