"""Exclusive-listener entrypoint; reuse the unchanged real PHP/FastCGI facade."""
import http.server
from pathlib import Path
import runpy
from exclusive_http_server import ExclusiveHttpServer

http.server.ThreadingHTTPServer=ExclusiveHttpServer
runpy.run_path(str(Path(__file__).with_name('serve_mediawiki_fastcgi_adapter.py')),run_name='__main__')
