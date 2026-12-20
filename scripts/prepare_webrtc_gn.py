"""Get the Windows GN executable pinned by the new WebRTC DEPS."""
from pathlib import Path
import argparse, hashlib, io, json, re, subprocess, urllib.request, zipfile

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence', type=Path, required=True)
    args = parser.parse_args()
    out = args.evidence.resolve(); out.mkdir(parents=True,exist_ok=False)
    source = ROOT/'_sources/signal-webrtc-7871k/src'
    deps = (source/'DEPS').read_text(encoding='utf8')
    match = re.search(r"'package': 'gn/gn/windows-amd64',\s*'version': 'git_revision:([0-9a-f]{40})'",deps)
    assert match and match[1] == '3357c4f51b1a9e676378c695dd9c7e9911c35ee6'
    url = 'https://chrome-infra-packages.appspot.com/dl/gn/gn/windows-amd64/+/git_revision:' + match[1]
    record = dict(passed=False, agentResult=False, tool='gn', webrtcTag='7871k', revision=match[1], url=url)
    try:
        data = urllib.request.build_opener(urllib.request.ProxyHandler({})).open(url,timeout=120).read()
        (out/'gn-pinned.zip').write_bytes(data)
        record['downloadSha256'] = hashlib.sha256(data).hexdigest()
        target = ROOT.parent/'.tools/webrtc-gn-7871k'
        target.mkdir(exist_ok=True)
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            assert 'gn.exe' in archive.namelist()
            binary = archive.read('gn.exe')
        executable = target/'gn.exe'
        if executable.exists(): assert executable.read_bytes() == binary
        else: executable.write_bytes(binary)
        version = subprocess.check_output([str(executable),'--version'],text=True).strip()
        assert match[1][:7] in version, version
        record.update(passed=True, version=version, artifact=dict(path=str(executable),sha256=hashlib.sha256(binary).hexdigest()))
    except Exception as error:
        record['error'] = str(error)
        raise
    finally:
        (out/'report.json').write_text(json.dumps(record,indent=2),encoding='utf8')
    print(json.dumps(record))

if __name__ == '__main__':
    main()
