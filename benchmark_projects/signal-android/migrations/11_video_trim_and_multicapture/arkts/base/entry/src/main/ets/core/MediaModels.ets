export class TransformProperties {
  skipTransform: boolean;
  videoTrim: boolean;
  videoTrimStartTimeUs: number;
  videoTrimEndTimeUs: number;
  sentMediaQuality: number;
  mp4FastStart: boolean;
  videoMuted: boolean;

  constructor(
    skipTransform: boolean = false,
    videoTrim: boolean = false,
    videoTrimStartTimeUs: number = 0,
    videoTrimEndTimeUs: number = 0,
    sentMediaQuality: number = 0,
    mp4FastStart: boolean = false,
    videoMuted: boolean = false
  ) {
    this.skipTransform = skipTransform;
    this.videoTrim = videoTrim;
    this.videoTrimStartTimeUs = videoTrimStartTimeUs;
    this.videoTrimEndTimeUs = videoTrimEndTimeUs;
    this.sentMediaQuality = sentMediaQuality;
    this.mp4FastStart = mp4FastStart;
    this.videoMuted = videoMuted;
  }
}

export class Media {
  uri: string;
  contentType: string;
  date: number;
  width: number;
  height: number;
  size: number;
  duration: number;
  isBorderless: boolean;
  isVideoGif: boolean;
  bucketId: string | null;
  caption: string | null;
  transformProperties: TransformProperties | null;
  fileName: string | null;

  constructor(
    uri: string,
    contentType: string,
    width: number = 0,
    height: number = 0,
    size: number = 0,
    duration: number = 0,
    caption: string | null = null,
    isVideoGif: boolean = false,
    fileName: string | null = null
  ) {
    this.uri = uri;
    this.contentType = contentType;
    this.date = 0;
    this.width = width;
    this.height = height;
    this.size = size;
    this.duration = duration;
    this.isBorderless = false;
    this.isVideoGif = isVideoGif;
    this.bucketId = null;
    this.caption = caption;
    this.transformProperties = null;
    this.fileName = fileName;
  }

  copyWithCaption(caption: string | null): Media {
    return new Media(
      this.uri,
      this.contentType,
      this.width,
      this.height,
      this.size,
      this.duration,
      caption,
      this.isVideoGif,
      this.fileName
    );
  }
}

export class ContentTypeUtil {
  static isVideoType(contentType: string | null): boolean {
    return contentType !== null && contentType.startsWith('video/');
  }

  static isImageType(contentType: string | null): boolean {
    return contentType !== null && contentType.startsWith('image/');
  }

  static isGif(contentType: string | null): boolean {
    return contentType === 'image/gif';
  }

  static isDocumentType(contentType: string | null): boolean {
    return contentType === 'application/pdf' || contentType === 'application/octet-stream';
  }
}
