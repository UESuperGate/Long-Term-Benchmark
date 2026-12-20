"""Select the exact private failure by its public layout hash; disclose no secrets."""
from pathlib import Path
import argparse,hashlib,json,re
p=argparse.ArgumentParser();p.add_argument('--round',type=Path,required=True);p.add_argument('--runtime',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
record=json.loads((a.round/'report.json').read_text());assert record['passed'] is False
expected=next(row['layoutSha256'] for row in record['observations'] if row['stage']=='failure');matches=[]
for path in a.runtime.glob('product-ui-*/failure.json'):
 if hashlib.sha256(path.read_text(encoding='utf8').encode()).hexdigest()==expected:matches.append(path)
assert len(matches)==1
trace=(matches[0].parent/'failure.txt').read_text(encoding='utf8');source=(a.round/'test-source.py').read_text().splitlines();frames=[];assertion=None
for filename,line in re.findall(r'File "([^"]+)", line (\d+)',trace):
 number=int(line);name=Path(filename).name;frames.append({'file':name,'line':number})
 if name=='modern_product_link_device.py':assertion=source[number-1]
def rows(node):
 yield node.get('attributes',{})
 for child in node.get('children',[]):yield from rows(child)
errors=[row.get('text','') for row in rows(json.loads(matches[0].read_text(encoding='utf8'))) if row.get('id')=='client-error' and row.get('text')]
error=errors[0] if len(errors)==1 else ''
markers=['OIDC','TLS','certificate','JSON','buffer','revocation','client','request','invalid','forbidden','not found','timeout','permission','panicked','decode','serialize','deserial','store','sliding','sync','hyper','rust','UniFFI','failed','expected','unit','invalid type','EOF','connection','token','error 1','error 2','ClientException','TaskHandle','SyncService']
report={'passed':True,'kind':'exact-failed-signout-private-trace-diagnosis','sdkPass':False,'devicePass':False,'roundPassed':False,'failedPhase':record['failedPhase'],'roundReportSha256':hashlib.sha256((a.round/'report.json').read_bytes()).hexdigest(),'failureLayoutSha256':expected,'privateFailureTraceSha256':hashlib.sha256(trace.encode()).hexdigest(),'frames':frames,'independentWhoamiRevocationAssertionFailed':bool(assertion and 'assert status==401' in assertion),'productClientErrorDetected':bool(error),'clientErrorSha256':hashlib.sha256(error.encode()).hexdigest() if error else None,'staticErrorMarkersPresent':[marker for marker in markers if marker.lower() in error.lower()],'whoamiAssertionReached':not bool(assertion and "text(tree,'client-error')" in assertion),'authenticationOrPairingFailureClaim':False,'ownerAccountDeactivatedAfterRound':record.get('temporaryAccountDeactivated'),'bothOwnedPackagesAbsent':record.get('absenceVerified') and record.get('peerAbsenceVerified'),'deviceCommandsExecuted':False}
(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
