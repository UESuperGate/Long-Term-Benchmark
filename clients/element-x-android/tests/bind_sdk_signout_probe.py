"""Bind the real single-product SDK probe and its hash-only AS observations."""
from pathlib import Path
import argparse,hashlib,json,re
p=argparse.ArgumentParser();p.add_argument('--round-report',type=Path,required=True);p.add_argument('--runtime-proof',type=Path,required=True);p.add_argument('--audit-log',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
def digest(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
r=json.loads(a.round_report.read_text());assert r['passed'] and r['kind']=='modern-product-cold-owner-sdk-signout-probe';assert r['preSdkLogoutIndependentWhoamiStatus']==200 and r['postSdkLogoutIndependentWhoamiStatus']==401 and r['absenceVerified'] and r['temporaryAccountDeactivated']
proof=json.loads(a.runtime_proof.read_text());assert proof['passed'];assert digest(a.round_report.parent/'subject.hap')==r['artifactSha256'];members=[row for row in proof['members'] if row['hapSha256']==r['artifactSha256']]
assert len(members)==2 and all(row['allAllocatedSectionsAndProgramHeadersIdentical'] and row['dynamicSymbolsAndStringsIdentical'] for row in members)
token=r['independentlyIssuedOwnerAccessTokenSha256'];rows=[json.loads(line) for line in a.audit_log.read_text().splitlines()];operations={row['operation'] for row in rows if row['stage']=='begin' and row.get('presentedTokenSha256')==token};events=[row for row in rows if row['operation'] in operations];assert events
allowed={'time','operation','stage','clientIdSha256','presentedTokenSha256','backendAccessTokenSha256','resolvedBucket','status','exceptionType','phase','outcome'}
for event in events:
 assert not set(event)-allowed
 for key,value in event.items():
  if key.endswith('Sha256'):assert re.fullmatch('[a-f0-9]{64}',value)
backend=[row for row in events if row['stage']=='backend_begin'];assert backend and all(row['backendAccessTokenSha256']==token for row in backend)
responses=[row['status'] for row in events if row['stage']=='backend_response'];assert responses and all(value in [200,401] for value in responses)
assert any(row['stage']=='state_consumed' for row in events) and any(row['stage']=='complete' and row['status']==200 and row['outcome']=='actual_backend_revocation_confirmed' for row in events)
report={'passed':True,'kind':'real-sdk-cold-owner-signout-observation-binding','functionalScope':'single_product_oauth_cold_restore_sdk_logout_only','fullClientParity':False,'completeTaskPass':False,'historicalRoundVerdictsChanged':False,'directInstalledAppCodeRead':False,'roundReportSha256':digest(a.round_report),'runtimeProofSha256':digest(a.runtime_proof),'executedHapSha256':r['artifactSha256'],'actualNativeMembers':[{'member':row['member'],'sha256':row['deployedSha256'],'bytes':row['deployedBytes']} for row in members],'sdkPresentedCurrentTokenMatchesIndependentOwner':True,'actualBackendRevocationStatuses':responses,'observedRevokeOperations':len(operations),'observedUnexpectedErrors':sum(row['stage']=='unexpected_error' for row in events),'whoamiBefore':200,'whoamiAfter':401,'ownedPackageAbsent':True,'ownedAccountDeactivated':True,'cleanupStartedAtUtc':r['cleanupStartedAtUtc']}
(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'revocation-events.json').write_text(json.dumps(events,indent=2)+'\n');(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:report[key] for key in ['passed','roundReportSha256','sdkPresentedCurrentTokenMatchesIndependentOwner','actualBackendRevocationStatuses','observedRevokeOperations','observedUnexpectedErrors','ownedPackageAbsent','historicalRoundVerdictsChanged']}))
