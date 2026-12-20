import { ReaderPostDocument } from './ReaderPost';
import { wordPressReaderTitleText } from './vendor/WordPressReaderTitle';
import { wordPressReaderExcerptText, wordPressReaderBodyShell, wordPressReaderPrepareBody } from './vendor/WordPressReaderBody';

export interface ReaderPostSource {title:string;excerpt:string;sourceContent:string;usesExcerpt:boolean;}
// Transport DTO stays complete/raw; these are the original Reader model's
// projections, distinct from Stats' always-Jsoup title and from body preparation.
export function readerPostSource(post:ReaderPostDocument):ReaderPostSource {
  const excerpt=wordPressReaderExcerptText(post.excerpt);
  const usesExcerpt=post.jetpack&&post.useExcerpt&&excerpt.length>0;
  return {title:wordPressReaderTitleText(post.rawTitle),excerpt,
    sourceContent:usesExcerpt?excerpt:post.content,usesExcerpt};
}
export interface ReaderShellResources {
  cssUrl:string;rtlOrMixed:boolean;tiledGallery:boolean;wideDisplay:boolean;sansSerif:boolean;
  marginPx:number;textColor:string;greyMediumDark:string;greyExtraLight:string;
  greyDisabled:string;greyLight:string;linkColor:string;scriptUrls:string[];
}
// Caller supplies the already prepared original body pipeline and actual
// platform resource/Bidi values. This does not silently omit those stages.
export function readerHtmlShell(preparedContent:string,resources:ReaderShellResources):string {
  return wordPressReaderBodyShell(preparedContent,resources.cssUrl,resources.rtlOrMixed,
    resources.tiledGallery,resources.wideDisplay,resources.sansSerif,resources.marginPx,
    resources.textColor,resources.greyMediumDark,resources.greyExtraLight,resources.greyDisabled,
    resources.greyLight,resources.linkColor,resources.scriptUrls.join('\n'));
}

// Source stage preceding Discover attribution and media transformations.
export function readerPostBodyStage(post:ReaderPostDocument):string {
  return wordPressReaderPrepareBody(readerPostSource(post).sourceContent);
}
