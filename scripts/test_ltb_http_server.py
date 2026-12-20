from http.server import BaseHTTPRequestHandler
import os
import socket
import unittest
from ltb_http_server import ExclusiveThreadingHTTPServer


@unittest.skipUnless(os.name == 'nt', 'Windows exclusive socket ownership')
class ExclusiveFixtureListener(unittest.TestCase):
    def test_second_reuse_listener_is_rejected(self):
        with ExclusiveThreadingHTTPServer(('127.0.0.1',0),BaseHTTPRequestHandler) as server:
            with socket.socket() as second:
                second.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
                with self.assertRaises(OSError):second.bind(server.server_address)
            self.assertEqual(server.socket.getsockopt(socket.SOL_SOCKET,socket.SO_ACCEPTCONN),1)

    def test_preserve_existing_reuse_listener(self):
        with socket.socket() as original:
            original.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
            original.bind(('127.0.0.1',0));original.listen()
            with self.assertRaises(OSError):
                ExclusiveThreadingHTTPServer(original.getsockname(),BaseHTTPRequestHandler)
            self.assertEqual(original.getsockopt(socket.SOL_SOCKET,socket.SO_ACCEPTCONN),1)


if __name__=='__main__':unittest.main()
