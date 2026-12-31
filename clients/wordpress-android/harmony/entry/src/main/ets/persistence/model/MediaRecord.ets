/** FluxC MediaModel mirror. libs/fluxc/.../MediaModel.java:19 */
export type MediaUploadState =
  | 'QUEUED' | 'UPLOADING' | 'DELETING' | 'DELETED' | 'FAILED' | 'UPLOADED';

export interface MediaRecord {
  localId: number;
  localSiteId: number;
  mediaId: number;
  postId: number;
  authorId: number;
  guid: string;
  uploadDate: string;
  url: string;
  thumbnailUrl: string;
  fileName: string;
  filePath: string;
  fileExtension: string;
  mimeType: string;
  title: string;
  caption: string;
  description: string;
  alt: string;
  width: number;
  height: number;
  length: number;
  videoPressGuid: string;
  videoPressProcessingDone: number;
  uploadState: MediaUploadState;
  horizontalAlignment: number;
  verticalAlignment: number;
  featured: number;
  featuredInPost: number;
}

export function parseUploadState(raw: string | undefined): MediaUploadState {
  switch (raw) {
    case 'QUEUED':
    case 'UPLOADING':
    case 'DELETING':
    case 'DELETED':
    case 'FAILED':
    case 'UPLOADED':
      return raw;
    default:
      return 'UPLOADED';
  }
}