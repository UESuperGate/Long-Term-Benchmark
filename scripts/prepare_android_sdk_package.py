"""Install an official Android SDK package in the workspace, verifying repository hashes."""
from pathlib import Path
import argparse, hashlib, json, shutil, urllib.request, xml.etree.ElementTree as ET, zipfile

ROOT = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser()
p.add_argument('--package', required=True)
p.add_argument('--sdk', type=Path, required=True)
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
sdk = a.sdk.resolve()
assert sdk.is_relative_to(ROOT.parent / '.tools')
out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
base = 'https://dl.google.com/android/repository/'
with opener.open(base + 'repository2-3.xml', timeout=90) as response: raw = response.read()
(out / 'repository.xml').write_bytes(raw)
document = ET.fromstring(raw)
for node in document.iter(): node.tag = node.tag.split('}')[-1]
package = next(x for x in document.findall('remotePackage') if x.attrib['path'] == a.package)
archives = package.findall('archives/archive')
archive = next(x for x in archives if x.findtext('host-os') in (None, 'windows'))
complete = archive.find('complete'); url = complete.findtext('url')
assert url and '://' not in url and '..' not in url
checksum = complete.find('checksum'); algorithm = checksum.attrib.get('type', 'sha1')
archive_path = out / Path(url).name
if not archive_path.exists():
    with opener.open(base + url, timeout=120) as response, archive_path.open('wb') as file: shutil.copyfileobj(response, file)
assert archive_path.stat().st_size == int(complete.findtext('size'))
assert hashlib.new(algorithm, archive_path.read_bytes()).hexdigest() == checksum.text.strip()
destination = sdk.joinpath(*a.package.split(';')).resolve()
assert destination.is_relative_to(sdk) and not destination.exists(), destination
destination.mkdir(parents=True)
with zipfile.ZipFile(archive_path) as archive_file:
    for item in archive_file.infolist():
        parts = Path(item.filename).parts[1:]
        if not parts: continue
        target = destination.joinpath(*parts).resolve()
        assert target.is_relative_to(destination)
        if item.is_dir(): target.mkdir(parents=True, exist_ok=True)
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(archive_file.read(item))
receipt = {'package': a.package, 'path': str(destination), 'url': base + url,
           'checksumAlgorithm': algorithm, 'checksum': checksum.text.strip(),
           'sha256': hashlib.sha256(archive_path.read_bytes()).hexdigest(), 'passed': True}
(out / 'receipt.json').write_text(json.dumps(receipt, indent=2) + '\n')
print(json.dumps(receipt))
