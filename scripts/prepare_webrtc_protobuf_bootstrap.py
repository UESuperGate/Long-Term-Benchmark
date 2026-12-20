"""Restore Chromium-removed well-known generated files for the real host tools."""
from pathlib import Path
import argparse, hashlib, io, json, re, subprocess, urllib.request, zipfile

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args()
    out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    source=ROOT/'_sources/signal-webrtc-ohos-7871k/src/third_party/protobuf'
    readme=(source/'README.chromium').read_text(encoding='utf8')
    assert re.search(r'^Version: 33\.0$',readme,re.M)
    assert 'Remove generated .pb.h/.pb.cc files for Well Known Types.' in readme
    url='https://github.com/protocolbuffers/protobuf/releases/download/v33.0/protoc-33.0-win64.zip'
    record=dict(passed=False,agentResult=False,webrtcTag='7871k',hostToolsOnly=True,url=url,generated=[])
    try:
        data=urllib.request.build_opener(urllib.request.ProxyHandler({})).open(url,timeout=120).read()
        (out/'protoc-33.0-win64.zip').write_bytes(data)
        record['downloadSha256']=hashlib.sha256(data).hexdigest()
        tool=ROOT.parent/'.tools/protoc-33.0-bootstrap';tool.mkdir(exist_ok=True)
        executable=tool/'protoc.exe'
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            binary=archive.read('bin/protoc.exe')
        if executable.exists(): assert executable.read_bytes()==binary
        else: executable.write_bytes(binary)
        version=subprocess.check_output([str(executable),'--version'],text=True).strip()
        assert version=='libprotoc 33.0'
        record.update(toolVersion=version,toolSha256=hashlib.sha256(binary).hexdigest())
        # Full-runtime host generator library only. Target GN continues to
        # generate its own full/lite outputs according to Chromium's rules.
        for name in ['any','api','duration','empty','field_mask','source_context','struct','timestamp','type','wrappers']:
            relative='google/protobuf/'+name
            proto=source/'src'/(relative+'.proto')
            outputs=[source/'src'/(relative+suffix) for suffix in ('.pb.cc','.pb.h')]
            assert all(not p.exists() for p in outputs), 'Use a fresh bootstrap report/tree'
            command=[str(executable),'-I'+str(source/'src'),'--cpp_out='+str(source/'src'),str(proto)]
            result=subprocess.run(command,capture_output=True,text=True)
            assert result.returncode==0, result.stderr
            record['generated'].append(dict(input=relative+'.proto',inputSha256=hashlib.sha256(proto.read_bytes()).hexdigest(),
                outputs=[dict(path=p.relative_to(source).as_posix(),sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in outputs]))
        record['passed']=True
    except Exception as error:
        record['error']=str(error);raise
    finally:
        (out/'report.json').write_text(json.dumps(record,indent=2),encoding='utf8')
    print(json.dumps({k:v for k,v in record.items() if k!='generated'}))

if __name__=='__main__': main()
