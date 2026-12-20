"""Prepare isolated official PHP/MediaWiki packages for client integration tests."""
from __future__ import annotations
import argparse, concurrent.futures, hashlib, json, os, pathlib, subprocess, urllib.request, zipfile

ROOT=pathlib.Path(__file__).resolve().parents[1]
PACKAGES=[
    {'name':'php-8.3.37','url':'https://downloads.php.net/~windows/releases/archives/php-8.3.37-nts-Win32-vs16-x64.zip','sha256':'38808a798485e1c0938dfcce7e942131415fc6c7834f83a5a85a4c4edb5539d6','destination':ROOT.parent/'.tools/php-8.3.37','strip':False},
    {'name':'mediawiki-1.43.13','url':'https://releases.wikimedia.org/mediawiki/1.43/mediawiki-1.43.13.zip','sha256':None,'destination':ROOT/'_sources/integration-services/mediawiki-1.43.13','strip':True},
]

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=pathlib.Path,required=True);args=parser.parse_args()
    out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=True)
    cache=ROOT.parent/'.tools/downloads';cache.mkdir(exist_ok=True)
    report={'prepared':False,'agentResult':False,'fullClientParity':False,'packages':[]}
    (out/'prepare-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    def fetch(package):
        archive=cache/package['url'].rsplit('/',1)[1]
        if not archive.exists():
            opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
            request=urllib.request.Request(package['url'],headers={'User-Agent':'Long-Term-Benchmark/1.0 (local integration preparation)'})
            with opener.open(request,timeout=90) as response,archive.with_suffix('.part').open('wb') as stream:
                while chunk:=response.read(1024*1024):stream.write(chunk)
            archive.with_suffix('.part').replace(archive)
        digest=hashlib.file_digest(archive.open('rb'),'sha256').hexdigest()
        if package['sha256'] and digest!=package['sha256']:raise ValueError('Official checksum mismatch: '+package['name'])
        return package,archive,{'name':package['name'],'url':package['url'],'archiveSha256':digest,'bytes':archive.stat().st_size,'publishedChecksumVerified':bool(package['sha256']),'destination':str(package['destination'])}
    try:
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as executor:
            downloads=list(executor.map(fetch,PACKAGES))
        for package,archive,record in downloads:
            destination=package['destination'].resolve();destination.mkdir(parents=True,exist_ok=True)
            if not destination.is_relative_to(ROOT.parent.resolve()):raise ValueError('Destination escapes workspace')
            count=0
            with zipfile.ZipFile(archive) as bundle:
                for entry in bundle.infolist():
                    path=pathlib.PurePosixPath(entry.filename.replace('\\','/'));parts=path.parts[1:] if package['strip'] else path.parts
                    if path.is_absolute() or any(p in ['..','.'] or ':' in p for p in path.parts):raise ValueError('Unsafe archive path')
                    if not parts:continue
                    target=destination.joinpath(*parts)
                    if not target.resolve().is_relative_to(destination):raise ValueError('Archive escapes destination')
                    if entry.is_dir():target.mkdir(parents=True,exist_ok=True);continue
                    target.parent.mkdir(parents=True,exist_ok=True)
                    data=bundle.read(entry)
                    # Never replace local integration configuration on a rerun.
                    if target.name in ['LocalSettings.php','php.ini'] and target.exists():continue
                    target.write_bytes(data);count+=1
            record['extractedFiles']=count;report['packages'].append(record)
        php=PACKAGES[0]['destination'];ini=php/'php.ini'
        if not ini.exists():
            lines=['[PHP]','extension_dir="'+str(php/'ext').replace('\\','/')+'"','date.timezone=UTC','memory_limit=512M','upload_max_filesize=32M','post_max_size=40M','display_errors=Off','log_errors=On','session.use_only_cookies=1','session.cookie_httponly=1']
            lines += ['extension='+name for name in ['curl','fileinfo','gd','intl','mbstring','mysqli','openssl','pdo_mysql','pdo_sqlite','sqlite3','sodium','zip']]
            ini.write_text('\n'.join(lines)+'\n',encoding='utf8')
        env=dict(os.environ);env['PATH']=str(php)+os.pathsep+env.get('PATH','')
        for mode in ['-v','-m']:
            result=subprocess.run([str(php/'php.exe'),'-c',str(ini),mode],capture_output=True,text=True,encoding='utf8',errors='replace',env=env)
            (out/('php-version.txt' if mode=='-v' else 'php-modules.txt')).write_text(result.stdout+result.stderr,encoding='utf8')
            if result.returncode or 'Unable to load' in result.stderr:raise RuntimeError('PHP runtime check failed; see evidence')
        report['prepared']=True
    except Exception as error:
        report['error']=str(error);raise
    finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report,indent=2))

if __name__=='__main__':main()
