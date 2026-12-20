"""Cleanup failure injection: uninstall and absence checks stay independent."""
import unittest
from android_registration_entry import uninstall_owned_android_test_package


class Cleanup(unittest.TestCase):
    def check_case(self, *, stop_error=False, uninstall_error=False, listed='package:android\n', acknowledged=True):
        calls=[]
        def command(*values):
            calls.append(values)
            if values[0]=='uninstall':
                if uninstall_error:raise RuntimeError('uninstall transport failed')
                return 'Success' if acknowledged else 'Failure'
            if values[1:3]==('am','force-stop'):
                if stop_error:raise RuntimeError('stop failed')
                return ''
            return listed
        result=uninstall_owned_android_test_package(command,'org.signal.fixture')
        self.assertEqual(calls,[('shell','am','force-stop','org.signal.fixture'),('uninstall','org.signal.fixture'),
                                ('shell','pm','list','packages')])
        return result

    def test_force_stop_failure_still_uninstalls(self):
        result=self.check_case(stop_error=True)
        self.assertTrue(result['absenceVerified']);self.assertTrue(result['uninstalled'])

    def test_uninstall_failure_still_checks_and_refuses_a_remaining_package(self):
        result=self.check_case(uninstall_error=True,listed='package:android\npackage:org.signal.fixture\n')
        self.assertFalse(result['absenceVerified']);self.assertIn('cleanupError',result)

    def test_absence_can_be_verified_after_an_unacknowledged_uninstall(self):
        result=self.check_case(acknowledged=False)
        self.assertTrue(result['uninstalled']);self.assertIn('uninstallResponseError',result)

    def test_empty_or_error_package_list_never_counts_as_absence(self):
        for listed in ['', 'Error: package service unavailable', 'package:android\nError: incomplete list']:
            with self.subTest(listed=listed):
                result=self.check_case(listed=listed)
                self.assertFalse(result['absenceVerified']);self.assertIn('cleanupError',result)


if __name__=='__main__':unittest.main()
