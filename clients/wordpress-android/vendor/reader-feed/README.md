# Reader tag conversion

Original WordPress methods remain byte-for-byte in WordPressReaderSlug.java. TeaVM0.14.1 produces a standalone module, with scoped complete classlib sources and patches under classlib-patches. The current generated module matches330 retained actual Android system URI/regex outputs. This is a component reference, not full Reader or Vanilla acceptance. The ordinary JVM has one retained platform difference: its default ASCII whitespace drops NBSP, while Android's Unicode whitespace converts it to a dash.

Build: `python clients/wordpress-android/vendor/reader-feed/build.py --evidence <new directory> --android-reference <retained actual native-reference.json>`. Uses host2048MiB gate, javac128/JVM256, one CPU15, BelowNormal and reader-host lock; no SDK/device use. The reference's330 decoded UTF16 inputs must match exactly in order. JVM comparison and all differences are retained separately; success requires actual Android equality. Failed v1/v4, deferred v2 and the original native-v8 CRLF harness failure remain archived.

Android17 libcore Pattern at4ebfb391ee0109d16abe6e2bc965724b940928c5 documents that Unicode character classes are always used and that `\s` is Unicode White_Space. The complete25-code-point property is bound to Unicode15.1 PropList, rather than an NBSP special case. Full primary sources and SHA256 records are in `_sources/wordpress-parallel-android-pattern-20261217-v1`; exact binding is in classlib-patches/patch-boundary.json.

Original/modified source hashes, exact patches, GPL-2.0 and Apache-2.0 distribution notices are retained.
