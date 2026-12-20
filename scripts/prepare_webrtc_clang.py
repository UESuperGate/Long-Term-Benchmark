"""Fetch the Windows Clang release pinned by WebRTC's own updater."""
from pathlib import Path
import argparse, hashlib, json, re, shutil, subprocess, tarfile, urllib.request

ROOT=Path(__file__).resolve().parents[1]

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
    out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    updater=ROOT/'_sources/signal-webrtc-7871k/src/tools/clang/scripts/update.py'
    source=updater.read_text(encoding='utf8')
    revision=re.search(r"^CLANG_REVISION = '([^']+)'",source,re.M)[1]
    sub=re.search(r'^CLANG_SUB_REVISION = (\d+)',source,re.M)[1]
    assert revision=='llvmorg-23-init-10931-g20b6ec66' and sub=='11'
    url='https://commondatastorage.googleapis.com/chromium-browser-clang/Win/clang-'+revision+'-'+sub+'.tar.xz'
    target=ROOT.parent/'.tools/webrtc-clang-7871k'
    record=dict(passed=False,agentResult=False,tool='clang',webrtcTag='7871k',url=url,revision=revision+'-'+sub)
    try:
        assert not target.exists(), 'Preserve the existing tool; verify its receipt instead'
        archive=out/'clang-pinned.tar.xz';digest=hashlib.sha256()
        with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(url,timeout=120) as response, archive.open('wb') as stream:
            while True:
                chunk=response.read(1024*1024)
                if not chunk:break
                stream.write(chunk);digest.update(chunk)
        record['downloadSha256']=digest.hexdigest();record['downloadBytes']=archive.stat().st_size
        target.mkdir()
        with tarfile.open(archive,'r:xz') as package:
            for item in package.getmembers():
                assert not Path(item.name).is_absolute() and '..' not in Path(item.name).parts
            package.extractall(target,filter='data')
        driver=target/'bin/clang.exe'
        if not driver.exists():
            original=target/'bin/clang-cl.exe';assert original.is_file()
            shutil.copy2(original,driver)
            record['gnuDriverAliasOf']='bin/clang-cl.exe'
        version=subprocess.check_output([str(driver),'--version'],text=True).strip()
        assert '20b6ec66' in version and '23.' in version,version
        record.update(passed=True,version=version,artifact=dict(path=str(driver),sha256=hashlib.sha256(driver.read_bytes()).hexdigest()))
    except Exception as error:
        record['error']=str(error);raise
    finally:(out/'report.json').write_text(json.dumps(record,indent=2),encoding='utf8')
    print(json.dumps(record))

if __name__=='__main__':main()
