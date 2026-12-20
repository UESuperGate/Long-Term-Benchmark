"""List native adapter ABI changes before a new pinned SDK may be connected."""
from pathlib import Path
import argparse,hashlib,json,re,subprocess

ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser()
p.add_argument('--evidence',type=Path,required=True)
a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
adapter=ROOT/'clients/signal-android/harmony/entry/src/main/cpp/signal_probe_bridge.cpp'
native_sources=[adapter,*sorted(adapter.parent.glob('*.h'))]
used=set()
for native_source in native_sources:
    used.update(re.findall(r'load_symbol\("(signal_\w+)"\)',native_source.read_text(encoding='utf8')))
versions={'0.69.1':('libsignal-v0691','5da4ff2ea9c17cafd95903b80d3fc0ff83092111'),
          '0.102.2':('libsignal-v01022','8fc2113bda042fc972a166a24b974b0d34155c6c'),
          '0.103.0':('libsignal-v01030','ba133bd3457f556fbf56db0a5ab985de0af79da6')}
report={'agentResult':False,'fullClientParity':False,'kind':'libsignal-direct-symbol-source-contract',
        'adapterSha256':hashlib.sha256(adapter.read_bytes()).hexdigest(),
        'nativeSources':[{'path':str(path.relative_to(ROOT)).replace('\\','/'),
                          'sha256':hashlib.sha256(path.read_bytes()).hexdigest()} for path in native_sources],
        'limitation':'Direct literal symbol calls only; constructed names, struct layout and runtime semantics require additional validation.',
        'versions':{}}
contracts={}
def parameter_types(parameters):
    values=[]
    for parameter in parameters.split(','):
        # Names and C formatter pointer spacing are not ABI changes.
        value=re.sub(r'\b[A-Za-z_]\w*\s*$','',parameter.strip())
        value=re.sub(r'\s*\*\s*','*',value)
        values.append(re.sub(r'\s+',' ',value).strip())
    return values
for version,(name,commit) in versions.items():
    source=ROOT/'_sources'/name
    assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()==commit
    header=source/'swift/Sources/SignalFfi/signal_ffi.h'
    text=header.read_text(encoding='utf8')
    text=re.sub(r'/\*.*?\*/','',text,flags=re.S)
    declarations={}
    for match in re.finditer(r'\b(signal_\w+)\s*\((.*?)\);',text,re.S):
        declarations[match[1]]=re.sub(r'\s+',' ',match[2]).strip()
    contracts[version]=declarations
    archived=out/('signal_ffi-'+version+'.h');archived.write_bytes(header.read_bytes())
    item={'sourceCommit':commit,'headerSha256':hashlib.sha256(header.read_bytes()).hexdigest(),
          'literalCalls':len(used),'missing':sorted(used-declarations.keys()),'changed':[],'adapterReady':version=='0.69.1'}
    if version!='0.69.1':
        for symbol in sorted(used & declarations.keys() & contracts['0.69.1'].keys()):
            previous=contracts['0.69.1'][symbol]
            if parameter_types(previous)!=parameter_types(declarations[symbol]):item['changed'].append({'symbol':symbol,'oldParameters':previous,'newParameters':declarations[symbol]})
        item['adapterReady']=False
    report['versions'][version]=item
(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({version:{'calls':v['literalCalls'],'missing':len(v['missing']),'changed':len(v['changed']),
                           'adapterReady':v['adapterReady']} for version,v in report['versions'].items()}))
