package org.longterm.signal.sendercertref830;
import android.app.*;import android.os.Bundle;import android.system.Os;import android.util.Base64;import java.io.*;import java.lang.reflect.*;import java.util.*;import org.json.*;
/** Reflection into the original target APK only; private issuer bytes never enter results. */
public final class SenderCertificateReference extends Instrumentation {
 private Bundle arguments;public void onCreate(Bundle b){super.onCreate(b);arguments=b==null?new Bundle():b;start();}
 static void check(boolean b){if(!b)throw new AssertionError("Original certificate API mismatch");}
 static String b64(byte[] b){return Base64.encodeToString(b,Base64.NO_WRAP);}
 static Object publicKey(Object key,Class<?> type)throws Exception{return type.getMethod("publicKey").invoke(key);}
 static byte[] serialized(Object value)throws Exception{return (byte[])value.getClass().getMethod("getSerialized").invoke(value);}
 Object privateKey(Class<?> type,File directory,String name)throws Exception {
  File path=new File(directory,name);check(path.getCanonicalFile().getParentFile().equals(directory));byte[] raw=null;
  try{if(path.exists()){check(path.isFile()&&path.length()==32);raw=new byte[32];try(DataInputStream in=new DataInputStream(new FileInputStream(path))){in.readFully(raw);check(in.read()==-1);}return type.getConstructor(byte[].class).newInstance((Object)raw);}
   Object generated=type.getMethod("generate").invoke(null);raw=(byte[])type.getMethod("serialize").invoke(generated);check(raw.length==32&&path.createNewFile());Os.chmod(path.getPath(),0600);try(FileOutputStream out=new FileOutputStream(path)){out.write(raw);out.getFD().sync();}return generated;
  }finally{if(raw!=null)Arrays.fill(raw,(byte)0);}
 }
 static boolean rejects(Object validator,Method validate,Object certificate,long time,Class<?> invalid)throws Exception {
  try{validate.invoke(validator,certificate,time);return false;}catch(InvocationTargetException e){if(invalid.isInstance(e.getCause()))return true;throw e;}
 }
 public void onStart(){JSONObject result=new JSONObject();try{
  ClassLoader l=getTargetContext().getClassLoader();Class<?> priv=l.loadClass("org.signal.libsignal.protocol.ecc.ECPrivateKey"),pub=l.loadClass("org.signal.libsignal.protocol.ecc.ECPublicKey"),server=l.loadClass("org.signal.libsignal.metadata.certificate.ServerCertificate"),sender=l.loadClass("org.signal.libsignal.metadata.certificate.SenderCertificate"),validatorType=l.loadClass("org.signal.libsignal.metadata.certificate.CertificateValidator"),invalid=l.loadClass("org.signal.libsignal.metadata.certificate.InvalidCertificateException");
  File files=getTargetContext().getFilesDir().getCanonicalFile(),dir=new File(files,"ltb-fixture-issuer").getCanonicalFile();check(dir.getPath().equals(files.getPath()+"/ltb-fixture-issuer"));check(dir.isDirectory()||dir.mkdir());Os.chmod(dir.getPath(),0700);
  Object root=privateKey(priv,dir,"root.key"),signing=privateKey(priv,dir,"server.key"),rootPublic=publicKey(root,priv),serverPublic=publicKey(signing,priv);byte[] rootBytes=(byte[])pub.getMethod("serialize").invoke(rootPublic);check(rootBytes.length==33);
  Object cert=server.getConstructor(priv,int.class,pub).newInstance(root,1,serverPublic),validator=validatorType.getConstructor(pub).newInstance(rootPublic);validatorType.getMethod("validate",server).invoke(validator,cert);
  result.put("rootPublicKey",b64(rootBytes)).put("serverCertificate",b64(serialized(cert))).put("rootPrivatePath","files/ltb-fixture-issuer/root.key").put("serverPrivatePath","files/ltb-fixture-issuer/server.key").put("privateBorrowCleared",true).put("serverChainValidated",true).put("cryptoImplementation","frozen-target-apk-reflection-only");
  if("issue".equals(arguments.getString("mode","bootstrap"))){
   String uuid=arguments.getString("account",""),number=arguments.getString("number",""),identityText=arguments.getString("identity","");check(UUID.fromString(uuid).toString().equals(uuid.toLowerCase(Locale.US))&&number.matches("\\+[1-9][0-9]{6,14}"));byte[] identity=Base64.decode(identityText,0);check(identity.length==33&&identity[0]==5);Object senderPublic=pub.getConstructor(byte[].class).newInstance((Object)identity);
   long now=System.currentTimeMillis(),expiry=Long.parseLong(arguments.getString("expirationMs",Long.toString(now+2L*86400000)));check(expiry>now&&expiry-now<=3L*86400000);
   Method issue=null;for(Method m:server.getMethods()){Class<?>[] t=m.getParameterTypes();if(m.getName().equals("issue")&&t.length==6&&t[0]==priv&&t[1]==String.class&&t[3]==int.class&&t[4]==pub&&t[5]==long.class){check(issue==null);issue=m;}}check(issue!=null);
   Class<?> optional=issue.getParameterTypes()[2];Object present=optional.getMethod("of",Object.class).invoke(null,number),empty=optional.getMethod("empty").invoke(null);check(optional.isInstance(present)&&optional.isInstance(empty));
   Object withNumber=issue.invoke(cert,signing,uuid,present,1,senderPublic,expiry),aciOnly=issue.invoke(cert,signing,uuid,empty,1,senderPublic,expiry);Method validate=validatorType.getMethod("validate",sender,long.class);validate.invoke(validator,withNumber,now);validate.invoke(validator,aciOnly,now);
   Object wrongPrivate=priv.getMethod("generate").invoke(null),wrong=validatorType.getConstructor(pub).newInstance(publicKey(wrongPrivate,priv));check(rejects(wrong,validate,withNumber,now,invalid));check(rejects(validator,validate,withNumber,expiry+1,invalid));
   byte[] corrupt=serialized(withNumber).clone();corrupt[corrupt.length-1]^=1;boolean rejected=false;try{Object bad=sender.getConstructor(byte[].class).newInstance((Object)corrupt);rejected=rejects(validator,validate,bad,now,invalid);}catch(InvocationTargetException e){if(invalid.isInstance(e.getCause()))rejected=true;else throw e;}check(rejected);
   result.put("mode","issue").put("account",uuid).put("number",number).put("identityPublicKey",identityText).put("expirationMs",expiry).put("optionalRuntimeClass",optional.getName()).put("senderCertificate",b64(serialized(withNumber))).put("senderCertificateAciOnly",b64(serialized(aciOnly))).put("validChainsValidated",true).put("wrongRootRejected",true).put("expiredRejected",true).put("tamperRejected",true);
  }else{check("bootstrap".equals(arguments.getString("mode","bootstrap")));result.put("mode","bootstrap");}
  result.put("passed",true);
 }catch(Throwable t){while(t instanceof InvocationTargetException&&t.getCause()!=null)t=t.getCause();try{result.put("passed",false).put("errorType",t.getClass().getName());}catch(Exception ignored){}}
 try(FileOutputStream out=new FileOutputStream(new File(getTargetContext().getFilesDir(),"sender-certificate-reference-result.json"))){out.write(result.toString(2).getBytes("UTF-8"));out.getFD().sync();}catch(Exception t){try{result.put("passed",false).put("writeErrorType",t.getClass().getName());}catch(Exception ignored){}}
 Bundle b=new Bundle();b.putString("senderCertificateReference",result.toString());finish(Activity.RESULT_OK,b);}
}
