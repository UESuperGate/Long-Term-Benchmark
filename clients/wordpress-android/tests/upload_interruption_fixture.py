"""Pause one authenticated fixture upload in the private WordPress site before commit."""

from contextlib import contextmanager
import hashlib
import json
import time


@contextmanager
def hold_first_upload(site_root, evidence, name, payload, *, android_import=False, commit_on_release=False):
    marker = evidence / 'server-upload-entered'
    release = evidence / 'server-upload-release'
    plugin = site_root / 'wp-content/mu-plugins' / ('hold-' + name + '.php')
    source = '''<?php
add_filter('wp_upload_bits', function ($upload) {
    if (!is_array($upload) || !(@NAME_MATCH@)
        || hash('sha256', $upload['bits']) !== @DIGEST@) {
        return $upload;
    }
    $entered = @MARKER@;
    $release = @RELEASE@;
    $probe = @fopen($entered, 'x');
    if ($probe === false) {
        return $upload;
    }
    fwrite($probe, 'before-write:' . $upload['name']);
    fclose($probe);
    $deadline = microtime(true) + 45;
    do {
        clearstatcache(true, $release);
        if (is_file($release)) {
            return @RELEASE_RESULT@;
        }
        usleep(100000);
    } while (microtime(true) < $deadline);
    return 'Test upload interruption timed out';
});
'''
    for token, value in {
        'DIGEST': hashlib.sha256(payload).hexdigest(),
        'MARKER': marker.as_posix(),
        'RELEASE': release.as_posix(),
    }.items():
        source = source.replace('@' + token + '@', json.dumps(value))
    if android_import:
        assert name.endswith('.pdf')
        name_match = r"preg_match('/^wp-[0-9]{13}(?:-[0-9]+)?\.pdf$/D', $upload['name']) === 1"
    else:
        name_match = "$upload['name'] === " + json.dumps(name)
    release_result = '$upload' if commit_on_release else "'Test upload interrupted before commit'"
    source = source.replace('@NAME_MATCH@', name_match).replace('@RELEASE_RESULT@', release_result)
    with plugin.open('x', encoding='utf8') as file:
        file.write(source)
    try:
        (evidence / 'server-fixture.php').write_text(source, encoding='utf8')
        yield marker
    finally:
        try:
            release.touch()
        finally:
            plugin.unlink()


def wait_for_upload_request(marker):
    deadline = time.monotonic() + 25
    while time.monotonic() < deadline:
        if marker.exists():
            signal, _, filename = marker.read_text(encoding='utf8').partition(':')
            if signal == 'before-write' and filename:
                return filename
        time.sleep(0.2)
    raise AssertionError('The private site never observed the upload before commit')
