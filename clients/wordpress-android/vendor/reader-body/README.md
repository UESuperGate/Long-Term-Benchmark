# Original Reader body conversion

WordPressReaderBody.java retains formatPostContentForWebView and appendMappedColors
method bodies unchanged from WordPress23.7. Java platform dependencies are explicit
inputs: actual RTL analysis, theme colors/margin/font, display/gallery state, CSS URL
and selected script URLs. The complete original CSS/gallery/background processing
and HTML shell are converted with TeaVM0.14.1, without a hand-written replacement.
The random gallery class number alone is normalized in cross-runtime comparisons.
64 independent JVM executions of the original method match generated JS output.

The excerpt export calls unchanged Utils3.10.0 HtmlUtils.fastStripHtml binary method,
then the original ReaderPost Java trim. Its TextUtils.isEmpty leaf adapter contains
no HTML logic. It matches all295 independent actual Android excerpt vectors.
The source tag resolves to b9f9192d943f36d1fe888b195d9c001e037a7335; its original
README states dual MIT/GPL licensing and is packaged with the WordPress GPL license.
The CommonsText/class-library exception notices are shared with reader-title.

Runtime artifacts and source map are in core/vendor/WordPressReaderBody.js; exact
provenance, all inputs and failedv2 conversion remain recorded. Title and excerpt
are separate source methods and must not replace each other.

Native Bidi source uses public OS ICU ubidi_setPara with UBIDI_DEFAULT_LTR and reports
its runtime ICU version. x86_64 and arm64 link/ABI checks pass, but actual Harmony
Bidi/HTML runtime execution remains pending. The helper is not default linked.

This does not replace the original Jsoup removeInlineStyles/getPostContent pipeline,
image/iframe/gallery rewriting, private-image interception, OS resources/persistence
or complete Reader UI/actions. Those stages remain explicit migration work.
