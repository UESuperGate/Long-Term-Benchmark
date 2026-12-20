"""Build real upstream wikidiff2 for the Windows private MediaWiki host."""
import argparse, hashlib, io, json, pathlib, shutil, subprocess, tarfile, urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=pathlib.Path,required=True);parser.add_argument('--runtime',type=pathlib.Path,required=True);args=parser.parse_args()
OUT=args.evidence.resolve();OUT.mkdir(parents=True,exist_ok=False)
TARGET=args.runtime.resolve();assert TARGET.is_relative_to(ROOT/'_sources');TARGET.mkdir(exist_ok=False)
source=ROOT/'_sources/wikidiff2-1.14.1'
commit=subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()
assert commit=='04682ea9114a6630e82648e8ab13d07edec6487e'
base='https://repo.msys2.org/mingw/mingw64/'
with urllib.request.urlopen(base+'mingw64.db',timeout=60) as response:database=response.read()
(OUT/'mingw64.db').write_bytes(database)
packages={}
entries=subprocess.check_output(['tar','-tf',str(OUT/'mingw64.db')],text=True).splitlines()
for entry in entries:
    if entry.endswith('/desc') and entry.startswith(('mingw-w64-x86_64-libthai-','mingw-w64-x86_64-libdatrie-')):
        text=subprocess.check_output(['tar','-xOf',str(OUT/'mingw64.db'),entry],text=True)
        fields={}
        for part in text.split('\n\n'):
            lines=part.strip().splitlines()
            if lines:fields[lines[0].strip('%')]=lines[1:]
        if fields['NAME'][0] in ['mingw-w64-x86_64-libthai','mingw-w64-x86_64-libdatrie']:packages[fields['NAME'][0]]=fields
assert len(packages)==2
records=[]
for name,fields in packages.items():
    filename=fields['FILENAME'][0]
    with urllib.request.urlopen(base+filename,timeout=60) as response:data=response.read()
    digest=hashlib.sha256(data).hexdigest();assert digest==fields['SHA256SUM'][0]
    file=OUT/filename;file.write_bytes(data)
    paths=subprocess.check_output(['tar','-tf',str(file)],text=True).splitlines()
    assert all(not pathlib.PurePosixPath(p).is_absolute() and '..' not in pathlib.PurePosixPath(p).parts for p in paths)
    subprocess.run(['tar','-xf',str(file),'-C',str(TARGET)],check=True)
    records.append({'name':name,'version':fields['VERSION'][0],'sha256':digest,'url':base+filename})
for file in (TARGET/'mingw64/bin').glob('*.dll'):shutil.copyfile(file,TARGET/file.name)
compiler=ROOT.parent/'.tools/llvm-mingw-20250305-msvcrt-x86_64/bin/clang++.exe'
command=[str(compiler),'-std=c++17','-O2','-static-libstdc++','-static-libgcc','-I'+str(source/'src/lib'),'-I'+str(TARGET/'mingw64/include'),str(ROOT/'ports/wikidiff2-windows/main.cpp'),*[str(p) for p in (source/'src/lib').glob('*.cpp')],'-L'+str(TARGET/'mingw64/lib'),'-lthai','-o',str(TARGET/'wikidiff2-json.exe')]
result=subprocess.run(command,capture_output=True,text=True,encoding='utf8',errors='replace');(OUT/'build.log').write_text(result.stdout+result.stderr,encoding='utf8')
report={'passed':result.returncode==0,'agentResult':False,'upstreamCommit':commit,'dependencies':records,'compiler':str(compiler),'interface':'Length-prefixed stdin to the unmodified real upstream C++ JSON formatter; MediaWiki handler unchanged.'}
if result.returncode==0:report['executableSha256']=hashlib.sha256((TARGET/'wikidiff2-json.exe').read_bytes()).hexdigest()
(OUT/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
assert result.returncode==0,'See build.log'
print(json.dumps(report))
