"""Temporary WordPress fatal-response metadata observer; no service behavior changes."""
import hashlib
from pathlib import Path
import secrets


class WordPressErrorObserver:
    def __init__(self, private_site, evidence):
        template = Path(__file__).with_name('fixtures') / 'WordPressErrorObserver.php'
        self.directory = Path(private_site).resolve() / 'wp-content/mu-plugins'
        self.directory.mkdir(exist_ok=True)
        self.path = self.directory / ('000-ltb-domain-errors-' + secrets.token_hex(8) + '.php')
        self.log = Path(evidence).resolve() / 'wordpress-error-locations.jsonl'
        # A PHP single-quoted literal keeps dollar signs in paths literal as well.
        literal = "'" + self.log.as_posix().replace("'", "\\'") + "'"
        self.content = template.read_text(encoding='utf8').replace('__AUDIT_LOG_PATH__', literal)
        with self.path.open('x', encoding='utf8') as handle:
            handle.write(self.content)
        self.digest = hashlib.sha256(self.path.read_bytes()).hexdigest()

    def close(self):
        assert self.path.parent.resolve() == self.directory.resolve()
        if self.path.exists():
            assert hashlib.sha256(self.path.read_bytes()).hexdigest() == self.digest, 'Observer file changed; preserve it for review'
            self.path.unlink()
        return not self.path.exists()
