"""Prepare strict OS boundary declarations for unchanged Android URI/JSON.

Media parsing keeps the complete Android37 Uri/UriCodec and JSON sources.
Parcel/filesystem/intent-permission APIs are deliberately unavailable on a
worker and throw if reached. Annotations are type metadata. Log warnings are
collected rather than turning a recoverable Android parse warning into failure.
This does not provide an Android or converted-runtime parity claim.
"""
import argparse, hashlib, json
from pathlib import Path
BASE=Path(__file__).parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence',type=Path,required=True)
args=parser.parse_args();out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
(out/'prepare_android_media_jcl.py').write_bytes(Path(__file__).read_bytes())
dest=BASE/'android-media-ports-v1';dest.mkdir(exist_ok=False)
files={
'android/os/Parcel.java': '''package android.os;
public final class Parcel {
 public String readString8(){throw unavailable();}
 public int readInt(){throw unavailable();}
 public void writeString8(String value){throw unavailable();}
 public void writeInt(int value){throw unavailable();}
 private static UnsupportedOperationException unavailable(){return new UnsupportedOperationException("Android Parcel is not a media-worker operation");}
}
''',
'android/os/Environment.java': '''package android.os;
public final class Environment {
 public static boolean isExternalStorageEmulated(){throw unavailable();}
 public static java.io.File getLegacyExternalStorageDirectory(){throw unavailable();}
 public static java.io.File getExternalStorageDirectory(){throw unavailable();}
 private static UnsupportedOperationException unavailable(){return new UnsupportedOperationException("Android filesystem policy requires a native platform operation");}
}
''',
'android/os/StrictMode.java': '''package android.os;
public final class StrictMode {
 public static void onFileUriExposed(android.net.Uri uri,String location){throw new UnsupportedOperationException("Android file URI policy is not a media parser operation");}
 public static void onContentUriWithoutPermission(android.net.Uri uri,String location){throw new UnsupportedOperationException("Android content URI policy is not a media parser operation");}
}
''',
'android/content/Intent.java': '''package android.content;
public final class Intent {
 public static boolean isAccessUriMode(int flags){throw new UnsupportedOperationException("Android intent permission checks require the native OS");}
}
''',
'android/content/pm/Flags.java': 'package android.content.pm; public final class Flags {}\n',
'android/util/Log.java': '''package android.util;
public final class Log {
 public static final java.util.List<String> warnings=new java.util.ArrayList<String>();
 public static int w(String tag,String message,Throwable error){warnings.add(tag+": "+message+" "+error.toString());return 0;}
}
''',
'android/annotation/SystemApi.java': '''package android.annotation;
public @interface SystemApi {
 public enum Client { PRIVILEGED_APPS, MODULE_LIBRARIES, SYSTEM_SERVER }
 Client client() default Client.PRIVILEGED_APPS;
}
''',
'android/compat/annotation/UnsupportedAppUsage.java': 'package android.compat.annotation; public @interface UnsupportedAppUsage {}\n',
}
for package in ('android.annotation','libcore.util'):
 for name in ('NonNull','Nullable'):
  files[package.replace('.','/')+'/'+name+'.java']='package '+package+';\n@java.lang.annotation.Target({java.lang.annotation.ElementType.TYPE_USE,java.lang.annotation.ElementType.PARAMETER,java.lang.annotation.ElementType.METHOD,java.lang.annotation.ElementType.FIELD})\npublic @interface '+name+' {}\n'
records=[]
for relative,text in files.items():
 target=dest/relative;target.parent.mkdir(parents=True,exist_ok=True);target.write_text(text,encoding='utf8')
 records.append({'path':relative,'sha256':hashlib.sha256(target.read_bytes()).hexdigest()})
originals={str(p.relative_to(BASE)):hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted((BASE/'android37').rglob('*.java'))}
assert len(originals)==8
report={'prepared':True,'compiled':False,'converted':False,'androidNativeCompared':False,
 'completeOriginalSourceHashes':originals,'adapterSourceHashes':records,
 'boundary':'Only type metadata, warning sink and fail-closed unavailable non-media OS operations. No original Uri/UriCodec/JSON body changed or namespace rewritten.',
 'remaining':['Compile/link complete original sources','Actual Android URI/JSON differential','Converted media worker integration and native UI']}
(dest/'boundary.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps({'prepared':True,'completeSources':len(originals),'ports':len(records),'compiled':False}))
