import { MediaViewerPageOwner } from '../feature/MediaViewerPageOwner';

let mountedOwner: MediaViewerPageOwner | undefined = undefined;

export function registerMediaViewerPageOwner(owner: MediaViewerPageOwner): void { mountedOwner = owner; }
export function currentMediaViewerPageOwner(): MediaViewerPageOwner | undefined { return mountedOwner; }
