"""Derive owned UniFFI record layouts from official pinned Kotlin readers.

This is a schema audit, not a client-side substitute for SDK timeline handling.
"""
from pathlib import Path
import argparse,hashlib,json,re
ROOT=Path(__file__).resolve().parents[3]

def block(text,opening):
 depth=0;index=opening;quoted=False;line=False;comment=False
 while index<len(text):
  char=text[index];pair=text[index:index+2]
  if line:
   if char=='\n':line=False
  elif comment:
   if pair=='*/':comment=False;index+=1
  elif quoted:
   if char=='\\':index+=1
   elif char=='"':quoted=False
  elif pair=='//':line=True;index+=1
  elif pair=='/*':comment=True;index+=1
  elif char=='"':quoted=True
  elif char=='{':depth+=1
  elif char=='}':
   depth-=1
   if depth==0:return text[opening+1:index]
  index+=1
 raise ValueError('Unbalanced generated Kotlin block')

class Schemas:
 def __init__(self,version):
  self.root=ROOT/f'_sources/matrix-components-{version}/sdk/sdk-android/src/main/kotlin';self.files={};self.schemas={};self.active=set()
  for path in self.root.rglob('*.kt'):
   text=path.read_text(encoding='utf8');package=re.search(r'^package ([\w.]+)',text,re.M)
   if not package:continue
   objects={}
   for match in re.finditer(r'public object (FfiConverter\w+)\s*:',text):
    objects[match[1]]=block(text,text.index('{',match.end()))
   aliases=dict(re.findall(r'public typealias (FfiConverter\w+)\s*=\s*(FfiConverter\w+)',text))
   if not objects and not aliases:continue
   imports={match[2] or match[1].rsplit('.',1)[-1]:match[1] for match in re.finditer(r'^import ([\w.]+)(?: as (\w+))?\s*$',text,re.M)}
   self.files[package[1]]={'path':path,'text':text,'objects':objects,'aliases':aliases,'imports':imports}
 def resolve(self,package,name):
  file=self.files[package]
  if name in file['objects'] or name in file['aliases']:return package+'.'+name
  if name in file['imports']:return file['imports'][name]
  raise ValueError('Unknown converter '+package+'.'+name)
 def obtain(self,key):
  if key in self.schemas:return key
  if key in self.active:raise ValueError('Unexpected non-object recursive layout '+key)
  self.active.add(key);package,name=key.rsplit('.',1);file=self.files[package]
  if name in file['aliases']:row={'kind':'alias','target':self.resolve(package,file['aliases'][name])}
  else:
   code=file['objects'][name];match=re.search(r'override fun read\(buf: ByteBuffer\)[^{]*\{',code);assert match,key
   reader=block(code,match.end()-1);deps=re.findall(r'(FfiConverter\w+)\.read\(buf\)',reader)
   if name.startswith('FfiConverterType') and re.fullmatch(r'\s*return lift\(buf.getLong\(\)\)\s*',reader):
    type_name=name.removeprefix('FfiConverterType');declaration=re.search(r'\bclass '+re.escape(type_name)+r'\b',file['text']);assert declaration,key
    body=block(file['text'],file['text'].index('{',declaration.end()));symbols=set(re.findall(r'(?:lib|UniffiLib)\.(\w+_fn_free_\w+)',body));assert len(symbols)==1,(key,symbols)
    row={'kind':'owned_object','freeSymbol':symbols.pop()}
   elif name.startswith('FfiConverterOptional'):
    assert len(deps)==1,key;row={'kind':'optional','item':self.resolve(package,deps[0])}
   elif name.startswith('FfiConverterSequence'):
    assert len(deps)==1,key;row={'kind':'sequence','item':self.resolve(package,deps[0])}
   elif name.startswith('FfiConverterMap'):
    assert len(deps)==2,key;row={'kind':'map','key':self.resolve(package,deps[0]),'value':self.resolve(package,deps[1])}
   elif re.search(r'(\w+)\.values\(\)\[buf.getInt\(\)\s*-\s*1\]',reader):
    enum=re.search(r'(\w+)\.values\(\)',reader)[1];start=re.search(r'enum class '+enum+r'\b',file['text']);assert start,key
    values=block(file['text'],file['text'].index('{',start.end()));names=re.findall(r'^\s*([A-Z]\w*)\s*[,;]',values,re.M);assert names,key
    row={'kind':'enum','variants':[{'tag':index+1,'name':value,'fields':[]} for index,value in enumerate(names)]}
   elif 'when(buf.getInt())' in reader:
    allocation=code[code.index('override fun allocationSize'):code.index('override fun write')];starts=list(re.finditer(r'^\s*(\d+) -> ([\w.]+)',reader,re.M));variants=[]
    for index,start in enumerate(starts):
     end=starts[index+1].start() if index+1<len(starts) else reader.index('else ->',start.end());part=reader[start.end():end];types=re.findall(r'(FfiConverter\w+)\.read\(buf\)',part)
     marker=re.search(r'(?:is\s+)?'+re.escape(start[2])+r'\s*->\s*\{',allocation);assert marker,(key,start[2]);size=block(allocation,marker.end()-1)
     fields=re.findall(r'(FfiConverter\w+)\.allocationSize\(value\.`?(\w+)`?\)',size);assert [kind for kind,_ in fields]==types,(key,start[2],fields,types)
     variants.append({'tag':int(start[1]),'name':start[2].rsplit('.',1)[-1],'fields':[{'name':field,'type':self.resolve(package,kind)} for kind,field in fields]})
    assert variants,key;row={'kind':'enum','variants':variants}
   elif re.search(r'return\s+\w+\s*\(',reader) and (deps or re.fullmatch(r'\s*return\s+\w+\(\)\s*',reader)):
    allocation=code[code.index('override fun allocationSize'):code.index('override fun write')];fields=re.findall(r'(FfiConverter\w+)\.allocationSize\(value\.`?(\w+)`?\)',allocation);assert [kind for kind,_ in fields]==deps,(key,fields,deps)
    row={'kind':'record','fields':[{'name':field,'type':self.resolve(package,kind)} for kind,field in fields]}
   elif name in ['FfiConverterBoolean','FfiConverterByte','FfiConverterUByte','FfiConverterShort','FfiConverterUShort','FfiConverterInt','FfiConverterUInt','FfiConverterLong','FfiConverterULong','FfiConverterFloat','FfiConverterDouble','FfiConverterString','FfiConverterDuration','FfiConverterTimestamp']:
    row={'kind':'primitive','representation':name.removeprefix('FfiConverter'),'reader':reader.strip()}
   else:raise ValueError('Unsupported converter '+key+': '+reader[:160])
  self.schemas[key]=row
  def references(value):
   if isinstance(value,dict):
    for name,item in value.items():
     if name in ['type','item','target','key','value'] and isinstance(item,str) and '.FfiConverter' in item:yield item
     else:yield from references(item)
   elif isinstance(value,list):
    for item in value:yield from references(item)
  for dependency in references(row):self.obtain(dependency)
  self.active.remove(key);return key

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--sdk-version',choices=['26.05.6','26.08.19'],required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);report={'passed':False,'kind':'official-kotlin-modern-timeline-schema-audit','sdkVersion':a.sdk_version,'devicePass':False,'completeTaskPass':False,'agentResult':False};schemas=None
 try:
  schemas=Schemas(a.sdk_version);roots=[schemas.obtain('org.matrix.rustcomponents.sdk.'+name) for name in ['FfiConverterTypeEventTimelineItem','FfiConverterTypeTimelineDiff']]
  (out/'schema.json').write_text(json.dumps({'roots':roots,'types':schemas.schemas},indent=2)+'\n',encoding='utf8')
  report.update(passed=True,types=len(schemas.schemas),ownedObjectTypes=sum(row['kind']=='owned_object' for row in schemas.schemas.values()),sourceFiles=[{'path':str(file['path'].relative_to(ROOT)),'sha256':hashlib.sha256(file['path'].read_bytes()).hexdigest()} for package,file in schemas.files.items() if any(key.startswith(package+'.') for key in schemas.schemas)])
 except BaseException as error:
  report['errorType']=type(error).__name__;report['error']=str(error);report['resolvedTypes']=len(schemas.schemas) if schemas else 0
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));raise SystemExit(0 if report['passed'] else 1)
