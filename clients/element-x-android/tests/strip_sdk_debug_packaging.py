"""Strip an owned SDK packaging copy; verify runtime ELF image identity."""
from pathlib import Path
import argparse,hashlib,json,mmap,os,shutil,struct,subprocess,sys,time,psutil
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import openharmony_sdk
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--mode',choices=['debug','unneeded'],default='debug');p.add_argument('--min-free-mib',type=int,default=2560);a=p.parse_args()
out=a.evidence.resolve();assert out.is_relative_to((ROOT/'audits/elementx_modern_20261216').resolve());out.mkdir(parents=True,exist_ok=False)
record=json.loads(a.build_report.read_text(encoding='utf8'));assert record.get('passed',record.get('exitCode')==0);source=Path(record['artifact']['path']).resolve();target=out/'libmatrix_sdk_ffi.so'
def digest(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
assert digest(source)==record['artifact']['sha256']
def elf_image(path):
 with path.open('rb') as stream,mmap.mmap(stream.fileno(),0,access=mmap.ACCESS_READ) as data:
  assert data[:6]==b'\x7fELF\x02\x01','Expected a pinned 64-bit little-endian SDK'
  phoff,shoff=struct.unpack_from('<QQ',data,32);phsize,phcount,shsize,shcount,strings_index=struct.unpack_from('<HHHHH',data,54)
  assert shsize==64 and shcount>0 and strings_index<shcount
  headers=[struct.unpack_from('<IIQQQQIIQQ',data,shoff+index*shsize) for index in range(shcount)]
  names_header=headers[strings_index];names=data[names_header[4]:names_header[4]+names_header[5]];allocated={};all_sections=[]
  for header in headers:
   name_offset,kind,flags,address,offset,size,link,info,alignment,entry_size=header
   name=names[name_offset:names.find(b'\0',name_offset)].decode('utf8') if name_offset else ''
   row={'name':name,'kind':kind,'flags':flags,'address':address,'size':size,'alignment':alignment,'entrySize':entry_size}
   if kind!=8:row['sha256']=hashlib.sha256(data[offset:offset+size]).hexdigest()
   if flags&2:allocated[name]=row
   all_sections.append(row)
  return {'type':struct.unpack_from('<H',data,16)[0],'osAbi':data[7],'abiVersion':data[8],'machine':struct.unpack_from('<H',data,18)[0],'entry':struct.unpack_from('<Q',data,24)[0],'flags':struct.unpack_from('<I',data,48)[0],'programHeaderSha256':hashlib.sha256(data[phoff:phoff+phsize*phcount]).hexdigest(),'allocatedSections':allocated,'allSections':all_sections}
report={'passed':False,'kind':'runtime-image-preserving-sdk-packaging-transform','stripMode':a.mode,'sourceArtifact':record['artifact'],'sourceCommit':record['sourceCommit'],'devicePass':False,'completeTaskPass':False,'agentResult':False}
(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
try:
 own=psutil.Process();own.cpu_affinity([own.cpu_affinity()[-1]])
 if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 while psutil.virtual_memory().available//1048576<a.min_free_mib:time.sleep(10)
 report['availableMiBBeforeTransform']=psutil.virtual_memory().available//1048576
 shutil.copy2(source,target);assert not source.samefile(target)
 before=elf_image(source);candidates=[openharmony_sdk()/'llvm/bin/llvm-strip.exe',openharmony_sdk()/'native/llvm/bin/llvm-strip.exe',Path('C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native/llvm/bin/llvm-strip.exe')];tool=next((candidate for candidate in candidates if candidate.is_file()),None);assert tool is not None,'Pinned SDK strip tool unavailable'
 report['toolVersion']=subprocess.check_output([str(tool),'--version'],text=True,encoding='utf8').splitlines()[0]
 with (out/'strip.log').open('w',encoding='utf8') as log:
  process=subprocess.Popen([str(tool),'--strip-'+a.mode,str(target)],stdout=log,stderr=subprocess.STDOUT);peak_rss=0
  while process.poll() is None:
   try:peak_rss=max(peak_rss,psutil.Process(process.pid).memory_info().rss)
   except psutil.Error:pass
   time.sleep(.01)
  report['observedToolPeakRssMiB']=peak_rss//1048576;assert process.returncode==0
 after=elf_image(target)
 for name,value in [('before-elf.json',before),('after-elf.json',after)]:(out/name).write_text(json.dumps(value,indent=2)+'\n',encoding='utf8')
 report['allocatedSectionsIdentical']=before['allocatedSections']==after['allocatedSections'];report['programHeadersIdentical']=before['programHeaderSha256']==after['programHeaderSha256'];report['machineAndEntryIdentical']=all(before[key]==after[key] for key in ['type','osAbi','abiVersion','machine','entry','flags'])
 assert '.dynsym' in before['allocatedSections'] and '.dynstr' in before['allocatedSections']
 report['dynamicSymbolsAndStringsIdentical']=all(before['allocatedSections'][key]==after['allocatedSections'][key] for key in ['.dynsym','.dynstr'])
 assert all(report[key] for key in ['allocatedSectionsIdentical','programHeadersIdentical','machineAndEntryIdentical','dynamicSymbolsAndStringsIdentical'])
 report['originalArtifactUnchanged']=digest(source)==record['artifact']['sha256'];assert report['originalArtifactUnchanged']
 report['artifact']={'path':str(target),'sha256':digest(target),'bytes':target.stat().st_size};report['savedBytes']=source.stat().st_size-target.stat().st_size;assert report['savedBytes']>0
 report['passed']=True
 transformed=json.loads(json.dumps(record));transformed['artifact']=report['artifact'];transformed['packagingTransform']={'kind':'llvm-strip-'+a.mode,'originalArtifact':record['artifact'],'verificationReport':str(out/'report.json'),'runtimeAllocatedSectionsIdentical':True,'dynamicSymbolsIdentical':True,'devicePass':False};(out/'sdk-report.json').write_text(json.dumps(transformed,indent=2)+'\n',encoding='utf8')
except BaseException as error:report['errorType']=type(error).__name__
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
