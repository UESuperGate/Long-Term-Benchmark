"""Verify fixture port ownership without changing any preexisting service."""
import socket
import unittest

from cloud_account_fixture import cloud_account_fixture


SCENARIO = {'clientId': 'public-test', 'clientSecret': 'public-test',
            'accounts': [{'id': 1, 'username': 'public-test', 'password': 'public-test', 'sites': []}]}


class FixturePortOwnershipTests(unittest.TestCase):
    def test_live_fixture_refuses_second_reuse_listener(self):
        evidence = {}
        with cloud_account_fixture(SCENARIO, evidence) as service:
            port = int(service['origin'].rsplit(':', 1)[1])
            with socket.socket() as other:
                other.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
                with self.assertRaises(OSError):
                    other.bind(('127.0.0.1', port))
        self.assertTrue(evidence['serverStopped'])
        self.assertEqual(evidence['activeTokensAfterCleanup'], 0)

    def test_preexisting_reuse_listener_preserved_and_fixture_refused(self):
        with socket.socket() as existing:
            existing.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            existing.bind(('127.0.0.1', 0))
            existing.listen()
            port = existing.getsockname()[1]
            with self.assertRaises(OSError):
                with cloud_account_fixture(SCENARIO, {}, port=port):
                    self.fail('Fixture must not bind an occupied port')
            self.assertEqual(existing.getsockname()[1], port)
            self.assertEqual(existing.getsockopt(socket.SOL_SOCKET, socket.SO_ACCEPTCONN), 1)


if __name__ == '__main__':
    unittest.main()
