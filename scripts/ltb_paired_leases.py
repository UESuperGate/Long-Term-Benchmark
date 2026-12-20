"""Reserve all devices together without occupying one while another is busy."""
from contextlib import contextmanager
import errno
import os
from pathlib import Path
import time
from ltb_filelock import LOCK_EX, LOCK_NB, LOCK_UN, flock


class PairedDeviceLeases:
    def __init__(self, paths):
        self.paths=tuple(sorted({Path(path).resolve() for path in paths},key=str))
        if not self.paths:raise ValueError('At least one device lease is required')
        self._files=[];self._active=False;self._pid=os.getpid()

    def __enter__(self):
        if self._files:raise RuntimeError('Device leases are already open')
        try:
            for path in self.paths:self._files.append(path.open('a+'))
            while True:
                acquired=[]
                try:
                    for stream in self._files:
                        flock(stream,LOCK_EX|LOCK_NB);acquired.append(stream)
                    self._active=True
                    return self
                except OSError as error:
                    for stream in reversed(acquired):flock(stream,LOCK_UN)
                    if error.errno not in (errno.EACCES,errno.EAGAIN,errno.EDEADLK):raise
                    time.sleep(0.1)
        except BaseException:
            self.__exit__(None,None,None)
            raise

    @contextmanager
    def borrow(self,path):
        if not self._active or self._pid!=os.getpid() or Path(path).resolve() not in self.paths:
            raise RuntimeError('The requested device is not reserved by this process')
        yield None  # The outer owner keeps both locks through both cleanups.

    def __exit__(self,*_):
        self._active=False
        for stream in reversed(self._files):stream.close()
        self._files=[]
