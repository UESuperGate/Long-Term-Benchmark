package android.os;
public final class Environment {
 public static boolean isExternalStorageEmulated(){throw unavailable();}
 public static java.io.File getLegacyExternalStorageDirectory(){throw unavailable();}
 public static java.io.File getExternalStorageDirectory(){throw unavailable();}
 private static UnsupportedOperationException unavailable(){return new UnsupportedOperationException("Android filesystem policy requires a native platform operation");}
}
