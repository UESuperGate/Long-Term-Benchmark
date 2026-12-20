"""Pin the real TinyMCE 4 engine for Gutenberg's existing Classic block adapter."""
import base64, hashlib, io, json, pathlib, tarfile, urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[1]
out=ROOT/'audits/native_dependency_migration_20261210/wordpress-classic-dependency-v1'
out.mkdir(parents=True,exist_ok=False)
with urllib.request.urlopen('https://registry.npmjs.org/tinymce/4.9.11',timeout=60) as response: metadata=json.load(response)
assert metadata['version']=='4.9.11'
with urllib.request.urlopen(metadata['dist']['tarball'],timeout=120) as response: package=response.read()
algorithm,digest=metadata['dist']['integrity'].split('-',1)
assert algorithm=='sha512' and base64.b64encode(hashlib.sha512(package).digest()).decode()==digest
(out/'package.tgz').write_bytes(package)
target=ROOT/'_sources/wordpress-classic-tinymce-4.9.11'
target.mkdir(exist_ok=False)
files=[]
with tarfile.open(fileobj=io.BytesIO(package),mode='r:gz') as archive:
    for member in archive:
        if not member.isfile():continue
        path=pathlib.PurePosixPath(member.name)
        assert path.parts[0]=='package' and '..' not in path.parts
        relative=pathlib.Path(*path.parts[1:]);file=target/relative
        assert file.resolve().is_relative_to(target.resolve())
        file.parent.mkdir(parents=True,exist_ok=True);data=archive.extractfile(member).read();file.write_bytes(data)
        files.append({'path':relative.as_posix(),'sha256':hashlib.sha256(data).hexdigest()})
report={'passed':True,'agentResult':False,'package':'tinymce','version':'4.9.11','source':metadata['dist']['tarball'],'integrity':metadata['dist']['integrity'],'sha256':hashlib.sha256(package).hexdigest(),'license':metadata.get('license'),'files':files,'scope':'Web platform dependency for the pinned Gutenberg Classic block; not a replacement claim for complete native Aztec parity.'}
(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({k:v for k,v in report.items() if k!='files'}))
