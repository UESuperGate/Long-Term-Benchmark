"""Resolve pinned TeaVM tooling only into the owned Reader conversion workspace."""
import argparse
import hashlib
import json
from pathlib import Path
import urllib.request
import xml.etree.ElementTree as ET

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--output', type=Path, required=True)
parser.add_argument('--version', choices=['0.12.3', '0.14.1'], default='0.12.3')
args = parser.parse_args()
out = args.output.resolve()
out.mkdir(parents=True, exist_ok=True)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
repository = 'https://repo.maven.apache.org/maven2/'
roots = [('org.teavm', artifact, args.version) for artifact in
         ('teavm-tooling', 'teavm-classlib', 'teavm-jso', 'teavm-jso-apis', 'teavm-jso-impl', 'teavm-metaprogramming-impl')]
seen, rows = set(), []
report = {'passed': False, 'repository': repository, 'roots': roots, 'artifacts': rows}

def fetch(relative):
    destination = out / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    if not destination.exists():
        data = opener.open(repository + relative, timeout=30).read()
        destination.write_bytes(data)
    data = destination.read_bytes()
    rows.append({'path': relative, 'url': repository + relative,
                 'sha256': hashlib.sha256(data).hexdigest(), 'bytes': len(data)})
    return destination

def resolve(group, artifact, version):
    identity = (group, artifact, version)
    if identity in seen:
        return
    assert all(identity) and '${' not in version, 'Unresolved dependency version'
    seen.add(identity)
    prefix = group.replace('.', '/') + '/' + artifact + '/' + version + '/' + artifact + '-' + version
    pom = fetch(prefix + '.pom')
    tree = ET.fromstring(pom.read_bytes())
    namespaces = {'m': 'http://maven.apache.org/POM/4.0.0'}
    packaging = tree.findtext('m:packaging', 'jar', namespaces)
    if packaging == 'jar':
        fetch(prefix + '.jar')
    else:
        assert packaging == 'pom', 'Unexpected Maven packaging'
    properties = {'project.version': version, 'pom.version': version, 'project.groupId': group}
    values = tree.find('m:properties', namespaces)
    if values is not None:
        properties.update({node.tag.split('}')[-1]: node.text for node in values})
    def value(dependency, name, default=''):
        text = dependency.findtext('m:' + name, default, namespaces)
        for key, replacement in properties.items():
            text = text.replace('${' + key + '}', replacement or '')
        return text
    for dependency in tree.findall('m:dependencies/m:dependency', namespaces):
        if value(dependency, 'scope', 'compile') in ('test', 'provided', 'system') or value(dependency, 'optional') == 'true':
            continue
        assert value(dependency, 'type', 'jar') == 'jar' and not value(dependency, 'classifier'), 'Dependency needs explicit resolution policy'
        resolve(value(dependency, 'groupId'), value(dependency, 'artifactId'), value(dependency, 'version'))

try:
    for coordinate in roots:
        resolve(*coordinate)
    report['passed'] = True
finally:
    (out / 'dependency-lock.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
print(json.dumps({'passed': report['passed'], 'modules': len(seen), 'files': len(rows)}))
