"""Windows must reject duplicate fixture listeners, including SO_REUSEADDR peers."""
from http.server import ThreadingHTTPServer
import os
import socket


class ExclusiveThreadingHTTPServer(ThreadingHTTPServer):
    def server_bind(self):
        if os.name == 'nt':
            self.allow_reuse_address = False
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()
