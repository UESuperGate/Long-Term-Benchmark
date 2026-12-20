// Original ReaderCssProvider (WordPress23.6/23.7). The browser owns the
// stylesheet fetch/cache; this provider only persists the source URL suffix.
export interface ReaderCssUpdate {url:string;timestamp:number;changed:boolean;}
export function readerCssUpdate(lastUpdated:number,currentDate:number,online:boolean,baseUrl:string='https://wordpress.com/calypso/reader-mobile.css'):ReaderCssUpdate {
  const timestamp=online&&lastUpdated<currentDate-5*24*60*60*1000?currentDate:lastUpdated;
  return {url:baseUrl+'?'+timestamp,
    timestamp,changed:timestamp!==lastUpdated};
}
