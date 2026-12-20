"""Pin the real MapLibre engine and upstream Wikipedia map styles."""
from pathlib import Path
import base64,hashlib,io,json,tarfile,urllib.request
ROOT=Path(__file__).resolve().parents[1]
VERSION='5.1.0'
def get(url):
 with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'LongTermBenchmarkMigration/1.0'}),timeout=90) as response:return response.read()
meta=json.loads(get('https://registry.npmjs.org/maplibre-gl/'+VERSION))
raw=get(meta['dist']['tarball']);kind,digest=meta['dist']['integrity'].split('-',1)
assert kind=='sha512' and base64.b64encode(hashlib.sha512(raw).digest()).decode()==digest
out=ROOT/'clients/wikipedia-android/harmony/entry/src/main/resources/rawfile/places';out.mkdir(parents=True,exist_ok=True)
items=[]
with tarfile.open(fileobj=io.BytesIO(raw),mode='r:gz') as archive:
 for src,name in [('dist/maplibre-gl.js','maplibre-gl.js'),('dist/maplibre-gl.css','maplibre-gl.css'),('LICENSE.txt','MAPLIBRE-LICENSE.txt')]:
  data=archive.extractfile('package/'+src).read();(out/name).write_bytes(data);items.append({'path':name,'source':'npm:maplibre-gl@'+VERSION+'/'+src,'sha256':hashlib.sha256(data).hexdigest()})
for name in ['mapstyle.json','mapstyle-dark.json']:
 src=ROOT/'_sources/wikipedia-baseline-50566/app/src/main/assets'/name;data=src.read_bytes();(out/name).write_bytes(data);items.append({'path':name,'source':str(src.relative_to(ROOT)),'sha256':hashlib.sha256(data).hexdigest()})
for remote,name in [('https://tiles.openfreemap.org/styles/liberty','openfreemap-light.json'),('https://tiles.openfreemap.org/styles/dark','openfreemap-dark.json'),('https://raw.githubusercontent.com/hyperknot/openfreemap/main/LICENSE.md','OPENFREEMAP-LICENSE.md'),('https://raw.githubusercontent.com/maputnik/osm-liberty/gh-pages/LICENSE.md','LIBERTY-LICENSE.md')]:
 data=get(remote);(out/name).write_bytes(data);items.append({'path':name,'source':remote,'sha256':hashlib.sha256(data).hexdigest()})
proof={'engine':'MapLibre GL JS','version':VERSION,'npmIntegrity':meta['dist']['integrity'],'npmTarballSha256':hashlib.sha256(raw).hexdigest(),'androidCommit':'6a085362ecf74ff69a3abf689038ba2882976c07','mapStylesUnmodified':True,'defaultMapProvider':'OpenFreeMap','providerDifference':'Wikimedia maps returned explicit external-usage authorization denial; original styles retained, public OpenFreeMap used without spoofing Wikimedia identity. Visual basemap parity remains unaccepted.','assets':items,'references':['https://maplibre.org/maplibre-gl-js/docs/','https://developer.huawei.com/consumer/en/doc/doccenter-references/api/js-apis-geolocationmanager','https://wikitech.wikimedia.org/wiki/Maps/External_usage','https://openfreemap.org/']}
(ROOT/'clients/wikipedia-android/provenance/places-assets.json').write_text(json.dumps(proof,indent=2)+'\n','utf8')
print(json.dumps({'engine':proof['engine'],'version':VERSION,'files':len(items),'tarballSha256':proof['npmTarballSha256']}))
