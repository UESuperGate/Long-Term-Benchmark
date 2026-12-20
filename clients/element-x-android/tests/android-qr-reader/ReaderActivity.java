package ltb.elementx.qrreader;

import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.Rect;
import android.os.Bundle;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import java.io.InputStream;
import java.io.ByteArrayOutputStream;
import java.util.Arrays;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;
import zxingcpp.BarcodeReader;

/** Exact original reader dependency, public production-encoder pixels only. */
public final class ReaderActivity extends Activity {
    private TextView status;
    private byte[] asset(String name) throws Exception {
        try (InputStream input=getAssets().open(name); ByteArrayOutputStream output=new ByteArrayOutputStream()) {
            byte[] buffer=new byte[8192];int count;
            while((count=input.read(buffer))!=-1)output.write(buffer,0,count);
            return output.toByteArray();
        }
    }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        if(getActionBar()!=null)getActionBar().hide();
        LinearLayout layout=new LinearLayout(this);layout.setOrientation(LinearLayout.VERTICAL);layout.setPadding(24,160,24,24);
        status=new TextView(this);status.setText("Ready: original native QR reader");layout.addView(status);
        Button run=new Button(this);run.setText("Verify original QR reader");layout.addView(run);
        run.setOnClickListener(view->{run.setEnabled(false);new Thread(()->{
            JSONObject report=new JSONObject();JSONArray checks=new JSONArray();boolean passed=false;
            try {
                BarcodeReader reader=new BarcodeReader();
                for(int index=0;index<5;index++) {
                    byte[] expected=asset("case"+index+".bytes"),rgba=asset("case"+index+".rgba");
                    if(rgba.length!=512*512*4)throw new IllegalArgumentException("Invalid public fixture dimensions");
                    int[] pixels=new int[512*512];
                    for(int pixel=0;pixel<pixels.length;pixel++) {
                        int offset=pixel*4;pixels[pixel]=((rgba[offset+3]&255)<<24)|((rgba[offset]&255)<<16)|((rgba[offset+1]&255)<<8)|(rgba[offset+2]&255);
                    }
                    Bitmap image=Bitmap.createBitmap(pixels,512,512,Bitmap.Config.ARGB_8888);
                    boolean equal=false;
                    try {
                        List<BarcodeReader.Result> results=reader.read(image,new Rect(0,0,image.getWidth(),image.getHeight()),0);
                        for(BarcodeReader.Result result:results)if(result.getBytes()!=null){equal=Arrays.equals(result.getBytes(),expected);break;}
                    } finally { image.recycle();Arrays.fill(pixels,0);Arrays.fill(rgba,(byte)0);Arrays.fill(expected,(byte)0); }
                    JSONObject check=new JSONObject();check.put("fixture",index);check.put("bytesEqual",equal);checks.put(check);
                    if(!equal)throw new IllegalStateException("Original reader byte mismatch");
                }
                passed=true;
            } catch(Throwable error) { try {report.put("errorType",error.getClass().getSimpleName());}catch(Exception ignored){} }
            try {report.put("passed",passed);report.put("checks",checks);report.put("cameraClaim",false);report.put("sdkLoginClaim",false);report.put("completeTaskPass",false);}catch(Exception ignored){}
            final String result=report.toString();runOnUiThread(()->status.setText(result));
        },"public-byte-fixtures").start();});
        setContentView(layout);
    }
}
