package android.os;
public final class Parcel {
 public String readString8(){throw unavailable();}
 public int readInt(){throw unavailable();}
 public void writeString8(String value){throw unavailable();}
 public void writeInt(int value){throw unavailable();}
 private static UnsupportedOperationException unavailable(){return new UnsupportedOperationException("Android Parcel is not a media-worker operation");}
}
