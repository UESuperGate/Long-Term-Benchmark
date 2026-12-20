"""Cross-platform advisory locks. Windows uses a real blocking byte-range lock."""
from __future__ import annotations

import errno
import os
import time
from pathlib import Path

if os.name != "nt":
    from fcntl import LOCK_EX, LOCK_NB, LOCK_SH, LOCK_UN, flock
else:
    import msvcrt

    LOCK_SH, LOCK_EX, LOCK_NB, LOCK_UN = 1, 2, 4, 8

    def flock(file, operation: int) -> None:
        fd = file if isinstance(file, int) else file.fileno()
        if operation & LOCK_SH:
            raise NotImplementedError("shared locks are not used by benchmark runners")
        if not operation & (LOCK_EX | LOCK_UN):
            raise ValueError(f"unsupported lock operation: {operation}")
        position = os.lseek(fd, 0, os.SEEK_CUR)
        try:
            while True:
                os.lseek(fd, 0, os.SEEK_SET)
                try:
                    msvcrt.locking(fd, msvcrt.LK_UNLCK if operation & LOCK_UN else msvcrt.LK_NBLCK, 1)
                    return
                except OSError as error:
                    if operation & (LOCK_NB | LOCK_UN) or error.errno not in (errno.EACCES, errno.EDEADLK, errno.EAGAIN):
                        raise
                    time.sleep(0.1)
        finally:
            os.lseek(fd, position, os.SEEK_SET)


def lock_path(name: str) -> Path:
    """All processes share one host lock namespace, independent of TEMP/TMPDIR."""
    root = Path(os.environ.get("LOCALAPPDATA", str(Path.home() / "AppData/Local"))) / "LongTermBenchmark/locks" if os.name == "nt" else Path("/tmp")
    root.mkdir(parents=True, exist_ok=True)
    return root / Path(name).name
