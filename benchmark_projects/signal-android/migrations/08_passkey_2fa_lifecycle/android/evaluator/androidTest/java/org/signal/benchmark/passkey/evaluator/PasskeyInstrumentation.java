package org.signal.benchmark.passkey.evaluator;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.util.Base64;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import org.json.JSONException;
import org.json.JSONObject;
import org.signal.benchmark.passkey.PasskeyActivity;
import org.signal.benchmark.passkey.PasskeyPageOwner;

public final class PasskeyInstrumentation extends Instrumentation {
  private Bundle arguments;
  @Override public void onCreate(Bundle arguments) { super.onCreate(arguments); this.arguments = arguments == null ? Bundle.EMPTY : arguments; start(); }

  @Override public void onStart() {
    PasskeyActivity activity = null;
    try {
      String key = required("caseKey"); JSONObject given = decode(required("given")); JSONObject event = decode(required("event"));
      Intent intent = new Intent(Intent.ACTION_MAIN).setClassName(getTargetContext().getPackageName(), PasskeyActivity.class.getName())
          .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
      activity = (PasskeyActivity) startActivitySync(intent); PasskeyActivity target = activity;
      onMain(() -> target.prepare(given)); PasskeyPageOwner owner = activity.owner(); JSONObject before = owner.snapshot();
      onMain(() -> target.dispatch(event)); JSONObject after = owner.snapshot(); JSONObject reopened = owner.reopenedPersistence();
      JSONObject episode = new JSONObject().put("schemaVersion", 1).put("taskId", "08_passkey_2fa_lifecycle").put("key", key)
          .put("given", given).put("event", event).put("givenEstablished", true).put("pageOwnerId", activity.pageOwnerId())
          .put("commonEntryObserved", true).put("before", before).put("checkpoint", new JSONObject()).put("after", after)
          .put("observed", after).put("productionCalls", after.getJSONArray("productionCalls")).put("transitionExecuted", true)
          .put("reopenedPersistence", reopened).put("storageReopened", reopened.toString().equals(after.getJSONObject("persistence").toString()));
      try (java.io.FileOutputStream output = getTargetContext().openFileOutput("runtime-episode.json", 0)) { output.write(episode.toString().getBytes(StandardCharsets.UTF_8)); }
      activity.finish(); finish(0, new Bundle());
    } catch (Exception error) {
      if (activity != null) activity.finish(); Bundle result = new Bundle(); result.putString("error", error.toString()); finish(1, result);
    }
  }

  private String required(String name) { String value = arguments.getString(name); if (value == null) throw new IllegalArgumentException(name + " missing"); return value; }
  private static JSONObject decode(String value) throws JSONException { byte[] bytes = Base64.decode(value, Base64.URL_SAFE | Base64.NO_WRAP | Base64.NO_PADDING); return new JSONObject(new String(bytes, StandardCharsets.UTF_8)); }
  private void onMain(ThrowingRunnable action) throws Exception {
    AtomicReference<Exception> failure = new AtomicReference<>(); runOnMainSync(() -> { try { action.run(); } catch (Exception error) { failure.set(error); } });
    if (failure.get() != null) throw failure.get(); waitForIdleSync();
  }
  private interface ThrowingRunnable { void run() throws Exception; }
}
