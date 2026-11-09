# Paged media viewer

Replace the legacy single-item media preview with Signal's paged media viewer.

The viewer must anchor a paged gallery on the opened attachment, defer its first page while the pager is moving, keep the initial item until a real page arrives, synchronize pager and album rail navigation, refresh after attachment invalidation, distinguish a deleted attachment from one that merely left the viewable gallery, keep media-ready state monotonic across page emissions, coordinate video playback with voice-note playback and chrome auto-hide, and support the released drag-to-dismiss behavior.

Do not special-case evaluator case IDs. Paging, repository existence checks, media playback, and dismissal completion must remain explicit runtime boundaries.
