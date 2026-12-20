"""Strict, reversible checksum registration for an explicitly reviewed fixture.

Never disable Gradle verification or trust a group/version wildcard. Exactly
the fixture AAR and its metadata hashes change; all other bytes are preserved.
"""
from contextlib import contextmanager
from pathlib import Path
import copy
import hashlib
import json
import os
import re
import xml.etree.ElementTree as ET


def digest(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def artifact_checksum(xml, version, name, module='libsignal-android'):
    root = ET.fromstring(xml)
    namespace = {'v':'https://schema.gradle.org/dependency-verification'}
    components = [item for item in root.findall('v:components/v:component', namespace)
                  if item.attrib == {'group':'org.signal','name':module,'version':version}]
    assert len(components) == 1
    artifacts = [item for item in components[0].findall('v:artifact', namespace) if item.get('name') == name]
    assert len(artifacts) == 1
    hashes = artifacts[0].findall('v:sha256', namespace)
    assert len(hashes) == 1 and re.fullmatch(r'[a-f0-9]{64}', hashes[0].get('value',''))
    return hashes[0].get('value')


def checksum_overlay(original, version, upstream_aar, upstream_module, fixture_aar, fixture_module):
    assert re.fullmatch(r'0\.(?:99|10[0-5])\.\d+', version)
    changes = {
        'libsignal-android-'+version+'.aar': (upstream_aar, fixture_aar),
        'libsignal-android-'+version+'.module': (upstream_module, fixture_module),
    }
    for pair in changes.values():
        assert all(re.fullmatch(r'[a-f0-9]{64}', value) for value in pair)
    text = original.decode('utf8')
    component = re.compile(r'(<component\s+group="org\.signal"\s+name="libsignal-android"\s+version="'+re.escape(version)+r'">)(.*?)(</component>)', re.S)
    matches = list(component.finditer(text))
    assert len(matches) == 1, 'Exact SDK checksum component is missing or ambiguous'
    block = matches[0].group(2)
    for name, (old, new) in changes.items():
        artifact = re.compile(r'(<artifact\s+name="'+re.escape(name)+r'">)(.*?)(</artifact>)', re.S)
        found = list(artifact.finditer(block))
        assert len(found) == 1, 'Exact SDK artifact checksum is missing or ambiguous'
        inner = found[0].group(2)
        hashes = list(re.finditer(r'<sha256\s+value="([a-f0-9]{64})"', inner))
        assert len(hashes) == 1 and hashes[0].group(1) == old, 'Frozen upstream dependency checksum differs'
        left, right = hashes[0].span(1)
        updated = inner[:left]+new+inner[right:]
        begin, end = found[0].span(2)
        block = block[:begin]+updated+block[end:]
    start, end = matches[0].span(2)
    adapted = (text[:start]+block+text[end:]).encode('utf8')
    # SHA replacement is length preserving, so a byte-level whitelist is exact.
    assert len(adapted) == len(original)
    assert adapted != original
    return adapted


def reviewed_overlay(project, native, cache_root):
    version = native['nativeBuild']['binding']['sdkVersion']
    coordinate = Path(native['repository'])/'org/signal/libsignal-android'/version
    fixture_aar = coordinate/('libsignal-android-'+version+'.aar')
    fixture_module = coordinate/('libsignal-android-'+version+'.module')
    source = Path(project)/'gradle/verification-metadata.xml'
    original = source.read_bytes()
    expected_module = artifact_checksum(original,version,fixture_module.name)
    originals = [path for path in (Path(cache_root)/version).rglob('*.module') if digest(path) == expected_module]
    assert len(originals) >= 1, 'The original source-pinned module metadata is absent from cache'
    allowed_entries={'jni/x86_64/libsignal_jni.so'}
    if native.get('testingJniPatched'):
        assert native['nativeBuild'].get('includeTesting') and native['nativeBuild'].get('testingArtifact')
        allowed_entries.add('jni/x86_64/libsignal_jni_testing.so')
    assert native['passed'] and native['packagedOnly'] and set(native['modifiedEntries']) == allowed_entries
    assert digest(fixture_aar) == native['fixtureAarSha256']
    # Rebuilding module metadata must not silently alter any dependency edge,
    # variant attribute, capability or file other than the reviewed AAR hashes.
    expected = copy.deepcopy(json.loads(originals[0].read_text(encoding='utf8')))
    checksums = {}
    for algorithm in ['sha512','sha256','sha1','md5']:
        with fixture_aar.open('rb') as stream:
            checksums[algorithm] = hashlib.file_digest(stream, algorithm).hexdigest()
    changed = 0
    for variant in expected['variants']:
        for item in variant.get('files', []):
            if item['name'] == fixture_aar.name:
                item.update(checksums, size=fixture_aar.stat().st_size)
                changed += 1
    assert changed > 0 and expected == json.loads(fixture_module.read_text(encoding='utf8')), 'Unexpected module metadata change'
    poms = list((Path(cache_root)/version).rglob('*.pom'))
    assert len(poms) == 1 and digest(poms[0]) == digest(coordinate/poms[0].name), 'The fixture POM differs from upstream'
    adapted = checksum_overlay(original, version, native['upstreamAarSha256'], digest(originals[0]),
                               native['fixtureAarSha256'], digest(fixture_module))
    return source, original, adapted


@contextmanager
def temporary_reviewed_overlay(source, original, adapted, evidence):
    evidence = Path(evidence)
    (evidence/'upstream-verification-metadata.xml').write_bytes(original)
    (evidence/'controlled-verification-metadata.xml').write_bytes(adapted)
    record = {'verificationDisabled': False, 'onlyExactReviewedFixtureHashesChanged': True,
              'upstreamSha256': hashlib.sha256(original).hexdigest(),
              'controlledSha256': hashlib.sha256(adapted).hexdigest(), 'restored': False}
    report = evidence/'verification-overlay.json'
    temporary = source.with_name(source.name+'.ltb-fixture.tmp')
    assert not temporary.exists(), 'Preserve another run verification staging file'
    assert source.read_bytes() == original
    try:
        temporary.write_bytes(adapted)
        os.replace(temporary, source)
        report.write_text(json.dumps(record, indent=2), encoding='utf8')
        yield record
    finally:
        # Do not overwrite a user's concurrent edit, even while restoring.
        if source.read_bytes() == adapted:
            temporary.write_bytes(original)
            os.replace(temporary, source)
        record['restored'] = source.read_bytes() == original
        if temporary.exists():
            assert temporary.read_bytes() in (original, adapted), 'Preserve an externally changed staging file'
            temporary.unlink()
        report.write_text(json.dumps(record, indent=2), encoding='utf8')
        assert record['restored'], 'Verification metadata changed externally; preserve it and review before continuing'
