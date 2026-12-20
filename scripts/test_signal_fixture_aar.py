"""The upstream loader prefers testing JNI: bind both real artifacts precisely."""
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile
from prepare_signal_native_fixture_maven import rewrite_aar, JNI, TESTING_JNI

WORK=Path(__file__).resolve().parents[1]/'work'


class ExactNativePackaging(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix='ltb-fixture-aar-',dir=WORK)
        self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)
        self.entries={JNI:b'original production',TESTING_JNI:b'original testing',
            'classes.jar':b'unchanged JVM API',
            'jni/arm64-v8a/libsignal_jni.so':b'unchanged ARM production',
            'jni/arm64-v8a/libsignal_jni_testing.so':b'unchanged ARM testing'}
        self.original=self.root/'original.aar'
        with ZipFile(self.original,'w') as archive:
            for name,data in self.entries.items():archive.writestr(name,data)
        self.production=self.root/'libsignal_jni.so';self.production.write_bytes(b'\x7fELF production fixture')
        self.testing=self.root/'libsignal_jni_testing.so';self.testing.write_bytes(b'\x7fELF real testing superset')

    def test_both_artifacts_are_distinct_and_every_other_entry_is_unchanged(self):
        output=self.root/'both.aar'
        records=rewrite_aar(self.original,self.production,output,self.testing)
        self.assertEqual({row['path'] for row in records if row['changed']},{JNI,TESTING_JNI})
        with ZipFile(output) as archive:
            self.assertEqual(archive.read(JNI),self.production.read_bytes())
            self.assertEqual(archive.read(TESTING_JNI),self.testing.read_bytes())
            self.assertNotEqual(archive.read(JNI),archive.read(TESTING_JNI))
            for name,data in self.entries.items():
                if name not in (JNI,TESTING_JNI):self.assertEqual(archive.read(name),data)

    def test_historical_production_only_mode_does_not_silently_replace_testing(self):
        output=self.root/'production-only.aar'
        records=rewrite_aar(self.original,self.production,output)
        self.assertEqual([row['path'] for row in records if row['changed']],[JNI])
        with ZipFile(output) as archive:self.assertEqual(archive.read(TESTING_JNI),self.entries[TESTING_JNI])

    def test_missing_testing_entry_cannot_claim_a_complete_loader_adapter(self):
        missing=self.root/'missing.aar'
        with ZipFile(missing,'w') as archive:archive.writestr(JNI,b'production only')
        with self.assertRaisesRegex(AssertionError,'Ambiguous native library entries'):
            rewrite_aar(missing,self.production,self.root/'rejected.aar',self.testing)


if __name__=='__main__':unittest.main()
