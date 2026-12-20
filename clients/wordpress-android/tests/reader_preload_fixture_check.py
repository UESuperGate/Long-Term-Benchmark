"""Actual HTTP cacheable-media/503 fixture protocol; never install or touch UI."""
import argparse,hashlib,json,socket,struct,urllib.error,urllib.request
from pathlib import Path
from cloud_account_harmony import scenario
from cloud_account_fixture import cloud_account_fixture
from reader_feed_fixture import configure_reader_feed

parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'deviceOperationsStarted':False,'sdkStarted':False,'hostOnly':True,'checks':[],'service':{}}
source=Path(__file__).read_bytes();(out/'runner-source.py').write_bytes(source)
try:
    inputs=scenario();configure_reader_feed(inputs,preload=True)
    with cloud_account_fixture(inputs,report['service']) as service:
        origin=service['origin']
        with urllib.request.urlopen(origin+'/reader-image.png',timeout=10) as response:
            data=response.read();assert response.status==200 and 'max-age=3600' in response.headers['Cache-Control']
            assert data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',data[16:24])==(1,1)
            report['imageSha256']=hashlib.sha256(data).hexdigest();report['checks'].append('real cacheable public PNG200/1x1')
        with urllib.request.urlopen(origin+'/reader-mobile.css',timeout=10) as response:
            assert b'.reader-prefetch-proof{color:rgb(19,47,83)}' in response.read();assert 'max-age=3600' in response.headers['Cache-Control']
            report['checks'].append('independent real CSS color rule and freshness header')
        service['setReaderAssetStatus'](503)
        try:urllib.request.urlopen(origin+'/reader-image.png',timeout=10)
        except urllib.error.HTTPError as error:
            assert error.code==503 and error.headers['Cache-Control']=='no-store';error.read();report['checks'].append('independent real unavailable503/no-store')
        else:raise AssertionError('Unavailable media did not fail')
        service['setReaderAssetStatus'](200)
        with urllib.request.urlopen(origin+'/reader-image.png',timeout=10) as response:assert response.read()==data
        report['checks'].append('recovery keeps exactly the same real image bytes')
        assert report['service']['issuedTokens']==0
    assert report['service']['serverStopped'] and report['service']['activeTokensAfterCleanup']==0
    host,port=origin.split('://',1)[1].split(':');connection=socket.socket();connection.settimeout(2)
    try:report['listenerAbsenceVerified']=connection.connect_ex((host,int(port)))!=0
    finally:connection.close()
    assert report['listenerAbsenceVerified'];report['passed']=True
except BaseException as error:report['error']=str(error)
finally:
    report['runnerUnchanged']=Path(__file__).read_bytes()==source
    if not report['runnerUnchanged']:report['passed']=False
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps({key:report.get(key) for key in ('passed','checks','listenerAbsenceVerified','error')}))
raise SystemExit(0 if report['passed'] else 1)
