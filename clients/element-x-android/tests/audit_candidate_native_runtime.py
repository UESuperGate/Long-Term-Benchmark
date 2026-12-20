"""Bind frozen candidate HAP ELF members to inputs before device execution."""
from pathlib import Path
import argparse,hashlib,json,shutil,zipfile
from elf_runtime_image import digest,runtime_image
p=argparse.ArgumentParser();p.add_argument('--build',type=Path,action='append',required=True);p.add_argument('--sdk-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
sdk=json.loads(a.sdk_report.read_text());origin=Path(sdk['artifact']['path']);assert digest(origin)==sdk['artifact']['sha256']
report={'passed':False,'kind':'frozen-candidate-deployed-native-runtime-provenance','devicePass':False,'completeTaskPass':False,'members':[]}
try:
 for index,build in enumerate(a.build):
  build=build.resolve();record=json.loads((build/'report.json').read_text());assert record['passed'];hap=build/'subject.hap';assert digest(hap)==record['artifactSha256'];receipt=json.loads((build/'build-receipt.json').read_text())
  with zipfile.ZipFile(hap) as archive:
   for name in ['libmatrix_sdk_ffi.so','libmatrixclient.so']:
    member=next(row for row in archive.infolist() if row.filename.endswith('/'+name));deployed=out/(str(index)+'-'+name)
    with archive.open(member) as source,deployed.open('wb') as target:shutil.copyfileobj(source,target,1024*1024)
    inputrow=next(row for row in receipt['sources'] if row['path']=='entry/libs/x86_64/'+name);source=origin if name=='libmatrix_sdk_ffi.so' else build/'source-snapshot'/inputrow['path'];assert digest(source)==inputrow['sha256']
    before=runtime_image(source);after=runtime_image(deployed);identical=before==after
    row={'build':str(build),'hapSha256':record['artifactSha256'],'member':member.filename,'deployedSha256':digest(deployed),'deployedBytes':member.file_size,'packagingInputSha256':inputrow['sha256'],'allAllocatedSectionsAndProgramHeadersIdentical':identical,'dynamicSymbolsAndStringsIdentical':all(before['allocatedSections'].get(key)==after['allocatedSections'].get(key) for key in ['.dynsym','.dynstr'])};report['members'].append(row);assert identical
 report['passed']=True
finally:
 (out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'elf_runtime_image.py').write_bytes(Path(__file__).with_name('elf_runtime_image.py').read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
