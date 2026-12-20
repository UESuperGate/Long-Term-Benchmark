"""Bind actual failed-run HAP identities without upgrading functional results."""
from pathlib import Path
import argparse,hashlib,json
p=argparse.ArgumentParser();p.add_argument('--round-report',type=Path,required=True);p.add_argument('--runtime-report',type=Path,action='append',required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
def digest(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
record=json.loads(a.round_report.read_text());assert record['passed'] is False
proofs=[json.loads(path.read_text()) for path in a.runtime_report];assert all(proof['passed'] for proof in proofs)
report={'passed':False,'kind':'failed-product-round-artifact-identity-binding','deviceRoundPassed':False,'sdkLogoutPassed':False,'fullClientParity':False,'completeTaskPass':False,'agentResult':False,'directInstalledAppCodeRead':False,'roundReportSha256':digest(a.round_report),'runtimeProofReportsSha256':[digest(path) for path in a.runtime_report],'roles':[]}
try:
 for role,path,key in [('subject',a.round_report.parent/'subject.hap','artifactSha256'),('peer',a.round_report.parent/'external-peer/subject.hap','externalPeerArtifactSha256')]:
  expected=record[key];assert digest(path)==expected;members=[row for proof in proofs for row in proof['members'] if row['hapSha256']==expected]
  assert len(members)==2 and {Path(row['member']).name for row in members}=={'libmatrix_sdk_ffi.so','libmatrixclient.so'}
  assert all(row['allAllocatedSectionsAndProgramHeadersIdentical'] and row['dynamicSymbolsAndStringsIdentical'] for row in members)
  report['roles'].append({'role':role,'executedHapSha256':expected,'members':[{'member':row['member'],'actualHapMemberSha256':row['deployedSha256'],'actualHapMemberBytes':row['deployedBytes'],'packagingInputSha256':row['packagingInputSha256']} for row in members]})
 assert record['absenceVerified'] and record['peerAbsenceVerified'];report.update(passed=True,artifactIdentityVerified=True,bothOwnedPackagesAbsent=True)
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'artifactIdentityVerified':report.get('artifactIdentityVerified',False),'deviceRoundPassed':False,'sdkLogoutPassed':False,'roundReportSha256':report['roundReportSha256'],'bothOwnedPackagesAbsent':report.get('bothOwnedPackagesAbsent',False)}))
