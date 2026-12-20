"""Own only newly created credential inputs; never replace preexisting data.

Secrets remain in memory or their explicitly requested staging file. Reports use
digests and ownership/cleanup booleans, never the credential bytes.
"""
import hashlib
from pathlib import Path
import re


class HostPasswordStage:
    def __init__(self, source, destination):
        self.source, self.path = Path(source), Path(destination)
        value = self.source.read_bytes()
        assert 0 < len(value) <= 1024, 'Invalid credential fixture size'
        self.digest = hashlib.sha256(value).hexdigest()
        self.created = False
        self.before = None
        self.attempted = False

    def probe(self):
        if not self.path.exists():
            return None
        if self.path.is_symlink() or not self.path.is_file() or self.path.stat().st_size > 1024:
            raise RuntimeError('Credential staging path contains preexisting non-fixture data')
        return hashlib.sha256(self.path.read_bytes()).hexdigest()

    def stage(self):
        self.before = self.probe()
        self.attempted = True
        if self.before is not None:
            if self.before != self.digest:
                raise RuntimeError('Preexisting credential stage differs; refusing to overwrite')
            return
        with self.path.open('xb') as handle:
            self.created = True
            handle.write(self.source.read_bytes())
            handle.flush()
        assert self.probe() == self.digest, 'New host credential stage did not verify'

    def close(self):
        if not self.attempted:
            return {'sourceSha256': self.digest, 'createdByThisRun': False, 'removed': False,
                    'absenceVerified': False, 'untouched': True, 'cleanupVerified': True}
        current = self.probe()
        if self.created and current is not None:
            if current != self.digest:
                raise RuntimeError('New credential stage changed; refusing to remove mismatched data')
            self.path.unlink()
            current = self.probe()
        preserved = not self.created and current == self.before
        verified = (self.created and current is None) or preserved
        assert verified, 'Credential staging cleanup did not verify'
        return {'sourceSha256': self.digest, 'createdByThisRun': self.created,
                'preexistingIdentical': self.before == self.digest,
                'preexistingPreserved': preserved, 'removed': self.created and current is None,
                'absenceVerified': self.created and current is None, 'cleanupVerified': verified}


class DevicePasswordStage:
    def __init__(self, command, source, destination='/data/local/tmp/wordpress-application-password.txt'):
        self.command, self.source = command, Path(source)
        assert re.fullmatch(r'/data/local/tmp/[A-Za-z0-9_.-]+', destination), 'Invalid device credential staging path'
        self.path = destination
        value = self.source.read_bytes()
        assert 0 < len(value) <= 1024, 'Invalid credential fixture size'
        self.digest = hashlib.sha256(value).hexdigest()
        self.created = False
        self.before = None
        self.attempted = False

    def probe(self):
        # Only an ASCII-named direct child of the fixed temporary directory is accepted.
        raw = self.command('shell', 'sh', '-c',
                           'if [ -f ' + self.path + ' ]; then sha256sum ' + self.path +
                           '; elif [ -e ' + self.path + ' ]; then echo non-file; else echo absent; fi').strip()
        if raw == 'absent':
            return None
        match = re.fullmatch(r'([a-fA-F0-9]{64})\s+/?[A-Za-z0-9/_.-]+', raw)
        if not match:
            raise RuntimeError('Could not verify device credential staging ownership')
        return match[1].lower()

    def stage(self):
        self.before = self.probe()
        self.attempted = True
        if self.before is not None:
            if self.before != self.digest:
                raise RuntimeError('Preexisting device credential stage differs; refusing to overwrite')
            return
        # Created is set before transfer so an interrupted/failed transfer still
        # enters cleanup, which may remove only a fully matching credential file.
        self.created = True
        self.command('file', 'send', str(self.source), self.path)
        assert self.probe() == self.digest, 'New device credential stage did not verify'
        self.command('shell', 'chmod', '644', self.path)

    def close(self):
        if not self.attempted:
            return {'sourceSha256': self.digest, 'createdByThisRun': False, 'removed': False,
                    'absenceVerified': False, 'untouched': True, 'cleanupVerified': True}
        current = self.probe()
        if self.created and current is not None:
            if current != self.digest:
                raise RuntimeError('New device credential stage changed; refusing to remove mismatched data')
            self.command('shell', 'rm', self.path)
            current = self.probe()
        preserved = not self.created and current == self.before
        verified = (self.created and current is None) or preserved
        assert verified, 'Device credential staging cleanup did not verify'
        return {'sourceSha256': self.digest, 'createdByThisRun': self.created,
                'preexistingIdentical': self.before == self.digest,
                'preexistingPreserved': preserved, 'removed': self.created and current is None,
                'absenceVerified': self.created and current is None, 'cleanupVerified': verified}
