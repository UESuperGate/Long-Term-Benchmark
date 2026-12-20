package android.os;
public final class StrictMode {
 public static void onFileUriExposed(android.net.Uri uri,String location){throw new UnsupportedOperationException("Android file URI policy is not a media parser operation");}
 public static void onContentUriWithoutPermission(android.net.Uri uri,String location){throw new UnsupportedOperationException("Android content URI policy is not a media parser operation");}
}
