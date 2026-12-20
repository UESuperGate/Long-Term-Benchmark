// Ported from org.wikipedia.pageimages.db.PageImage and PageImageDao
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface PageImageRecord {
  lang: string;
  namespace: string;
  apiTitle: string;
  imageName: string | null;
  description: string | null;
  timeSpentSec: number;
  geoLat: number;
  geoLon: number;
}

export function pageImageKey(lang: string, namespace: string, apiTitle: string): string {
  return lang.trim().toLowerCase() + '|' + namespace.trim() + '|' + apiTitle.replace(/_/g, ' ').trim();
}

function clonePageImageRecord(record: PageImageRecord): PageImageRecord {
  return {
    lang: record.lang,
    namespace: record.namespace,
    apiTitle: record.apiTitle,
    imageName: record.imageName,
    description: record.description,
    timeSpentSec: record.timeSpentSec,
    geoLat: record.geoLat,
    geoLon: record.geoLon,
  };
}

export class PageImageStore {
  private records: Map<string, PageImageRecord> = new Map<string, PageImageRecord>();

  constructor(initial: PageImageRecord[] = []) {
    this.loadRecords(initial);
  }

  insertPageImage(pageImage: PageImageRecord): void {
    const key = pageImageKey(pageImage.lang, pageImage.namespace, pageImage.apiTitle);
    this.records.set(key, clonePageImageRecord(pageImage));
  }

  getAllPageImages(): PageImageRecord[] {
    const out: PageImageRecord[] = [];
    this.records.forEach((value) => {
      out.push(clonePageImageRecord(value));
    });
    return out;
  }

  findItemsBy(lang: string, namespace: string, apiTitle: string): PageImageRecord[] {
    const found = this.records.get(pageImageKey(lang, namespace, apiTitle));
    return found ? [clonePageImageRecord(found)] : [];
  }

  deleteAll(): void {
    this.records.clear();
  }

  upsertForTimeSpent(
    lang: string,
    namespace: string,
    apiTitle: string,
    thumbUrl: string | null,
    description: string | null,
    timeSpent: number
  ): PageImageRecord {
    const items = this.findItemsBy(lang, namespace, apiTitle);
    if (items.length > 0) {
      const existing = items[0];
      existing.timeSpentSec += timeSpent;
      this.insertPageImage(existing);
      return clonePageImageRecord(existing);
    }
    const created: PageImageRecord = {
      lang,
      namespace,
      apiTitle,
      imageName: thumbUrl,
      description,
      timeSpentSec: timeSpent,
      geoLat: 0,
      geoLon: 0,
    };
    this.insertPageImage(created);
    return clonePageImageRecord(created);
  }

  upsertForMetadata(
    lang: string,
    namespace: string,
    apiTitle: string,
    imageName: string | null,
    description: string | null,
    geoLat: number | null,
    geoLon: number | null
  ): PageImageRecord {
    const lat = geoLat ?? 0;
    const lon = geoLon ?? 0;
    const items = this.findItemsBy(lang, namespace, apiTitle);
    if (items.length > 0) {
      const existing = items[0];
      existing.imageName = imageName;
      existing.description = description;
      existing.geoLat = lat;
      existing.geoLon = lon;
      this.insertPageImage(existing);
      return clonePageImageRecord(existing);
    }
    const created: PageImageRecord = {
      lang,
      namespace,
      apiTitle,
      imageName,
      description,
      timeSpentSec: 0,
      geoLat: lat,
      geoLon: lon,
    };
    this.insertPageImage(created);
    return clonePageImageRecord(created);
  }

  loadRecords(records: PageImageRecord[]): void {
    this.records.clear();
    for (const item of records) {
      this.insertPageImage(item);
    }
  }

  exportRecords(): PageImageRecord[] {
    return this.getAllPageImages();
  }
}
