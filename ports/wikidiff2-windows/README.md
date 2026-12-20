# Windows private MediaWiki diff dependency

This adapter executes unchanged wikidiff2 1.14.1 C++ sources and the upstream InlineJSONFormatter. The pinned commit, compiler and SHA-256-verified official MSYS2 libthai/libdatrie packages are recorded by `scripts/prepare_wikidiff2_windows.py`.

The PHP function is a process boundary adapter, not a replacement diff algorithm or canned service response. The original MediaWiki revision access checks, revision storage, REST handler and response assembly remain unchanged. Input uses binary length prefixes; arguments never contain article text. The adapter accepts up to 16 MiB per revision and 1,000 context lines, and propagates failures.

This is a private integration-host adaptation. It does not replace Wikipedia's production server dependency and does not count as a migrated client capability. GNU GPL-2.0-or-later applies to the upstream wikidiff2 component; its full source and COPYING are retained in `_sources/wikidiff2-1.14.1`.
