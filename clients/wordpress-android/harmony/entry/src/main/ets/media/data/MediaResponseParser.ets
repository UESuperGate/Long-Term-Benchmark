import { MediaRecord, parseUploadState } from '../../persistence/model/MediaRecord';

function unescapeHtml(text: string): string {
  return text.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"').replace(/&#39;/g, "'");
}

function thumbnailFromWpCom(thumbs: Record<string, Object> | undefined): string {
  if (thumbs === undefined) {
    return '';
  }
  const std = thumbs['fmt_std'];
  if (typeof std === 'string' && std.length > 0) {
    return std;
  }
  const thumb = thumbs['thumbnail'];
  return typeof thumb === 'string' ? thumb : '';
}

export function mapWpComMediaObject(raw: Record<string, Object>, localSiteId: number): MediaRecord {
  const status = raw['status'];
  const uploadState = status === 'deleted' ? 'DELETED' : 'UPLOADED';
  const thumbs = raw['thumbnails'] as Record<string, Object> | undefined;
  const fileName = typeof raw['file'] === 'string' ? raw['file'] : '';
  return {
    localId: 0,
    localSiteId,
    mediaId: Number(raw['ID'] ?? raw['id'] ?? 0),
    postId: Number(raw['post_ID'] ?? raw['post'] ?? 0),
    authorId: Number(raw['author_ID'] ?? raw['author'] ?? 0),
    guid: String(raw['guid'] ?? raw['GUID'] ?? ''),
    uploadDate: String(raw['date'] ?? raw['date_gmt'] ?? ''),
    url: String(raw['URL'] ?? raw['url'] ?? ''),
    thumbnailUrl: thumbnailFromWpCom(thumbs),
    fileName,
    filePath: '',
    fileExtension: String(raw['extension'] ?? ''),
    mimeType: String(raw['mime_type'] ?? raw['mime-type'] ?? ''),
    title: unescapeHtml(String(raw['title'] ?? '')),
    caption: unescapeHtml(String(raw['caption'] ?? '')),
    description: unescapeHtml(String(raw['description'] ?? '')),
    alt: unescapeHtml(String(raw['alt'] ?? '')),
    width: Number(raw['width'] ?? 0),
    height: Number(raw['height'] ?? 0),
    length: Number(raw['length'] ?? 0),
    videoPressGuid: String(raw['videopress_guid'] ?? ''),
    videoPressProcessingDone: Number(raw['videopress_processing_done'] ?? 0),
    uploadState: parseUploadState(uploadState),
    horizontalAlignment: 0,
    verticalAlignment: 0,
    featured: 0,
    featuredInPost: 0
  };
}

export function mapWpV2MediaObject(raw: Record<string, Object>, localSiteId: number): MediaRecord {
  const mime = String(raw['mime_type'] ?? '');
  const details = raw['media_details'] as Record<string, Object> | undefined;
  const sizes = details?.['sizes'] as Record<string, Object> | undefined;
  let thumb = '';
  if (sizes !== undefined) {
    const medium = sizes['medium'] as Record<string, Object> | undefined;
    const thumbnail = sizes['thumbnail'] as Record<string, Object> | undefined;
    thumb = String(medium?.['source_url'] ?? thumbnail?.['source_url'] ?? '');
  }
  const title = raw['title'] as Record<string, Object> | undefined;
  const caption = raw['caption'] as Record<string, Object> | undefined;
  const description = raw['description'] as Record<string, Object> | undefined;
  const alt = raw['alt_text'] as string | undefined;
  const fileName = typeof raw['slug'] === 'string' ? String(raw['slug']) : '';
  const guidObj = raw['guid'] as Record<string, Object> | undefined;
  const guidRendered = guidObj !== undefined ? String(guidObj['rendered'] ?? '') : '';
  const guidLink = String(raw['link'] ?? '');
  const guidValue = guidRendered.length > 0 ? guidRendered : guidLink;
  const mapped: MediaRecord = {
    localId: 0,
    localSiteId,
    mediaId: Number(raw['id'] ?? 0),
    postId: Number(raw['post'] ?? 0),
    authorId: Number(raw['author'] ?? 0),
    guid: guidValue,
    uploadDate: String(raw['date_gmt'] ?? raw['date'] ?? ''),
    url: String(raw['source_url'] ?? raw['link'] ?? ''),
    thumbnailUrl: thumb,
    fileName,
    filePath: '',
    fileExtension: fileName.includes('.') ? fileName.split('.').pop() ?? '' : '',
    mimeType: mime,
    title: unescapeHtml(String(title?.['rendered'] ?? '')),
    caption: unescapeHtml(String(caption?.['rendered'] ?? '')),
    description: unescapeHtml(String(description?.['rendered'] ?? '')),
    alt: unescapeHtml(String(alt ?? '')),
    width: Number(details?.['width'] ?? 0),
    height: Number(details?.['height'] ?? 0),
    length: 0,
    videoPressGuid: '',
    videoPressProcessingDone: 0,
    uploadState: 'UPLOADED',
    horizontalAlignment: 0,
    verticalAlignment: 0,
    featured: 0,
    featuredInPost: 0
  };
  return mapped;
}

export function parseWpComMediaList(body: string, localSiteId: number): MediaRecord[] {
  const json = JSON.parse(body) as Record<string, Object>;
  const mediaField = json['media'];
  let list: Object[] = [];
  if (Array.isArray(mediaField)) {
    list = mediaField as Object[];
  }
  const result: MediaRecord[] = [];
  for (let i = 0; i < list.length; i++) {
    result.push(mapWpComMediaObject(list[i] as Record<string, Object>, localSiteId));
  }
  return result;
}

export function parseWpV2MediaList(body: string, localSiteId: number): MediaRecord[] {
  const list = JSON.parse(body) as Object[];
  const result: MediaRecord[] = [];
  if (!Array.isArray(list)) {
    return result;
  }
  for (let i = 0; i < list.length; i++) {
    result.push(mapWpV2MediaObject(list[i] as Record<string, Object>, localSiteId));
  }
  return result;
}