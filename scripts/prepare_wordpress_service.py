"""Fetch pinned official WordPress/MariaDB packages for private integration."""
import argparse,concurrent.futures,hashlib,json,pathlib,urllib.request,zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'prepared':False,'agentResult':False,'packages':[]};(out/'prepare-source.py').write_bytes(pathlib.Path(__file__).read_bytes());cache=ROOT.parent/'.tools/downloads';cache.mkdir(exist_ok=True)
def request(url):return urllib.request.build_opener(urllib.request.ProxyHandler({})).open(urllib.request.Request(url,headers={'User-Agent':'Long-Term-Benchmark/1.0'}),timeout=90)
packages=[{'name':'wordpress-7.2','url':'https://wordpress.org/wordpress-7.2.zip','checksumUrl':'https://wordpress.org/wordpress-7.2.zip.sha1','algorithm':'sha1','target':ROOT/'_sources/integration-services/wordpress-7.2'},
 {'name':'mariadb-11.8.10','url':'https://archive.mariadb.org/mariadb-11.8.10/winx64-packages/mariadb-11.8.10-winx64.zip','checksumUrl':'https://archive.mariadb.org/mariadb-11.8.10/winx64-packages/sha256sums.txt','algorithm':'sha256','target':ROOT.parent/'.tools/mariadb-11.8.10'}]
def fetch(package):
 name=package['url'].rsplit('/',1)[1];archive=cache/name
 with request(package['checksumUrl']) as response:published=response.read().decode()
 (out/(package['name']+'-published-checksum.txt')).write_text(published)
 expected=published.strip().split()[0] if package['algorithm']=='sha1' else next(line.split()[0] for line in published.splitlines() if line.rstrip().endswith(name))
 if not archive.exists():
  with request(package['url']) as response,archive.with_suffix('.part').open('wb') as stream:
   while chunk:=response.read(1024*1024):stream.write(chunk)
  archive.with_suffix('.part').replace(archive)
 with archive.open('rb') as stream:actual=hashlib.file_digest(stream,package['algorithm']).hexdigest()
 assert actual==expected,'Official checksum mismatch: '+name
 with archive.open('rb') as stream:sha256=hashlib.file_digest(stream,'sha256').hexdigest()
 return package,archive,{'name':package['name'],'url':package['url'],'checksumUrl':package['checksumUrl'],'publishedChecksumVerified':True,'checksumAlgorithm':package['algorithm'],'sha256':sha256,'bytes':archive.stat().st_size}
try:
 with concurrent.futures.ThreadPoolExecutor(2) as pool:downloads=list(pool.map(fetch,packages))
 for package,archive,record in downloads:
  target=package['target'].resolve();assert target.is_relative_to(ROOT.parent.resolve()) and not target.exists();target.mkdir(parents=True)
  with zipfile.ZipFile(archive) as bundle:
   for entry in bundle.infolist():
    relative=pathlib.PurePosixPath(entry.filename.replace('\\','/'));assert not relative.is_absolute() and not any(part in ['.','..'] or ':' in part for part in relative.parts)
    parts=relative.parts[1:]
    if not parts:continue
    destination=target.joinpath(*parts);assert destination.resolve().is_relative_to(target)
    if entry.is_dir():destination.mkdir(parents=True,exist_ok=True)
    else:destination.parent.mkdir(parents=True,exist_ok=True);destination.write_bytes(bundle.read(entry))
  record['destination']=str(target);report['packages'].append(record)
 report['prepared']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report,indent=2))
