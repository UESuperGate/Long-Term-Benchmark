"""Emit strict C++ readers from verified version-specific UniFFI schemas."""
from pathlib import Path
import argparse,hashlib,json,re
from generate_modern_timeline_schema import Schemas

def function(key):return 'read_'+re.sub(r'\W','_',key)
def emit(schemas):
 lines=['// Generated from pinned official Kotlin read/allocationSize contracts.','// Owned handles retain their exact SDK free symbol.','using modern_timeline::Value;using modern_timeline::Reader;']
 for key in sorted(schemas):lines.append('static Value '+function(key)+'(Reader&);')
 for key,row in sorted(schemas.items()):
  lines.append('static Value '+function(key)+'(Reader&r){');kind=row['kind']
  if kind=='alias':lines.append('return '+function(row['target'])+'(r);')
  elif kind=='owned_object':lines.append('return r.owned('+json.dumps(row['freeSymbol'])+');')
  elif kind=='optional':lines.append('if(!r.present())return {};return '+function(row['item'])+'(r);')
  elif kind=='sequence':lines.append('Value v=Value::sequence();auto count=r.count();v.items.reserve(count);for(size_t i=0;i<count;i++)v.items.push_back('+function(row['item'])+'(r));return v;')
  elif kind=='map':lines.append('Value v=Value::mapping();auto count=r.count();for(size_t i=0;i<count;i++){auto key='+function(row['key'])+'(r);auto value='+function(row['value'])+'(r);Value entry=Value::record();entry.fields.emplace("key",std::move(key));entry.fields.emplace("value",std::move(value));v.items.push_back(std::move(entry));}return v;')
  elif kind=='primitive':
   name=row['representation'];sizes={'Byte':1,'UByte':1,'Short':2,'UShort':2,'Int':4,'UInt':4,'Long':8,'ULong':8}
   if name in sizes:lines.append('return Value::'+('number(r.number(' if name.startswith('U') else 'signed_number(r.signed_number(')+str(sizes[name])+'));')
   elif name=='String':lines.append('return Value::string(r.string());')
   elif name=='Boolean':lines.append('return Value::flag(r.present());')
   elif name in ['Float','Double']:lines.append('return Value::floating(r.floating('+('4' if name=='Float' else '8')+'));')
   elif name=='Duration':lines.append('auto seconds=r.signed_number(8);auto nanos=r.signed_number(4);if(seconds<0||nanos<0)throw std::runtime_error("SDK duration exceeds Kotlin supported range");Value v=Value::record();v.fields.emplace("seconds",Value::number(uint64_t(seconds)));v.fields.emplace("nanoseconds",Value::number(uint64_t(nanos)));return v;')
   else:raise ValueError('Unsupported timeline primitive '+name)
  elif kind in ['record','enum']:
   if kind=='enum':lines.append('auto tag=r.number(4);switch(tag){')
   for variant in row['variants'] if kind=='enum' else [{'fields':row['fields']}]:
    if kind=='enum':lines.append('case '+str(variant['tag'])+':{Value v=Value::variant('+json.dumps(variant['name'])+','+str(variant['tag'])+');')
    else:lines.append('Value v=Value::record();')
    for field in variant['fields']:lines.append('v.fields.emplace('+json.dumps(field['name'])+','+function(field['type'])+'(r));')
    lines.append('return v;'+('}' if kind=='enum' else ''))
   if kind=='enum':lines.append('default:throw std::runtime_error("Unknown SDK timeline enum variant");}')
  else:raise ValueError(kind)
  lines.append('}')
 return '\n'.join(lines)+'\n'

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--sdk-version',choices=['26.05.6','26.08.19'],required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
 schema=Schemas(a.sdk_version);roots=[schema.obtain('org.matrix.rustcomponents.sdk.'+name) for name in ['FfiConverterOptionalTypeEventTimelineItem','FfiConverterSequenceTypeTimelineDiff','FfiConverterTypeRoomInfo']];code=emit(schema.schemas);(out/'timeline_readers.inc').write_text(code,encoding='utf8');(out/'schema.json').write_text(json.dumps({'roots':roots,'types':schema.schemas},indent=2)+'\n',encoding='utf8')
 report={'passed':True,'kind':'generated-modern-timeline-readers','sdkVersion':a.sdk_version,'types':len(schema.schemas),'ownedObjectTypes':sum(row['kind']=='owned_object' for row in schema.schemas.values()),'generatedSourceSha256':hashlib.sha256((out/'timeline_readers.inc').read_bytes()).hexdigest(),'nativeCompilePass':False,'devicePass':False,'completeTaskPass':False,'agentResult':False}
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
