"""Make an isolated, source-audited local-service client; canonical app stays public."""
import argparse
import hashlib
import json
import pathlib
import re
import shutil

ROOT = pathlib.Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--output', type=pathlib.Path, required=True)
p.add_argument('--bundle', default='org.wikipedia.harmony.integration')
p.add_argument('--public-service', action='store_true')
p.add_argument('--local-origin', default='http://127.0.0.1:18765')
p.add_argument('--profile', choices=['first_version','later_ref','task04_base','task04_final'])
p.add_argument(
    '--readinglists-mock',
    default='',
    help='Loopback ReadingLists mock origin, e.g. http://127.0.0.1:18772 (mock_pass only)',
)
a = p.parse_args()
assert re.fullmatch(r'http://127\.0\.0\.1:\d+', a.local_origin), a.local_origin
assert not a.public_service or a.local_origin == 'http://127.0.0.1:18765', 'Public and custom loopback origins are exclusive'
assert a.bundle.startswith('org.wikipedia.harmony.integration') and all(c.isalnum() or c == '.' for c in a.bundle)
if a.readinglists_mock:
    assert re.fullmatch(r'http://(127\.0\.0\.1|10\.0\.2\.2|localhost):\d+', a.readinglists_mock), a.readinglists_mock
source = ROOT / 'clients/wikipedia-android/harmony'
target = a.output.resolve()
assert target.is_relative_to(ROOT / '_sources') and not target.exists()
shutil.copytree(source, target, ignore=shutil.ignore_patterns('build', '.hvigor', '.benchmark-build-receipt.json'))
changes = []

# These limits apply only to a newly prepared, unbuilt candidate. Existing
# receipts and frozen device subjects are never rewritten for resource policy.
build_config = target / 'hvigor/hvigor-config.json5'
original_config = build_config.read_bytes()
config = json.loads(original_config)
config['nodeOptions'] = {'maxOldSpaceSize': 768, 'maxSemiSpaceSize': 16}
config['execution'] = {'parallel': False, 'daemon': False}
build_config.write_text(json.dumps(config, indent=2) + '\n', encoding='utf8')
changes.append({
    'file': build_config.relative_to(target).as_posix(),
    'before': hashlib.sha256(original_config).hexdigest(),
    'after': hashlib.sha256(build_config.read_bytes()).hexdigest(),
    'kind': 'new-candidate-sdk-resource-limits',
})


def replace(relative, old, new):
    f = target / relative
    text = f.read_text(encoding='utf8')
    assert text.count(old) == 1, (relative, text.count(old))
    original = hashlib.sha256(f.read_bytes()).hexdigest()
    f.write_text(text.replace(old, new), encoding='utf8')
    changes.append({
        'file': relative,
        'before': original,
        'after': hashlib.sha256(f.read_bytes()).hexdigest(),
        'old': old,
        'new': new,
    })


replace('AppScope/app.json5', 'org.wikipedia.harmony.baseline', a.bundle)
# Bind every launcher target to this isolated package as well.
profile = target / 'entry/src/main/resources/base/profile/shortcuts_config.json'
original = hashlib.sha256(profile.read_bytes()).hexdigest()
profile.write_text(profile.read_text(encoding='utf8').replace('org.wikipedia.harmony.baseline', a.bundle), encoding='utf8')
changes.append({
    'file': profile.relative_to(target).as_posix(),
    'before': original,
    'after': hashlib.sha256(profile.read_bytes()).hexdigest(),
    'kind': 'launcher-bundle-binding',
})
if not a.public_service:
    replace(
        'entry/src/main/ets/core/MediaWikiOriginConfig.ts',
        "export const MEDIAWIKI_ORIGIN_OVERRIDE: string = '';",
        "export const MEDIAWIKI_ORIGIN_OVERRIDE: string = '" + a.local_origin + "';",
    )
if a.readinglists_mock:
    replace(
        'entry/src/main/ets/core/ReadingListOriginConfig.ts',
        "export const READING_LIST_ORIGIN_OVERRIDE: string = '';",
        f"export const READING_LIST_ORIGIN_OVERRIDE: string = '{a.readinglists_mock}';",
    )
if a.profile:
    relative='entry/src/main/ets/core/ProductProfileConfig.ts'
    text=(target/relative).read_text(encoding='utf8')
    match=re.search(r"PRODUCT_PROFILE_ID:\s*ProductProfileId\s*=\s*'([^']+)'",text)
    assert match, 'Product profile declaration missing'
    replace(relative,match.group(),match.group().replace("'"+match.group(1)+"'","'"+a.profile+"'"))
binding = {
    'agentResult': False,
    'origin': 'public Wikipedia services' if a.public_service else a.local_origin,
    'readingListsOrigin': a.readinglists_mock or None,
    'mockPassOnly': bool(a.readinglists_mock),
    'productProfile': a.profile,
    'fullSnapshotAccepted': False,
    'productionCodeIdentical': a.public_service and not a.readinglists_mock,
    'source': str(source),
    'changes': changes,
}
(target / 'integration-source-binding.json').write_text(json.dumps(binding, indent=2), encoding='utf8')
print(target)
