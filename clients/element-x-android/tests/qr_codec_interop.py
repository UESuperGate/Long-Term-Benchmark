"""Exercise the production byte encoder against the original Java ZXing reader.

Host interoperability only: this does not claim NAPI, camera, SDK or task pass.
"""
from pathlib import Path
import argparse,ctypes,hashlib,json,os,shutil,subprocess,sys
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--encoder-source',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=out/'project';project.mkdir();encoder=a.encoder_source.resolve();core=ROOT/'clients/element-x-android/native/qr_codec_core.hpp'
report={'passed':False,'kind':'host-binary-qr-original-zxing-interoperability','agentResult':False,'completeTaskPass':False,'fullClientParity':False,'nativeSdkSessionPass':False,'devicePass':False,'productionCoreSha256':hashlib.sha256(core.read_bytes()).hexdigest(),'checks':[]};phase='source'
try:
 dependency=json.loads((core.parent/'qr_codec_dependency.json').read_text());assert subprocess.check_output(['git','-C',str(encoder),'rev-parse','HEAD'],text=True).strip()==dependency['encoder']['commit'];assert not subprocess.check_output(['git','-C',str(encoder),'diff','--name-only','HEAD'],text=True).strip()
 if os.name=='nt':
  from ctypes import wintypes
  kernel=ctypes.windll.kernel32;kernel.GetCurrentProcess.restype=wintypes.HANDLE;kernel.SetPriorityClass.argtypes=[wintypes.HANDLE,wintypes.DWORD];assert kernel.SetPriorityClass(kernel.GetCurrentProcess(),0x4000)
 # Extract the exact production encoder function; no duplicate encoder logic.
 text=core.read_text(encoding='utf8').split('inline std::vector<uint8_t> decode(')[0]+'}\n'
 for name in ['ReadBarcode.h','ReaderOptions.h','ImageView.h']:text=text.replace('#include "'+name+'"\n','')
 (project/'encode_only.hpp').write_text(text,encoding='utf8')
 for name in ['qrcodegen.hpp','qrcodegen.cpp']:shutil.copy2(encoder/'cpp'/name,project/name)
 (project/'producer.cpp').write_text(r'''
#include "encode_only.hpp"
#include <fstream>
#include <iostream>
#include <string>
int main(int argc,char**argv){
 if(argc!=2)return 1;std::string root=argv[1];
 std::vector<std::vector<uint8_t>> cases={{0},{},{},{'M','A','T','R','I','X',0,2},{}};
 for(int index=0;index<256;index++)cases[1].push_back(uint8_t(index));
 for(int index=0;index<128;index++)cases[2].push_back(uint8_t(73*index+19));
 for(int index=0;index<160;index++)cases[3].push_back(uint8_t(index));
 for(int index=0;index<2000;index++)cases[4].push_back(uint8_t(149*index+37));
 for(size_t index=0;index<cases.size();index++){
  auto pixels=ElementQr::encode(cases[index],512);std::string prefix=root+"/case"+std::to_string(index);
  std::ofstream payload(prefix+".bytes",std::ios::binary);payload.write((const char*)cases[index].data(),cases[index].size());
  std::ofstream image(prefix+".rgba",std::ios::binary);image.write((const char*)pixels.data(),pixels.size());
  if(pixels.size()!=512*512*4)return 2;
 }
 int rejected=0;for(int side:{127,1025})try{ElementQr::encode({0},side);}catch(const std::exception&){rejected++;}
 try{ElementQr::encode({},512);}catch(const std::exception&){rejected++;}
 if(rejected!=3)return 3;std::cout<<"encoded=5 rejected=3";
}
''',encoding='utf8')
 (project/'RawQrInterop.java').write_text(r'''
import com.google.zxing.*;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.qrcode.QRCodeReader;
import com.google.zxing.qrcode.QRCodeWriter;
import com.google.zxing.common.BitMatrix;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import java.io.ByteArrayOutputStream;
public class RawQrInterop {
 static void verify(int[] pixels,byte[] expected,boolean pure) throws Exception {
  Map<DecodeHintType,Object> hints=new EnumMap<>(DecodeHintType.class);hints.put(DecodeHintType.TRY_HARDER,Boolean.TRUE);if(pure)hints.put(DecodeHintType.PURE_BARCODE,Boolean.TRUE);
  Result result=new QRCodeReader().decode(new BinaryBitmap(new HybridBinarizer(new RGBLuminanceSource(512,512,pixels))),hints);
  Object segments=result.getResultMetadata().get(ResultMetadataType.BYTE_SEGMENTS);
  if(!(segments instanceof List<?>))throw new AssertionError("No raw byte segments");
  ByteArrayOutputStream decoded=new ByteArrayOutputStream();for(Object segment:(List<?>)segments)decoded.write((byte[])segment);
  if(!Arrays.equals(expected,decoded.toByteArray()))throw new AssertionError("Raw payload changed");
 }
 public static void main(String[] arguments) throws Exception {
  int regressions=0;
  for(int index=0;index<5;index++){
   Path prefix=Paths.get(arguments[0],"case"+index);byte[] expected=Files.readAllBytes(Paths.get(prefix+".bytes"));byte[] rgba=Files.readAllBytes(Paths.get(prefix+".rgba"));
   if(rgba.length!=512*512*4)throw new AssertionError("Wrong image size");int[] pixels=new int[512*512];
   for(int position=0;position<pixels.length;position++)pixels[position]=0xff000000|((rgba[position*4]&255)<<16)|((rgba[position*4+1]&255)<<8)|(rgba[position*4+2]&255);
   BitMatrix original=new QRCodeWriter().encode(new String(expected,StandardCharsets.ISO_8859_1),BarcodeFormat.QR_CODE,512,512);int[] reference=new int[512*512];
   for(int y=0;y<512;y++)for(int x=0;x<512;x++)reference[y*512+x]=original.get(x,y)?0xff000000:0xffffffff;
   String generated="pass",baseline="pass";
   try{verify(pixels,expected,false);}catch(ReaderException error){generated=error.getClass().getSimpleName();}
   try{verify(reference,expected,false);}catch(ReaderException error){baseline=error.getClass().getSimpleName();}
   verify(pixels,expected,true);verify(reference,expected,true);
   if(!generated.equals("pass")&&baseline.equals("pass"))regressions++;
   System.out.println("case="+index+" generated="+generated+" original="+baseline+" pureBytes=pass");
  }
  if(regressions!=0)throw new AssertionError("Detector regressions="+regressions);
 }
}
''',encoding='utf8')
 compiler=Path('D:/longterm_benchmark/.tools/llvm-mingw-20250305-msvcrt-x86_64/bin/x86_64-w64-mingw32-clang++.exe');java=Path('D:/longterm_benchmark/.tools/temurin21/jdk-21.0.13.1+2/bin');jars=list(Path('D:/longterm_benchmark/.tools/gradle-cache/caches/modules-2/files-2.1/com.google.zxing/core/3.5.4').rglob('core-3.5.4.jar'));assert len(jars)==1;jar=jars[0]
 report['referenceVersion']='com.google.zxing:core:3.5.4';report['referenceJarSha256']=hashlib.sha256(jar.read_bytes()).hexdigest();report['encoderCommit']=dependency['encoder']['commit']
 commands=[('compile-production-encoder',[str(compiler),'-std=c++17','-O2','-static',str(project/'producer.cpp'),str(project/'qrcodegen.cpp'),'-o',str(project/'producer.exe')]),('encode-fixtures',[str(project/'producer.exe'),str(project)]),('compile-original-reader',[str(java/'javac.exe'),'-cp',str(jar),str(project/'RawQrInterop.java')]),('decode-original-reader',[str(java/'java.exe'),'-Xmx96m','-cp',str(project)+os.pathsep+str(jar),'RawQrInterop',str(project)])]
 for phase,command in commands:
  with (out/(phase+'.log')).open('w',encoding='utf8') as log:result=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT)
  assert result.returncode==0,phase+' failed'
  report['checks'].append({'name':phase,'passed':True})
 report['detectorComparisons']=(out/'decode-original-reader.log').read_text(encoding='utf8').splitlines()
 report.update(passed=True,rawByteCases=5,all256ByteValuesIncluded=True,nulByteIncluded=True,c1ControlBytesIncluded=True,invalidInputsRejected=3)
except BaseException as error:report['failedPhase']=phase;report['errorType']=type(error).__name__
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
