package android.util;
public final class Log {
 public static final java.util.List<String> warnings=new java.util.ArrayList<String>();
 public static int w(String tag,String message,Throwable error){warnings.add(tag+": "+message+" "+error.toString());return 0;}
}
