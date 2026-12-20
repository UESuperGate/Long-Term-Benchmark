"""Download verified official Windows tools for private Matrix vendor services."""
import argparse,hashlib,json,pathlib,re,shutil,urllib.request,zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1];TOOLS=ROOT.parent/'.tools'
p=argparse.ArgumentParser();p.add_argument('component',choices=['go','postgres']);a=p.parse_args()
op=urllib.request.build_opener(urllib.request.ProxyHandler({}))
def get(url):return op.open(urllib.request.Request(url,headers={'User-Agent':'LongTermBenchmarkMigration/1.0'}),timeout=90)
if a.component=='go':
    with get('https://go.dev/dl/?mode=json') as response:versions=json.load(response)
    version=next(v for v in versions if v['stable']);entry=next(v for v in version['files'] if v['os']=='windows' and v['arch']=='amd64' and v['kind']=='archive')
    name=entry['filename'];expected=entry['sha256'];url='https://go.dev/dl/'+name;directory=TOOLS/entry['version']
else:
    name='postgresql-17.12-4-windows-x64-binaries.zip';url='https://get.enterprisedb.com/postgresql/'+name
    with get(url+'.sha256') as response:checksum=response.read().decode()
    expected=re.search(r'\b[0-9a-fA-F]{64}\b',checksum).group().lower();directory=TOOLS/'postgresql-17.12-4'
archive=TOOLS/name
if not archive.exists():
    partial=archive.with_suffix('.download')
    with get(url) as response,partial.open('wb') as output:shutil.copyfileobj(response,output,1024*1024)
    partial.rename(archive)
with archive.open('rb') as stream:actual=hashlib.file_digest(stream,'sha256').hexdigest()
assert actual==expected,'Official checksum mismatch'
directory.mkdir(exist_ok=False)
with zipfile.ZipFile(archive) as package:
    assert all((directory/member.filename).resolve().is_relative_to(directory.resolve()) for member in package.infolist())
    package.extractall(directory)
report={'component':a.component,'url':url,'officialSha256':expected,'actualSha256':actual,'bytes':archive.stat().st_size,'directory':str(directory),'verified':True,'agentResult':False}
(TOOLS/(a.component+'-matrix-service-tools.json')).write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
