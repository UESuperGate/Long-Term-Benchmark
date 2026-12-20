"""Bind an executed immutable HAP to its already-verified runtime ELF proof."""
from pathlib import Path
import argparse,hashlib,json
p=argparse.ArgumentParser();p.add_argument('--round-report',type=Path,required=True);p.add_argument('--runtime-report',type=Path,action='append',required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
def digest(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
round_record=json.loads(a.round_report.read_text());proofs=[json.loads(path.read_text()) for path in a.runtime_report];assert round_record['passed'] and all(proof['passed'] for proof in proofs)
report={'passed':False,'kind':'executed-full-product-native-runtime-binding','deviceRoundPassed':True,'completeTaskPass':False,'fullClientParity':False,'agentResult':False,'directInstalledAppCodeRead':False,'roundReportSha256':digest(a.round_report),'runtimeProofReportsSha256':[digest(path) for path in a.runtime_report],'roles':[]}
if len(a.runtime_report)==1:report['runtimeProofReportSha256']=digest(a.runtime_report[0])
try:
 for role,path,expected in [('subject',a.round_report.parent/'subject.hap',round_record['artifactSha256']),('peer',a.round_report.parent/'external-peer/subject.hap',round_record['externalPeerArtifactSha256'])]:
  assert digest(path)==expected;members=[row for proof in proofs for row in proof['members'] if row['hapSha256']==expected];assert len(members)==2
  assert {Path(row['member']).name for row in members}=={'libmatrix_sdk_ffi.so','libmatrixclient.so'}
  assert all(row['allAllocatedSectionsAndProgramHeadersIdentical'] and row['dynamicSymbolsAndStringsIdentical'] for row in members)
  report['roles'].append({'role':role,'executedHapSha256':expected,'members':[{'member':row['member'],'actualHapMemberSha256':row['deployedSha256'],'actualHapMemberBytes':row['deployedBytes'],'packagingInputSha256':row['packagingInputSha256']} for row in members]})
 assert round_record['absenceVerified'] and round_record['peerAbsenceVerified'];report['bothOwnedPackagesAbsent']=True;report['passed']=True
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
