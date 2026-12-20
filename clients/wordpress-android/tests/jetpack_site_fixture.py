"""Route the private WordPress site's authenticated Jetpack read to a local fixture."""
from contextlib import contextmanager
import hashlib
from http.server import ThreadingHTTPServer
from pathlib import Path
import threading

from wordpress_jetpack_mock import JetpackMockStore, make_handler


class ConnectionFixture(JetpackMockStore):
    def __init__(self):
        super().__init__()
        self.reads = 0

    def connection_data(self):
        with self.lock:
            self.reads += 1
            return super().connection_data()


@contextmanager
def controlled_connection(private_site: Path, evidence: dict):
    fixture = ConnectionFixture()
    assert fixture.register({'registration_nonce': fixture.registration_nonce})[0] == 200
    assert fixture.authorize_complete()[0] == 200
    connected_account = fixture.wpcom_user['display_name']
    assert connected_account
    with ThreadingHTTPServer(('127.0.0.1', 0), make_handler(fixture)) as server:
        plugin_template = Path(__file__).with_name('jetpack_connection_fixture.php')
        plugin_source = plugin_template.read_text(encoding='utf8')
        port = server.server_address[1]
        target = private_site / 'wp-content/mu-plugins/ltb-jetpack-read-fixture.php'
        target.parent.mkdir(exist_ok=True)
        rendered = plugin_source.replace('__FIXTURE_PORT__', str(port)).encode('utf8')
        with target.open('xb') as file:
            file.write(rendered)
        evidence.update({'kind': 'wp-rest-authenticated-loopback-mock', 'port': port,
                         'fixtureTemplateSha256': hashlib.sha256(plugin_template.read_bytes()).hexdigest()})
        try:
            worker = threading.Thread(target=server.serve_forever, daemon=True)
            worker.start()
            try:
                yield fixture, connected_account
            finally:
                server.shutdown()
                worker.join()
        finally:
            target.unlink()
            evidence.update({'removed': True, 'connectionReads': fixture.reads})
