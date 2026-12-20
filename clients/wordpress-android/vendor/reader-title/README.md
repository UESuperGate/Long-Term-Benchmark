# WordPress Reader title conversion

This module preserves the Reader title path, separately from the Stats/Jsoup title codec.
Original WordPress Utils 3.10 calls Commons Text 1.10 HTML4 decoding and conditionally
Android Html.fromHtml(...).toString(). It is not a general HTML sanitizer or body renderer.

The generated ES2015 module contains the complete unchanged Android 17 TagSoup parser,
scanner and HTML schema at commit `2f796dab146419542a7d44da9035bb3853fd6361`
(tag `android-17.0.0_r1`), the real Commons Text decoder and the observable Android Html
text projection. Block breaks, image U+FFFC, whitespace handling and Java trim follow
Android source. Rich span drawing is outside this text-only contract.

TeaVM 0.14.1 performs conversion in a separate, bounded JVM. Exact dependency URLs,
digests, reference source, generated digest, and build evidence are in provenance.json.
The source Android SAX exception is class-aliased to avoid introducing host JDK private
serialization fields. The original Android InvalidParameterException body is adapted
only to the TeaVM class-library namespace/base type. The hidden API annotation is a
type-only compilation stub. Parser sources themselves are unchanged.

The v4 generated output matches all 295 independently collected actual Android title
vectors with zero differences. Earlier failed conversions remain in the audit directory.
This is host-generated-code parity against actual Android, not a native Harmony runtime
or complete Reader UI acceptance. Original Reader and Stats title methods differ on 32
of those inputs, so their codecs must remain separate.

Runtime artifact: harmony/entry/src/main/ets/core/vendor/WordPressReaderTitle.js.
Source map is retained. Distribution licenses/notices are packaged under
harmony/entry/src/main/resources/rawfile/licenses/wordpress-reader-title/.
