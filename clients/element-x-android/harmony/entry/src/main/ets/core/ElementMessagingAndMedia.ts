// Ported from io.element.android.{features.poll, features.preferences, features.share, libraries.eventformatter, libraries.mediapickers, libraries.mediaplayer, libraries.mediaupload, libraries.mediaviewer, libraries.textcomposer}
// Source boundary: Element X Android v0.5.0 (5a2d19f7f25f).

export interface PollOptionDraft {
  id: string;
  text: string;
  votes: number;
}

export interface PollDraftState {
  question: string;
  kind: 'disclosed' | 'undisclosed';
  options: PollOptionDraft[];
  maxSelections: number;
}

export function validatePollDraft(poll: PollDraftState): string | null {
  if (!poll.question.trim()) {
    return 'Enter a poll question';
  }
  const nonEmpty = poll.options.filter((opt: PollOptionDraft) => opt.text.trim().length > 0);
  if (nonEmpty.length < 2) {
    return 'Add at least two poll options';
  }
  return null;
}

export interface MediaUploadValidation {
  allowed: boolean;
  reason: string;
  mimeType: string;
}

export function validateMediaUpload(mimeType: string, sizeBytes: number, maxBytes: number = 100 * 1024 * 1024): MediaUploadValidation {
  const cleanMime = mimeType.trim().toLowerCase();
  if (!cleanMime || !cleanMime.includes('/')) {
    return { allowed: false, reason: 'Invalid MIME type', mimeType: cleanMime };
  }
  if (sizeBytes <= 0 || sizeBytes > maxBytes) {
    return { allowed: false, reason: 'Media exceeds upload size limit', mimeType: cleanMime };
  }
  return { allowed: true, reason: '', mimeType: cleanMime };
}

export interface TextComposerSnapshot {
  text: string;
  replyToEventId: string;
  editEventId: string;
  mentions: string[];
}

export function extractMatrixMentions(body: string): string[] {
  const matches = body.match(/@[a-zA-Z0-9._=-]+:[a-zA-Z0-9.-]+/g);
  if (!matches) {
    return [];
  }
  const unique: string[] = [];
  matches.forEach((m: string) => {
    if (!unique.includes(m)) {
      unique.push(m);
    }
  });
  return unique;
}

export function formatTimelineEventSummary(sender: string, msgtype: string, body: string): string {
  const who = sender.trim() || 'Unknown';
  if (msgtype === 'm.image') {
    return who + ' sent an image';
  }
  if (msgtype === 'm.audio') {
    return who + ' sent a voice message';
  }
  if (msgtype === 'm.file') {
    return who + ' sent a file';
  }
  return who + ': ' + body.trim();
}
