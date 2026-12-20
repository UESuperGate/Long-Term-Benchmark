"""Exact checksum registration and restoration under real failure paths."""
from pathlib import Path
import tempfile
import unittest
from signal_fixture_verification import checksum_overlay, temporary_reviewed_overlay
WORK = Path(__file__).resolve().parents[1]/'work'


class ExactVerificationOverlay(unittest.TestCase):
    def setUp(self):
        self.original = ('''<?xml version="1.0"?>
<verification-metadata><configuration><verify-metadata>true</verify-metadata></configuration>
<components><component group="org.signal" name="libsignal-android" version="0.103.0">
<artifact name="libsignal-android-0.103.0.aar"><sha256 value="'''+('a'*64)+'''"/></artifact>
<artifact name="libsignal-android-0.103.0.module"><sha256 value="'''+('b'*64)+'''"/></artifact>
</component><component group="unrelated" name="module" version="1"><artifact name="keep.jar"><sha256 value="'''+('a'*64)+'''"/></artifact></component></components></verification-metadata>''').encode()
        self.adapted = checksum_overlay(self.original,'0.103.0','a'*64,'b'*64,'c'*64,'d'*64)

    def test_only_two_exact_checksum_values_change(self):
        self.assertEqual(self.adapted.count(b'c'*64),1)
        self.assertEqual(self.adapted.count(b'd'*64),1)
        self.assertEqual(self.adapted.count(b'a'*64),1)
        self.assertEqual(self.adapted.replace(b'c'*64,b'a'*64).replace(b'd'*64,b'b'*64),self.original)
        with self.assertRaises(AssertionError):
            checksum_overlay(self.original,'0.103.0','e'*64,'b'*64,'c'*64,'d'*64)

    def test_build_failure_restores_original_file_and_cleans_staging(self):
        with tempfile.TemporaryDirectory(prefix='ltb-verification-', dir=WORK) as directory:
            root=Path(directory);source=root/'verification-metadata.xml';source.write_bytes(self.original)
            with self.assertRaisesRegex(RuntimeError,'controlled failure'):
                with temporary_reviewed_overlay(source,self.original,self.adapted,root):
                    self.assertEqual(source.read_bytes(),self.adapted)
                    raise RuntimeError('controlled failure')
            self.assertEqual(source.read_bytes(),self.original)
            self.assertFalse(source.with_name(source.name+'.ltb-fixture.tmp').exists())

    def test_concurrent_user_edit_is_preserved_and_fails_restoration(self):
        with tempfile.TemporaryDirectory(prefix='ltb-verification-', dir=WORK) as directory:
            root=Path(directory);source=root/'verification-metadata.xml';source.write_bytes(self.original)
            with self.assertRaisesRegex(AssertionError,'changed externally'):
                with temporary_reviewed_overlay(source,self.original,self.adapted,root):
                    source.write_bytes(b'concurrent user edit')
            self.assertEqual(source.read_bytes(),b'concurrent user edit')


if __name__=='__main__':unittest.main()
