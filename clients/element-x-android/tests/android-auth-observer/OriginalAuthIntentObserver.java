package ltb.elementx.authobserver;

import android.app.Instrumentation;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.os.SystemClock;
import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import org.json.JSONObject;

/** Test-only transport observer. Never changes an Intent or returns a result. */
public final class OriginalAuthIntentObserver extends Instrumentation {
    private Bundle arguments;
    private volatile boolean captured;
    private volatile boolean writeFailed;
    @Override public void onCreate(Bundle args) { arguments=args; start(); }
    @Override public void onStart() {
        final String nonce=arguments.getString("nonce", "");
        if(!nonce.matches("[a-f0-9]{32}")) { finish(2,new Bundle()); return; }
        final File target=new File(getTargetContext().getFilesDir(),"ltb-auth-intent-"+nonce+".json");
        final File stop=new File(getTargetContext().getFilesDir(),"ltb-auth-intent-"+nonce+".stop");
        final ActivityMonitor monitor=new ActivityMonitor() {
            @Override public ActivityResult onStartActivity(Intent intent) {
                Uri uri=intent.getData();
                if(uri!=null && "android.intent.action.VIEW".equals(intent.getAction())
                        && "http".equals(uri.getScheme()) && "127.0.0.1:18886".equals(uri.getAuthority())
                        && "/oauth/authorize".equals(uri.getPath()) && uri.getFragment()==null) {
                    try {
                        JSONObject record=new JSONObject();
                        record.put("source","actual_sdk_activity_intent");
                        record.put("originalUri",uri.toString());
                        record.put("observedElapsedRealtime",SystemClock.elapsedRealtime());
                        record.put("intentModified",false);
                        record.put("activityResultSubstituted",false);
                        try(FileOutputStream stream=new FileOutputStream(target)) {
                            stream.write(record.toString().getBytes(StandardCharsets.UTF_8));
                            stream.getFD().sync();
                        }
                        captured=true;
                    } catch(Throwable error) { writeFailed=true; }
                }
                // null lets Android continue the original SDK-created activity.
                return null;
            }
        };
        addMonitor(monitor);
        Bundle status=new Bundle();status.putString("observerReady","true");sendStatus(1,status);
        try {
            Intent launch=getTargetContext().getPackageManager().getLaunchIntentForPackage(getTargetContext().getPackageName());
            if(launch==null)throw new IllegalStateException("Missing target launcher");
            startActivitySync(launch);
            long deadline=SystemClock.elapsedRealtime()+240000;
            while(!stop.exists() && SystemClock.elapsedRealtime()<deadline)SystemClock.sleep(100);
        } catch(Throwable error) { writeFailed=true; }
        finally {
            removeMonitor(monitor);
            Bundle result=new Bundle();result.putString("actualIntentCaptured",Boolean.toString(captured));
            result.putString("observerWriteFailed",Boolean.toString(writeFailed));
            finish(writeFailed?2:0,result);
        }
    }
}
