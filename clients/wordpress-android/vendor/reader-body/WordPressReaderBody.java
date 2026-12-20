/* Original WordPress Android 23.7 renderer method bodies, GPL-2.0.
 * Explicit platform inputs replace Android resource/provider/Bidi assembly.
 * No hand-written CSS/HTML or regular-expression substitute.
 */
import java.util.Arrays;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Random;
import java.util.Set;
import org.teavm.jso.JSExport;

public final class WordPressReaderBody {
    private boolean mUseSansSerifForContent;
    private boolean rtl;
    private CssProvider mCssProvider;
    private ResourceVars mResourceVars;
    private static final class CssProvider {
        String url;
        String getCssUrl() { return url; }
    }
    private static final class ResourceVars {
        int mMarginMediumPx;
        String mTextColor, mGreyMediumDarkStr, mGreyExtraLightStr,
               mGreyDisabledStr, mGreyLightStr, mLinkColorStr;
    }
    private boolean isRTL(String content) {
        // Caller must provide actual native Bidi analysis of this same HTML.
        return rtl;
    }
    @JSExport
    public static String wordPressReaderPrepareBody(String content) {
        // Original removeInlineStyles and getPostContent URL adjustment.
        // This is Jsoup body-fragment serialization, not an HTML sanitizer.
        if (content.length() != 0) {
            try {
                content = org.jsoup.Jsoup.parseBodyFragment(content)
                    .getAllElements().removeAttr("style").select("body").html();
            } catch (Exception ignored) {
                // Preserve the source fallback exactly.
            }
        }
        return content.replace("src=\"//", "src=\"http://");
    }
    @JSExport
    public static String wordPressReaderHtml4Text(String raw) {
        return org.apache.commons.text.StringEscapeUtils.unescapeHtml4(raw);
    }
    @JSExport
    public static String wordPressReaderExcerptText(String raw) {
        // Call the unchanged original Utils3.10 binary method, followed by
        // ReaderPost.fromJson's Java trim. No title or body-parser substitute.
        return org.wordpress.android.util.HtmlUtils.fastStripHtml(raw).trim();
    }
    @JSExport
    public static String wordPressReaderBodyShell(String content, String cssUrl,
            boolean rtl, boolean tiledGallery, boolean wideDisplay, boolean sansSerif,
            int marginPx, String textColor, String greyMediumDark, String greyExtraLight,
            String greyDisabled, String greyLight, String linkColor, String scriptUrls) {
        WordPressReaderBody renderer = new WordPressReaderBody();
        renderer.rtl = rtl;
        renderer.mUseSansSerifForContent = sansSerif;
        renderer.mCssProvider = new CssProvider();
        renderer.mCssProvider.url = cssUrl;
        ResourceVars resources = new ResourceVars();
        resources.mMarginMediumPx = marginPx;
        resources.mTextColor = textColor;
        resources.mGreyMediumDarkStr = greyMediumDark;
        resources.mGreyExtraLightStr = greyExtraLight;
        resources.mGreyDisabledStr = greyDisabled;
        resources.mGreyLightStr = greyLight;
        resources.mLinkColorStr = linkColor;
        renderer.mResourceVars = resources;
        Set<String> scripts = new LinkedHashSet<>();
        // Internal adapter accepts well-formed URL strings separated by LF;
        // URL validation/selection remains the original upstream pipeline.
        if (!scriptUrls.isEmpty()) scripts.addAll(Arrays.asList(scriptUrls.split("\n", -1)));
        return renderer.formatPostContentForWebView(content, scripts, tiledGallery, wideDisplay);
    }
    private String formatPostContentForWebView(final String content, final Set<String> jsToInject,
                                               boolean hasTiledGallery, boolean isWideDisplay) {
        final boolean renderAsTiledGallery = hasTiledGallery && isWideDisplay;

        // unique CSS class assigned to the gallery elements for easy selection
        final String galleryOnlyClass = "gallery-only-class" + new Random().nextInt(1000);

        @SuppressWarnings("StringBufferReplaceableByString")
        String str;
        if (isRTL(content)) {
            str = "<!DOCTYPE html><html dir='rtl' lang=''><head><meta charset='UTF-8' />";
        } else {
            str = "<!DOCTYPE html><html><head><meta charset='UTF-8' />";
        }

        StringBuilder sbHtml = new StringBuilder(str);

        // title isn't necessary, but it's invalid html5 without one
        sbHtml.append("<title>Reader Post</title>")
              .append("<link rel=\"stylesheet\" type=\"text/css\"\n"
                      + "          href=\"" + mCssProvider.getCssUrl() + "\">");
        // https://developers.google.com/chrome/mobile/docs/webview/pixelperfect
        sbHtml.append("<meta name='viewport' content='width=device-width, initial-scale=1'>")
              .append("<style type='text/css'>");
        appendMappedColors(sbHtml);

        String contentFontFamily = mUseSansSerifForContent ? "sans-serif" : "'Noto Serif', serif";
              // force font style and 1px margin from the right to avoid elements being cut off
        sbHtml.append(" body.reader-full-post__story-content { font-family: ")
              .append(contentFontFamily)
              .append("; ")
              .append("font-weight: 400; ")
              .append("font-size: 16px; margin: 0px; padding: 0px; margin-right: 1px; }")
              .append(" p, div, li { line-height: 1.6em; font-size: 100%; }")
              .append(" body, p, div { max-width: 100% !important; word-wrap: break-word; }")
              // set line-height, font-size but not for .tiled-gallery divs when rendering as tiled
              // gallery as those will be handled with the .tiled-gallery rules bellow.
              .append(" p, div" + (renderAsTiledGallery ? ":not(." + galleryOnlyClass + ")" : "")
                      + ", li { line-height: 1.6em; font-size: 100%; }")
              .append(" h1, h2, h3 { line-height: 1.6em; }")
              // Counteract pre-defined height/width styles, expect for:
              // 1. Story blocks, which set their own mobile-friendly size we shouldn't override.
              // 2. The tiled-gallery divs when rendering as tiled gallery, as those will be handled
              // with the .tiled-gallery rules below.
              .append(" p, div:not(.wp-story-container.*)" + (renderAsTiledGallery ? ":not(.tiled-gallery.*)" : "")
                      + ", dl, table { width: auto !important; height: auto !important; }")
              // make sure long strings don't force the user to scroll horizontally
              .append(" body, p, div, a { word-wrap: break-word; }")
              // change horizontal line color
              .append(" .reader-full-post__story-content hr { background-color: transparent; ")
              .append("border-color: var(--color-neutral-50); }")
              // use a consistent top/bottom margin for paragraphs, with no top margin for the first one
              .append(" p { margin-top: ").append(mResourceVars.mMarginMediumPx).append("px;")
              .append(" margin-bottom: ").append(mResourceVars.mMarginMediumPx).append("px; }")
              .append(" p:first-child { margin-top: 0px; }")
              // add background color, fontsize and padding to pre blocks, and wrap the text
              // so the user can see full block.
              .append(" pre { word-wrap: break-word; white-space: pre-wrap; ")
              .append(" background-color: var(--color-neutral-20);")
              .append(" padding: ").append(mResourceVars.mMarginMediumPx).append("px; ")
              .append(" line-height: 1.2em; font-size: 14px; }")
              // add a left border to blockquotes
              .append(" .reader-full-post__story-content blockquote { color: var(--color-neutral-0); ")
              .append(" padding-left: 32px; ")
              .append(" margin-left: 0px; ")
              .append(" border-left: 3px solid var(--color-neutral-50); }")
              // show links in the same color they are elsewhere in the app
              .append(" a { text-decoration: none; color: var(--main-link-color); }")
              // make sure images aren't wider than the display, strictly enforced for images without size
              .append(" img { max-width: 100%; width: auto; height: auto; }")
              .append(" img.size-none { max-width: 100% !important; height: auto !important; }")
              // center large/medium images, provide a small bottom margin, and add a background color
              // so the user sees something while they're loading
              .append(" img.size-full, img.size-large, img.size-medium {")
              .append(" display: block; margin-left: auto; margin-right: auto;")
              .append(" background-color: var(--color-neutral-0);")
              .append(" margin-bottom: ").append(mResourceVars.mMarginMediumPx).append("px; }");

        if (renderAsTiledGallery) {
            // tiled-gallery related styles
            sbHtml
                    .append(".tiled-gallery {")
                    .append(" clear:both;")
                    .append(" overflow:hidden;}")
                    .append(".tiled-gallery img {")
                    .append(" margin:2px !important;}")
                    .append(".tiled-gallery .gallery-group {")
                    .append(" float:left;")
                    .append(" position:relative;}")
                    .append(".tiled-gallery .tiled-gallery-item {")
                    .append(" float:left;")
                    .append(" margin:0;")
                    .append(" position:relative;")
                    .append(" width:inherit;}")
                    .append(".tiled-gallery .gallery-row {")
                    .append(" position: relative;")
                    .append(" left: 50%;")
                    .append(" -webkit-transform: translateX(-50%);")
                    .append(" -moz-transform: translateX(-50%);")
                    .append(" transform: translateX(-50%);")
                    .append(" overflow:hidden;}")
                    .append(".tiled-gallery .tiled-gallery-item a {")
                    .append(" background:transparent;")
                    .append(" border:none;")
                    .append(" color:inherit;")
                    .append(" margin:0;")
                    .append(" padding:0;")
                    .append(" text-decoration:none;")
                    .append(" width:auto;}")
                    .append(".tiled-gallery .tiled-gallery-item img,")
                    .append(".tiled-gallery .tiled-gallery-item img:hover {")
                    .append(" background:none;")
                    .append(" border:none;")
                    .append(" box-shadow:none;")
                    .append(" max-width:100%;")
                    .append(" padding:0;")
                    .append(" vertical-align:middle;}")
                    .append(".tiled-gallery-caption {")
                    .append(" background:#eee;")
                    .append(" background:rgba( 255,255,255,0.8 );")
                    .append(" color:#333;")
                    .append(" font-size:13px;")
                    .append(" font-weight:400;")
                    .append(" overflow:hidden;")
                    .append(" padding:10px 0;")
                    .append(" position:absolute;")
                    .append(" bottom:0;")
                    .append(" text-indent:10px;")
                    .append(" text-overflow:ellipsis;")
                    .append(" width:100%;")
                    .append(" white-space:nowrap;}")
                    .append(".tiled-gallery .tiled-gallery-item-small .tiled-gallery-caption {")
                    .append(" font-size:11px;}")
                    .append(".widget-gallery .tiled-gallery-unresized {")
                    .append(" visibility:hidden;")
                    .append(" height:0px;")
                    .append(" overflow:hidden;}")
                    .append(".tiled-gallery .tiled-gallery-item img.grayscale {")
                    .append(" position:absolute;")
                    .append(" left:0;")
                    .append(" top:0;}")
                    .append(".tiled-gallery .tiled-gallery-item img.grayscale:hover {")
                    .append(" opacity:0;}")
                    .append(".tiled-gallery.type-circle .tiled-gallery-item img {")
                    .append(" border-radius:50% !important;}")
                    .append(".tiled-gallery.type-circle .tiled-gallery-caption {")
                    .append(" display:none;")
                    .append(" opacity:0;}");
        }

        // see http://codex.wordpress.org/CSS#WordPress_Generated_Classes
        sbHtml
                .append(" .wp-caption img { margin-top: 0px; margin-bottom: 0px; }")
                .append(" .wp-caption .wp-caption-text {")
                .append(" font-size: smaller; line-height: 1.2em; margin: 0px;")
                .append(" text-align: center;")
                .append(" padding: ").append(mResourceVars.mMarginMediumPx).append("px; ")
                .append(" color: var(--color-neutral-0); }")
                // attribution for Discover posts
                .append(" div#discover { ")
                .append(" margin-top: ").append(mResourceVars.mMarginMediumPx).append("px;")
                .append(" font-family: sans-serif;")
                .append(" }")
                // horizontally center iframes
                .append(" iframe { display: block; margin: 0 auto; }")
                // hide forms, form-related elements, legacy RSS sharing links and other ad-related content
                // http://bit.ly/2FUTvsP
                .append(" form, input, select, button textarea { display: none; }")
                .append(" div.feedflare { display: none; }")
                .append(" .sharedaddy, .jp-relatedposts, .mc4wp-form, .wpcnt, ")
                .append(" .OUTBRAIN, .adsbygoogle { display: none; }")
                .append(" figure { display: block; margin-inline-start: 0px; margin-inline-end: 0px; }")
                .append("</style>");

        // add a custom CSS class to (any) tiled gallery elements to make them easier selectable for various rules
        final List<String> classAmendRegexes = Arrays.asList(
                "(tiled-gallery) ([\\s\"\'])",
                "(gallery-row) ([\\s\"'])",
                "(gallery-group) ([\\s\"'])",
                "(tiled-gallery-item) ([\\s\"'])");
        String contentCustomised = content;

        // removes background-color property from original content
        contentCustomised = contentCustomised.replaceAll("\\s*(background-color)\\s*:\\s*.+?\\s*;\\s*", "");

        for (String classToAmend : classAmendRegexes) {
            contentCustomised = contentCustomised.replaceAll(classToAmend, "$1 " + galleryOnlyClass + "$2");
        }

        for (String jsUrl : jsToInject) {
            sbHtml.append("<script src=\"").append(jsUrl).append("\" type=\"text/javascript\" async></script>");
        }

        sbHtml.append("</head><body class=\"reader-full-post reader-full-post__story-content\">")
              .append(contentCustomised)
              .append("</body></html>");

        return sbHtml.toString();
    }

    private void appendMappedColors(StringBuilder sb) {
        sb.append(" :root { ")
          .append("--color-text: ").append(mResourceVars.mTextColor).append("; ")
          .append("--color-neutral-0: ").append(mResourceVars.mGreyMediumDarkStr).append("; ")
          .append("--color-neutral-5: ").append(mResourceVars.mGreyExtraLightStr).append("; ")
          .append("--color-neutral-10: ").append(mResourceVars.mGreyDisabledStr).append("; ")
          .append("--color-neutral-20: ").append(mResourceVars.mGreyExtraLightStr).append("; ")
          .append("--color-neutral-50: ").append(mResourceVars.mGreyLightStr).append("; ")
          .append("--color-neutral-70: ").append(mResourceVars.mTextColor).append("; ")
          .append("--main-link-color: ").append(mResourceVars.mLinkColorStr).append("; ")
          .append("} ");
    }

}
