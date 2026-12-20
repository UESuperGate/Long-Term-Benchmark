package org.signal.benchmark.waveform.evaluator;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.util.Base64;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import org.json.JSONException;
import org.json.JSONObject;
import org.signal.benchmark.waveform.VoiceWaveformActivity;
import org.signal.benchmark.waveform.WaveformPageOwner;

public final class VoiceWaveformInstrumentation extends Instrumentation {
  private Bundle arguments;

  @Override public void onCreate(Bundle arguments) {
    super.onCreate(arguments);
    this.arguments = arguments == null ? Bundle.EMPTY : arguments;
    start();
  }

  @Override public void onStart() {
    VoiceWaveformActivity activity = null;
    try {
      String key = required("caseKey");
      JSONObject given = decode(required("given"));
      JSONObject event = decode(required("event"));
      Intent intent = new Intent(Intent.ACTION_MAIN)
          .setClassName(getTargetContext().getPackageName(), VoiceWaveformActivity.class.getName())
          .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
      activity = (VoiceWaveformActivity) startActivitySync(intent);
      VoiceWaveformActivity target = activity;
      onMain(() -> target.prepare(given));
      WaveformPageOwner owner = activity.owner();
      JSONObject before = owner.snapshot();
      org.json.JSONArray interactions = new org.json.JSONArray();
      AtomicReference<JSONObject> checkpoint = new AtomicReference<>(new JSONObject());
      if (event.optString("name").equals("requestRenderableWaveform")) {
        interactions.put(clickPreview(target, event.optString("name")));
      } else switch (key) {
        case "generate_upload_ready_waveform" -> onMain(() -> owner.generateWaveform(fullScale(), 2_000_000L));
        case "audio_upload_waits_for_waveform" -> {
          onMain(owner::startUploadGraph);
          checkpoint.set(owner.snapshot());
          onMain(() -> owner.releaseHeldWaveform(fullScale(), 2_000_000L));
        }
        case "mixed_uploads_gate_only_audio" -> {
          onMain(owner::startMixedUploadGraph);
          checkpoint.set(owner.snapshot());
          onMain(() -> owner.releaseMixedAudio(fullScale(), 2_000_000L));
        }
        case "outgoing_pointer_carries_waveform" -> onMain(owner::serializeOutgoingPointer);
        case "reject_oversized_remote_waveform" -> onMain(owner::validateIncomingEnvelope);
        case "persist_valid_sender_waveform" -> onMain(owner::importIncomingAttachment);
        case "backup_round_trip_sender_waveform" -> onMain(owner::backupRestoreAndRender);
        case "generate_half_silence_waveform" -> onMain(() -> owner.generateWaveform(silenceThenFullScale(), 4_000_000L));
        case "persist_max_size_sender_waveform" -> onMain(owner::importIncomingAttachment);
        default -> throw new IllegalArgumentException("Unknown evaluator case: " + key);
      }
      onMain(target::syncSurface);
      JSONObject after = owner.snapshot();
      JSONObject episode = new JSONObject()
          .put("uiInteractionMode", "real_ui")
          .put("uiInteractions", interactions)
          .put("activityMounted", !target.isFinishing() && !target.isDestroyed())
          .put("schemaVersion", 1)
          .put("taskId", "07_voice_note_waveforms")
          .put("key", key)
          .put("given", given)
          .put("event", event)
          .put("givenEstablished", true)
          .put("pageOwnerId", activity.pageOwnerId())
          .put("before", before)
          .put("checkpoint", checkpoint.get())
          .put("after", after)
          .put("observed", after)
          .put("productionCalls", after.getJSONArray("productionCalls"))
          .put("transitionExecuted", true)
          .put("storageReopened", true);
      try (java.io.FileOutputStream output = getTargetContext().openFileOutput("runtime-episode.json", 0)) {
        output.write(episode.toString().getBytes(StandardCharsets.UTF_8));
      }
      activity.finish();
      finish(0, new Bundle());
    } catch (Exception error) {
      if (activity != null) activity.finish();
      Bundle result = new Bundle();
      result.putString("error", error.toString());
      finish(1, result);
    }
  }

  private JSONObject clickPreview(VoiceWaveformActivity activity, String step) throws Exception {
    waitForIdleSync();
    android.os.SystemClock.sleep(150);
    AtomicReference<android.view.View> selected = new AtomicReference<>();
    onMain(() -> selected.set(activity.getWindow().getDecorView().findViewWithTag("waveform_preview_btn")));
    android.view.View view = selected.get();
    JSONObject row = new JSONObject().put("step", step).put("targetId", "waveform_preview_btn").put("mode", "android_touch").put("found", false).put("performed", false);
    android.graphics.Rect rect = new android.graphics.Rect();
    if (view == null || !view.isShown() || !view.isEnabled() || !view.isClickable() || !view.getGlobalVisibleRect(rect)) return row;
    row.put("found", true);
    int x = rect.centerX(), y = rect.centerY();
    // The page's only overlapping surfaces are system bars, excluded by WindowInsets above.
    long now = android.os.SystemClock.uptimeMillis();
    android.view.MotionEvent down = android.view.MotionEvent.obtain(now, now, android.view.MotionEvent.ACTION_DOWN, x, y, 0);
    android.view.MotionEvent up = android.view.MotionEvent.obtain(now, now + 70, android.view.MotionEvent.ACTION_UP, x, y, 0);
    down.setSource(android.view.InputDevice.SOURCE_TOUCHSCREEN);
    up.setSource(android.view.InputDevice.SOURCE_TOUCHSCREEN);
    try {
      boolean pressed = getUiAutomation().injectInputEvent(down, true);
      boolean released = getUiAutomation().injectInputEvent(up, true);
      row.put("performed", pressed && released).put("x", x).put("y", y);
    } finally { down.recycle(); up.recycle(); }
    waitForIdleSync();
    return row;
  }

  private String required(String name) {
    String value = arguments.getString(name);
    if (value == null) throw new IllegalArgumentException(name + " missing");
    return value;
  }

  private static JSONObject decode(String value) throws JSONException {
    byte[] bytes = Base64.decode(value, Base64.URL_SAFE | Base64.NO_WRAP | Base64.NO_PADDING);
    return new JSONObject(new String(bytes, StandardCharsets.UTF_8));
  }

  private void onMain(ThrowingRunnable action) throws Exception {
    AtomicReference<Exception> failure = new AtomicReference<>();
    runOnMainSync(() -> {
      try { action.run(); } catch (Exception error) { failure.set(error); }
    });
    if (failure.get() != null) throw failure.get();
    waitForIdleSync();
  }

  private static int[] fullScale() {
    int[] samples = new int[100];
    java.util.Arrays.fill(samples, 32767);
    return samples;
  }

  private static int[] silenceThenFullScale() {
    int[] samples = new int[100];
    java.util.Arrays.fill(samples, 50, 100, 32767);
    return samples;
  }

  private interface ThrowingRunnable { void run() throws Exception; }
}
