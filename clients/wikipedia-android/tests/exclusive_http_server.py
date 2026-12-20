"""Own exactly one HTTP listener; Windows SO_REUSEADDR must never share a port."""
import hashlib
import http.server
import os
from pathlib import Path
import socket

SOURCE_SHA256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

class ExclusiveHttpServer(http.server.ThreadingHTTPServer):
    allow_reuse_address=False
    allow_reuse_port=False

    def server_bind(self):
        if os.name=='nt':self.socket.setsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE,1)
        super().server_bind()
