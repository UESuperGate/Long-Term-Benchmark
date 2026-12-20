"""Read ELF runtime sections using views, without allocating section copies."""
import hashlib,mmap,struct

def digest(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()

def runtime_image(path):
 with path.open('rb') as stream,mmap.mmap(stream.fileno(),0,access=mmap.ACCESS_READ) as data:
  assert data[:6]==b'\x7fELF\x02\x01'
  phoff,shoff=struct.unpack_from('<QQ',data,32);phsize,phcount,shsize,shcount,strings_index=struct.unpack_from('<HHHHH',data,54)
  assert shsize==64 and shcount>0 and strings_index<shcount
  headers=[struct.unpack_from('<IIQQQQIIQQ',data,shoff+index*shsize) for index in range(shcount)]
  names_header=headers[strings_index];names=data[names_header[4]:names_header[4]+names_header[5]];allocated={}
  for header in headers:
   name_offset,kind,flags,address,offset,size,link,info,alignment,entry_size=header
   if not flags&2:continue
   name=names[name_offset:names.find(b'\0',name_offset)].decode('utf8') if name_offset else ''
   row={'kind':kind,'flags':flags,'address':address,'size':size,'alignment':alignment,'entrySize':entry_size}
   if kind!=8:row['sha256']=hashlib.sha256(memoryview(data)[offset:offset+size]).hexdigest()
   allocated[name]=row
  return {'type':struct.unpack_from('<H',data,16)[0],'osAbi':data[7],'abiVersion':data[8],'machine':struct.unpack_from('<H',data,18)[0],'entry':struct.unpack_from('<Q',data,24)[0],'flags':struct.unpack_from('<I',data,48)[0],'programHeaderSha256':hashlib.sha256(memoryview(data)[phoff:phoff+phsize*phcount]).hexdigest(),'allocatedSections':allocated}

def defined_symbols(path,wanted):
 found=set()
 with path.open('rb') as stream,mmap.mmap(stream.fileno(),0,access=mmap.ACCESS_READ) as data:
  assert data[:6]==b'\x7fELF\x02\x01';shoff=struct.unpack_from('<Q',data,40)[0];shsize,shcount=struct.unpack_from('<HH',data,58);assert shsize==64
  headers=[struct.unpack_from('<IIQQQQIIQQ',data,shoff+index*shsize) for index in range(shcount)]
  for header in headers:
   if header[1]!=11:continue
   strings=headers[header[6]];base,size,entry=header[4],header[5],header[9];assert entry==24
   for offset in range(base,base+size,entry):
    name,info,other,index=struct.unpack_from('<IBBH',data,offset)
    if not index or info>>4 not in [1,2]:continue
    start=strings[4]+name;end=data.find(b'\0',start,strings[4]+strings[5]);assert end>=start
    value=data[start:end].decode('utf8')
    if value in wanted:found.add(value)
 return found
