"""Bind deployed HAP members to their pre-packaging runtime images."""
from pathlib import Path
import argparse,hashlib,json,shutil,zipfile
from elf_runtime_image import digest,runtime_image
p=argparse.ArgumentParser();p.add_argument('--round-report',type=Path,required=True);p.add_argument('--build-report',type=Path,required=True);p.add_argument('--peer-origin-build-report',type=Path);p.add_argument('--peer-sdk-build-report',type=Path);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
round_path=a.round_report.resolve();round_record=json.loads(round_path.read_text());assert round_record['passed'];sdk_record=json.loads(a.build_report.read_text());original=Path(sdk_record['artifact']['path']);assert digest(original)==sdk_record['artifact']['sha256']
report={'passed':False,'kind':'actual-deployed-hap-native-runtime-provenance','deviceRoundPassed':True,'completeTaskPass':False,'agentResult':False,'manualPrestripReducedInstalledPackage':False,'members':[]}
try:
 for role,hap,expected in [('subject',round_path.parent/'subject.hap',round_record['artifactSha256']),('peer',round_path.parent/'external-peer/subject.hap',round_record['externalPeerArtifactSha256'])]:
  assert digest(hap)==expected
  role_sdk=json.loads(a.peer_origin_build_report.read_text()) if role=='peer' and a.peer_origin_build_report else sdk_record
  role_original=Path(role_sdk['artifact']['path']);assert digest(role_original)==role_sdk['artifact']['sha256']
  role_path=round_path.parent/('external-peer' if role=='peer' else '')
  receipt=json.loads((role_path/'build-receipt.json').read_text())
  with zipfile.ZipFile(hap) as archive:
   for name in ['libmatrix_sdk_ffi.so','libmatrixclient.so']:
    matches=[item for item in archive.infolist() if item.filename.endswith('/'+name)];assert len(matches)==1;item=matches[0];deployed=out/(role+'-'+name)
    with archive.open(item) as source,deployed.open('wb') as target:shutil.copyfileobj(source,target,1024*1024)
    input_row=next(row for row in receipt['sources'] if row['path']=='entry/libs/x86_64/'+name)
    source=role_original if name=='libmatrix_sdk_ffi.so' else role_path/'source-snapshot/entry/libs/x86_64/libmatrixclient.so'
    if name=='libmatrix_sdk_ffi.so' and digest(source)!=input_row['sha256']:
     assert role=='peer' and a.peer_sdk_build_report,'A different peer packaging input needs its own immutable SDK report'
     packaging_sdk=json.loads(a.peer_sdk_build_report.read_text());assert (packaging_sdk['mavenSdk'],packaging_sdk['sourceCommit'])==(role_sdk['mavenSdk'],role_sdk['sourceCommit']);source=Path(packaging_sdk['artifact']['path'])
    assert digest(source)==input_row['sha256']
    before=runtime_image(source);after=runtime_image(deployed);differences=[key for key in sorted(set(before['allocatedSections'])|set(after['allocatedSections'])) if before['allocatedSections'].get(key)!=after['allocatedSections'].get(key)]
    row={'role':role,'hapSha256':expected,'member':item.filename,'bytes':item.file_size,'sha256':digest(deployed),'packagingInputSha256':digest(source),'allocatedSectionDifferences':differences,'programHeadersIdentical':before['programHeaderSha256']==after['programHeaderSha256'],'dynamicSymbolsAndStringsIdentical':all(before['allocatedSections'].get(key)==after['allocatedSections'].get(key) for key in ['.dynsym','.dynstr'])}
    if name=='libmatrix_sdk_ffi.so':
     row['sdkVersion']=role_sdk['mavenSdk'].rsplit(':',1)[-1];row['sdkOriginSha256']=role_sdk['artifact']['sha256'];row['sdkOriginRuntimeImageIdentical']=runtime_image(role_original)==before;assert row['sdkOriginRuntimeImageIdentical']
    for key in ['type','osAbi','abiVersion','machine','entry','flags']:assert before[key]==after[key]
    (out/(role+'-'+name+'-before.json')).write_text(json.dumps(before,indent=2)+'\n');(out/(role+'-'+name+'-deployed.json')).write_text(json.dumps(after,indent=2)+'\n')
    report['members'].append(row);assert not differences and row['programHeadersIdentical'] and row['dynamicSymbolsAndStringsIdentical']
 identical=[]
 for name in ['libmatrix_sdk_ffi.so','libmatrixclient.so']:
  rows=[row for row in report['members'] if row['member'].endswith('/'+name)];assert len(rows)==2;identical.append(rows[0]['sha256']==rows[1]['sha256'])
 report['deployedSubjectAndPeerNativeMembersIdentical']=all(identical);report['eachRoleBoundToOwnSdkAndBridge']=True;report['passed']=True
except BaseException as error:report['errorType']=type(error).__name__
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report));raise SystemExit(0 if report['passed'] else 1)
