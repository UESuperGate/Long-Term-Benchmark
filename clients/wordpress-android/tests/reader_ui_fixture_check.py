"""Check external Reader UI fixture media and fault transitions before a device round."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import struct
import urllib.request
import zlib
from cloud_account_fixture import cloud_account_fixture
from reader_harmony_scenario import configure_reader

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence',type=Path,required=True)
args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
inputs={'clientId':'public-fixture-client','clientSecret':'public-fixture-secret','accounts':[{
    'id':7101,'username':'fixture-owner','password':'fixture-password','sites':[{'ID':701,'URL':'https://paid.example/blog/'}]}]}
configure_reader(inputs)
report={'passed':False,'nativeClientPassed':False,'service':{},'assets':[]}
try:
    with cloud_account_fixture(inputs,report['service'],port=0) as service:
        for path,asset in inputs['readerAssets'].items():
            with urllib.request.urlopen(service['origin']+path,timeout=10) as response:
                raw=response.read()
                assert raw==base64.b64decode(asset['base64']) and response.headers['Content-Type']==asset['contentType']
                if asset['contentType']=='image/png':
                    assert raw[:8]==b'\x89PNG\r\n\x1a\n'
                    assert struct.unpack('>II',raw[16:24])==(1,1)
                    offset=8;compressed=b''
                    while offset<len(raw):
                        size=struct.unpack('>I',raw[offset:offset+4])[0];kind=raw[offset+4:offset+8];value=raw[offset+8:offset+8+size]
                        assert zlib.crc32(kind+value)&0xffffffff==struct.unpack('>I',raw[offset+8+size:offset+12+size])[0], 'PNG CRC mismatch'
                        if kind==b'IDAT':compressed+=value
                        offset+=size+12
                    assert zlib.decompress(compressed)
                report['assets'].append({'path':path,'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest()})
        service['setReaderFailures']('701:91:read',[503])
        assert report['service']['externalReaderTransitions'][-1]=={'key':'701:91:read','statuses':[503]}
        report['passed']=True
finally:
    for name in ('reader_harmony_scenario.py','cloud_account_fixture.py','reader_ui_fixture_check.py'):
        source=Path(__file__).with_name(name)
        (out/name).write_bytes(source.read_bytes())
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'passed':report['passed'],'serverStopped':report['service'].get('serverStopped')}))
