"""Ownership and failure cleanup for credential input staging, without a device."""
import hashlib
from pathlib import Path
import secrets
import unittest

from password_staging import DevicePasswordStage, HostPasswordStage


class PasswordStagingTest(unittest.TestCase):
    def setUp(self):
        root = Path(__file__).resolve().parents[3] / 'work'
        self.folder = (root / ('wordpress-password-stage-test-' + secrets.token_hex(8))).resolve()
        assert self.folder.parent == root.resolve()
        self.folder.mkdir()
        self.source, self.destination = self.folder / 'source.txt', self.folder / 'destination.txt'
        self.source.write_bytes(b'public-test-fixture-only')

    def tearDown(self):
        # These are the two exact files created by this synthetic test only.
        for file in (self.source, self.destination):
            if file.exists():
                file.unlink()
        self.folder.rmdir()

    def test_new_host_file_is_removed_and_verified(self):
        stage = HostPasswordStage(self.source, self.destination)
        stage.stage()
        self.assertEqual(self.destination.read_bytes(), self.source.read_bytes())
        result = stage.close()
        self.assertTrue(result['createdByThisRun'] and result['removed'] and result['absenceVerified'])

    def test_identical_host_file_is_preserved_not_claimed_removed(self):
        self.destination.write_bytes(self.source.read_bytes())
        before = self.destination.stat().st_mtime_ns
        stage = HostPasswordStage(self.source, self.destination)
        stage.stage()
        result = stage.close()
        self.assertTrue(result['preexistingIdentical'] and result['preexistingPreserved'])
        self.assertFalse(result['createdByThisRun'] or result['removed'] or result['absenceVerified'])
        self.assertEqual(self.destination.stat().st_mtime_ns, before)

    def test_different_host_file_cannot_be_overwritten(self):
        self.destination.write_bytes(b'preexisting-unrelated-input')
        stage = HostPasswordStage(self.source, self.destination)
        with self.assertRaisesRegex(RuntimeError, 'refusing to overwrite'):
            stage.stage()
        self.assertTrue(stage.close()['preexistingPreserved'])
        self.assertEqual(self.destination.read_bytes(), b'preexisting-unrelated-input')

    def test_changed_new_host_file_cannot_be_deleted(self):
        stage = HostPasswordStage(self.source, self.destination)
        stage.stage()
        self.destination.write_bytes(b'changed-after-staging')
        with self.assertRaisesRegex(RuntimeError, 'refusing to remove'):
            stage.close()
        self.assertTrue(self.destination.exists())

    def fake_device(self, value=None, remove_fails=False):
        files = {} if value is None else {'/data/local/tmp/wordpress-application-password.txt': value}

        def command(*args):
            if args[:3] == ('shell', 'sh', '-c'):
                path = args[3].split('if [ -f ', 1)[1].split(' ];', 1)[0]
                return hashlib.sha256(files[path]).hexdigest() + '  ' + path if path in files else 'absent\n'
            if args[:2] == ('file', 'send'):
                files[args[3]] = Path(args[2]).read_bytes()
            elif args[:2] == ('shell', 'rm') and not remove_fails:
                files.pop(args[2], None)
            return ''

        return command, files

    def test_new_device_file_is_removed_and_failed_rm_is_detected(self):
        command, files = self.fake_device()
        stage = DevicePasswordStage(command, self.source)
        stage.stage()
        self.assertTrue(stage.close()['absenceVerified'])
        self.assertFalse(files)
        command, files = self.fake_device(remove_fails=True)
        stage = DevicePasswordStage(command, self.source)
        stage.stage()
        with self.assertRaisesRegex(AssertionError, 'cleanup did not verify'):
            stage.close()
        self.assertTrue(files)

    def test_unique_private_device_stage_and_unstarted_stage_cleanup(self):
        command, files = self.fake_device()
        stage = DevicePasswordStage(command, self.source, '/data/local/tmp/ltb-wp-media-testfixture')
        self.assertTrue(stage.close()['untouched'])
        stage.stage()
        self.assertTrue(stage.close()['absenceVerified'])
        self.assertFalse(files)
        with self.assertRaisesRegex(AssertionError, 'Invalid device'):
            DevicePasswordStage(command, self.source, '/data/local/tmp/../original')

    def test_preexisting_device_file_is_reused_or_refused_without_mutation(self):
        for value in (self.source.read_bytes(), b'preexisting-unrelated-input'):
            command, files = self.fake_device(value)
            stage = DevicePasswordStage(command, self.source)
            if value == self.source.read_bytes():
                stage.stage()
            else:
                with self.assertRaisesRegex(RuntimeError, 'refusing to overwrite'):
                    stage.stage()
            result = stage.close()
            self.assertTrue(result['preexistingPreserved'])
            self.assertFalse(result['removed'])
            self.assertEqual(files[stage.path], value)


if __name__ == '__main__':
    unittest.main()
