import errno
from pathlib import Path
import tempfile
import threading
import time
import unittest
from unittest.mock import patch
from ltb_filelock import LOCK_EX,LOCK_NB,LOCK_UN,flock
from ltb_paired_leases import PairedDeviceLeases


class Leases(unittest.TestCase):
    def setUp(self):
        root=Path(__file__).resolve().parents[1]/'work'
        self.temporary=tempfile.TemporaryDirectory(prefix='paired-device-leases-',dir=root)
        self.directory=Path(self.temporary.name).resolve()
        assert self.directory.is_relative_to(root.resolve())
        self.first=self.directory/'a.lock';self.second=self.directory/'b.lock'
    def tearDown(self):self.temporary.cleanup()
    def try_lock(self,path):
        with path.open('a+') as stream:
            try:flock(stream,LOCK_EX|LOCK_NB)
            except OSError as error:
                self.assertIn(error.errno,(errno.EACCES,errno.EAGAIN,errno.EDEADLK));return False
            flock(stream,LOCK_UN);return True
    def test_both_locks_and_borrow_survive_until_outer_cleanup(self):
        with PairedDeviceLeases([self.second,self.first,self.first]) as leases:
            self.assertEqual(len(leases.paths),2)
            self.assertFalse(self.try_lock(self.first));self.assertFalse(self.try_lock(self.second))
            with leases.borrow(self.second):pass
            self.assertFalse(self.try_lock(self.second))
            with self.assertRaises(RuntimeError):
                with leases.borrow(self.directory/'wrong.lock'):pass
        self.assertTrue(self.try_lock(self.first));self.assertTrue(self.try_lock(self.second))
        with self.assertRaises(RuntimeError):
            with leases.borrow(self.second):pass
    def test_waiting_for_second_never_holds_first(self):
        entered=threading.Event();release=threading.Event();errors=[]
        def reserve():
            try:
                with PairedDeviceLeases([self.first,self.second]):entered.set();release.wait(3)
            except BaseException as error:errors.append(error)
        with self.second.open('a+') as busy:
            flock(busy,LOCK_EX)
            worker=threading.Thread(target=reserve);worker.start()
            try:
                deadline=time.monotonic()+1
                available=False
                while time.monotonic()<deadline:
                    available=self.try_lock(self.first)
                    if available:break
                    time.sleep(.01)
                self.assertTrue(available);self.assertFalse(entered.is_set())
            finally:flock(busy,LOCK_UN)
        try:self.assertTrue(entered.wait(2))
        finally:release.set();worker.join(3)
        self.assertFalse(worker.is_alive());self.assertEqual(errors,[])
    def test_interrupted_wait_closes_partial_handles(self):
        with self.second.open('a+') as busy:
            flock(busy,LOCK_EX)
            try:
                with patch('ltb_paired_leases.time.sleep',side_effect=KeyboardInterrupt):
                    with self.assertRaises(KeyboardInterrupt):
                        with PairedDeviceLeases([self.first,self.second]):self.fail()
                self.assertTrue(self.try_lock(self.first))
            finally:flock(busy,LOCK_UN)
        self.assertTrue(self.try_lock(self.second))


if __name__=='__main__':unittest.main()
