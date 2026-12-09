package org.signal.benchmark.passkey.evaluator;

import android.app.Instrumentation;
import android.content.Intent;
import android.graphics.Rect;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Base64;
import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.atomic.AtomicReference;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;
import org.signal.benchmark.passkey.PasskeyActivity;
import org.signal.benchmark.passkey.PasskeyPageOwner;

/**
 * Evaluator-owned instrumentation for 08_passkey_2fa_lifecycle.
 * Drives user UI steps via real OS touch/input/key injection (UiAutomation.injectInputEvent)
 * when uiInteractionMode == "real_ui", with zero silent fallback to dispatch, while keeping
 * external platform/service callbacks on the Activity/owner fixture boundary.
 */
public final class PasskeyInstrumentation extends Instrumentation {
  private static final Pattern TEMPLATE_PATTERN = Pattern.compile("\\{([A-Za-z0-9_]+)\\}");
  private Bundle arguments;

  @Override
  public void onCreate(Bundle arguments) {
    super.onCreate(arguments);
    this.arguments = arguments == null ? Bundle.EMPTY : arguments;
    start();
  }

  @Override
  public void onStart() {
    PasskeyActivity activity = null;
    try {
      String key = required("caseKey");
      JSONObject given = decodeObject(required("given"));
      JSONObject event = decodeObject(required("event"));
      String uiMode = optional("uiInteractionMode", "");
      String uiActionsRaw = optional("uiActions", "");
      JSONObject uiActions = uiActionsRaw.isEmpty() ? null : decodeObject(uiActionsRaw);
      long visualDelayMs = parseLong(optional("visualDelayMs", "real_ui".equals(uiMode) ? "120" : "0"),
          "real_ui".equals(uiMode) ? 120L : 0L);

      Intent intent = new Intent(Intent.ACTION_MAIN)
          .setClassName(getTargetContext().getPackageName(), PasskeyActivity.class.getName())
          .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK)
          .putExtra("ltbManagedByHarness", true);
      activity = (PasskeyActivity) startActivitySync(intent);
      final PasskeyActivity target = activity;
      waitForIdleSync();

      onMain(() -> target.prepare(given));
      PasskeyPageOwner owner = target.owner();
      JSONObject before = owner.snapshot();
      int renderedFrames = 1;
      onMain(() -> target.renderLiveState("mounted given", before.toString()));
      if ("real_ui".equals(uiMode) && visualDelayMs > 0L) {
        Thread.sleep(visualDelayMs);
      }

      JSONArray steps = event.has("steps") ? event.getJSONArray("steps") : new JSONArray().put(event);
      JSONArray dispatched = new JSONArray();
      JSONArray uiInteractions = new JSONArray();

      for (int i = 0; i < steps.length(); i++) {
        JSONObject step = steps.getJSONObject(i);
        String stepName = step.getString("name");
        JSONObject actionSpec = ("real_ui".equals(uiMode) && uiActions != null)
            ? uiActions.optJSONObject(stepName)
            : null;
        dispatched.put(new JSONObject().put("name", stepName));

        if (actionSpec != null) {
          boolean performed = performUiAction(target, stepName, actionSpec, step, uiInteractions, visualDelayMs);
          if (performed) {
            renderedFrames += 1;
            JSONObject snap = owner.snapshot();
            onMain(() -> target.renderLiveState("ui: " + stepName, snap.toString()));
          }
        } else {
          onMain(() -> target.dispatch(step));
          renderedFrames += 1;
          JSONObject snap = owner.snapshot();
          String label = "step " + (i + 1) + "/" + steps.length() + ": " + stepName;
          onMain(() -> target.renderLiveState(label, snap.toString()));
          if ("real_ui".equals(uiMode) && visualDelayMs > 0L) {
            Thread.sleep(visualDelayMs);
          }
        }
      }

      JSONObject after = owner.snapshot();
      JSONObject reopened = owner.reopenedPersistence();
      JSONObject episode = new JSONObject()
          .put("schemaVersion", 1)
          .put("taskId", "08_passkey_2fa_lifecycle")
          .put("key", key)
          .put("given", given)
          .put("event", event)
          .put("givenEstablished", true)
          .put("mounted", true)
          .put("activityMounted", !target.isFinishing() && !target.isDestroyed())
          .put("renderedFrames", renderedFrames)
          .put("dispatched", dispatched)
          .put("pageOwnerId", target.pageOwnerId())
          .put("commonEntryObserved", true)
          .put("before", before)
          .put("checkpoint", new JSONObject())
          .put("after", after)
          .put("observed", after)
          .put("productionCalls", after.getJSONArray("productionCalls"))
          .put("transitionExecuted", true)
          .put("reopenedPersistence", reopened)
          .put("storageReopened", reopened.toString().equals(after.getJSONObject("persistence").toString()));

      if ("real_ui".equals(uiMode)) {
        episode.put("uiInteractionMode", "real_ui");
        episode.put("uiInteractions", uiInteractions);
      }

      try (FileOutputStream output = getTargetContext().openFileOutput("runtime-episode.json", 0)) {
        output.write(episode.toString().getBytes(StandardCharsets.UTF_8));
      }
      target.finish();
      finish(0, new Bundle());
    } catch (Exception error) {
      if (activity != null) {
        final PasskeyActivity toFinish = activity;
        try {
          runOnMainSync(() -> {
            if (!toFinish.isFinishing() && !toFinish.isDestroyed()) {
              toFinish.finish();
            }
          });
        } catch (Throwable ignored) {
        }
      }
      Bundle result = new Bundle();
      result.putString("error", error.toString());
      finish(1, result);
    }
  }

  private boolean performUiAction(
      PasskeyActivity activity,
      String stepName,
      JSONObject spec,
      JSONObject step,
      JSONArray uiInteractions,
      long visualDelayMs) throws Exception {
    String type = spec.getString("type");
    if ("click".equals(type)) {
      String targetId = resolveTemplate(spec.getString("targetId"), step);
      View view = findVisibleViewById(activity, targetId);
      if (view == null) {
        uiInteractions.put(new JSONObject()
            .put("step", stepName)
            .put("mode", "android_touch")
            .put("targetId", targetId)
            .put("found", false)
            .put("performed", false));
        return false;
      }
      if (!isViewInteractive(view, false)) {
        uiInteractions.put(new JSONObject()
            .put("step", stepName)
            .put("mode", "android_touch")
            .put("targetId", targetId)
            .put("found", true)
            .put("performed", false)
            .put("reason", "disabled_or_not_clickable"));
        return false;
      }
      float[] center = scrollIntoViewAndCenter(view);
      View obscurer = obscuringViewAt(activity, view, center[0], center[1]);
      if (obscurer != null) {
        return recordObscured(uiInteractions, stepName, "android_touch", targetId, center[0], center[1], obscurer);
      }
      injectTap(center[0], center[1]);
      if (visualDelayMs > 0L) {
        Thread.sleep(visualDelayMs);
      }
      uiInteractions.put(new JSONObject()
          .put("step", stepName)
          .put("mode", "android_touch")
          .put("targetId", targetId)
          .put("found", true)
          .put("performed", true)
          .put("x", (double) center[0])
          .put("y", (double) center[1]));
      return true;
    }

    if ("longClick".equals(type)) {
      String targetId = resolveTemplate(spec.getString("targetId"), step);
      View view = findVisibleViewById(activity, targetId);
      if (view == null) {
        uiInteractions.put(new JSONObject()
            .put("step", stepName)
            .put("mode", "android_long_press")
            .put("targetId", targetId)
            .put("found", false)
            .put("performed", false));
        return false;
      }
      if (!isViewInteractive(view, true)) {
        uiInteractions.put(new JSONObject()
            .put("step", stepName)
            .put("mode", "android_long_press")
            .put("targetId", targetId)
            .put("found", true)
            .put("performed", false)
            .put("reason", "disabled_or_not_long_clickable"));
        return false;
      }
      float[] center = scrollIntoViewAndCenter(view);
      View obscurer = obscuringViewAt(activity, view, center[0], center[1]);
      if (obscurer != null) {
        return recordObscured(uiInteractions, stepName, "android_long_press", targetId, center[0], center[1], obscurer);
      }
      injectLongPress(center[0], center[1]);
      if (visualDelayMs > 0L) {
        Thread.sleep(visualDelayMs);
      }
      uiInteractions.put(new JSONObject()
          .put("step", stepName)
          .put("mode", "android_long_press")
          .put("targetId", targetId)
          .put("found", true)
          .put("performed", true)
          .put("x", (double) center[0])
          .put("y", (double) center[1]));
      return true;
    }

    if ("optionalClick".equals(type)) {
      String whenField = spec.getString("whenField");
      if (!step.has(whenField) || step.isNull(whenField)) {
        return true;
      }
      JSONObject clickSpec = new JSONObject()
          .put("type", "click")
          .put("targetId", spec.getString("targetId"));
      return performUiAction(activity, stepName, clickSpec, step, uiInteractions, visualDelayMs);
    }

    if ("inputText".equals(type)) {
      String targetId = resolveTemplate(spec.getString("targetId"), step);
      String text = step.optString(spec.getString("field"), "");
      String clearBtnId = (spec.has("clearButtonId") && !spec.isNull("clearButtonId"))
          ? resolveTemplate(spec.getString("clearButtonId"), step)
          : null;
      if (text.isEmpty() && clearBtnId != null) {
        View clearView = findVisibleViewById(activity, clearBtnId);
        if (clearView != null && isViewInteractive(clearView, false)) {
          float[] clearCenter = scrollIntoViewAndCenter(clearView);
          View obscurer = obscuringViewAt(activity, clearView, clearCenter[0], clearCenter[1]);
          if (obscurer != null) {
            return recordObscured(uiInteractions, stepName, "android_touch", clearBtnId, clearCenter[0], clearCenter[1], obscurer);
          }
          injectTap(clearCenter[0], clearCenter[1]);
          if (visualDelayMs > 0L) {
            Thread.sleep(visualDelayMs);
          }
          uiInteractions.put(new JSONObject()
              .put("step", stepName)
              .put("mode", "android_touch")
              .put("targetId", clearBtnId)
              .put("found", true)
              .put("performed", true)
              .put("x", (double) clearCenter[0])
              .put("y", (double) clearCenter[1]));
          return true;
        }
      }
      View view = findVisibleViewById(activity, targetId);
      if (!(view instanceof EditText) || !view.isEnabled()) {
        uiInteractions.put(new JSONObject()
            .put("step", stepName)
            .put("mode", "android_input")
            .put("targetId", targetId)
            .put("found", view != null)
            .put("performed", false));
        return false;
      }
      float[] center = scrollIntoViewAndCenter(view);
      View obscurer = obscuringViewAt(activity, view, center[0], center[1]);
      if (obscurer != null) {
        return recordObscured(uiInteractions, stepName, "android_input", targetId, center[0], center[1], obscurer);
      }
      injectTap(center[0], center[1]);
      View latest = findVisibleViewById(activity, targetId);
      EditText edit = (latest instanceof EditText) ? (EditText) latest : (EditText) view;
      runOnMainSync(() -> {
        edit.requestFocus();
        edit.setText(text);
        if (edit.getText() != null) {
          edit.setSelection(edit.getText().length());
        }
      });
      waitForIdleSync();
      if (visualDelayMs > 0L) {
        Thread.sleep(visualDelayMs);
      }
      uiInteractions.put(new JSONObject()
          .put("step", stepName)
          .put("mode", "android_input")
          .put("targetId", targetId)
          .put("found", true)
          .put("performed", true)
          .put("x", (double) center[0])
          .put("y", (double) center[1])
          .put("textLength", text.length()));
      return true;
    }

    if ("key".equals(type)) {
      String keyName = spec.getString("keyCode");
      String focusTargetId = (spec.has("focusTargetId") && !spec.isNull("focusTargetId"))
          ? resolveTemplate(spec.getString("focusTargetId"), step)
          : null;
      if (focusTargetId != null) {
        View focusView = findVisibleViewById(activity, focusTargetId);
        if (focusView == null) {
          uiInteractions.put(new JSONObject()
              .put("step", stepName)
              .put("mode", "android_key")
              .put("targetId", focusTargetId)
              .put("keyCode", keyName)
              .put("found", false)
              .put("performed", false));
          return false;
        }
        float[] center = scrollIntoViewAndCenter(focusView);
        View obscurer = obscuringViewAt(activity, focusView, center[0], center[1]);
        if (obscurer != null) {
          return recordObscured(uiInteractions, stepName, "android_key", focusTargetId, center[0], center[1], obscurer);
        }
        injectTap(center[0], center[1]);
      }
      int code;
      if ("BACK".equals(keyName)) {
        code = KeyEvent.KEYCODE_BACK;
      } else if ("DEL".equals(keyName)) {
        code = KeyEvent.KEYCODE_DEL;
      } else {
        throw new IllegalArgumentException("Unsupported keyCode: " + keyName);
      }
      injectKey(code);
      if (visualDelayMs > 0L) {
        Thread.sleep(visualDelayMs);
      }
      uiInteractions.put(new JSONObject()
          .put("step", stepName)
          .put("mode", "android_key")
          .put("keyCode", keyName)
          .put("found", true)
          .put("performed", true));
      return true;
    }

    if ("sequence".equals(type)) {
      JSONArray sub = spec.getJSONArray("actions");
      for (int idx = 0; idx < sub.length(); idx++) {
        if (!performUiAction(activity, stepName, sub.getJSONObject(idx), step, uiInteractions, visualDelayMs)) {
          return false;
        }
      }
      return true;
    }

    throw new IllegalArgumentException("Unsupported uiAction type: " + type);
  }

  private boolean isViewInteractive(View view, boolean longClick) {
    final boolean[] result = new boolean[] { false };
    runOnMainSync(() -> {
      boolean enabled = view.isEnabled();
      boolean clickable = longClick ? (view.isLongClickable() || view.isClickable()) : view.isClickable();
      result[0] = enabled && clickable;
    });
    return result[0];
  }

  private View findVisibleViewById(PasskeyActivity activity, String targetId) {
    final View[] found = new View[] { null };
    runOnMainSync(() -> {
      View root = activity.getWindow() == null ? null : activity.getWindow().getDecorView();
      if (root != null) {
        found[0] = walkVisibleById(root, targetId);
      }
    });
    return found[0];
  }

  private static View walkVisibleById(View v, String targetId) {
    if (v.getVisibility() != View.VISIBLE || !v.isShown()) {
      return null;
    }
    CharSequence cdSeq = v.getContentDescription();
    Object tgObj = v.getTag();
    String cd = cdSeq == null ? null : cdSeq.toString();
    String tg = tgObj == null ? null : tgObj.toString();
    if ((targetId.equals(cd) || targetId.equals(tg)) && v.getWidth() > 0 && v.getHeight() > 0) {
      return v;
    }
    if (v instanceof ViewGroup) {
      ViewGroup group = (ViewGroup) v;
      for (int idx = 0; idx < group.getChildCount(); idx++) {
        View hit = walkVisibleById(group.getChildAt(idx), targetId);
        if (hit != null) {
          return hit;
        }
      }
    }
    return null;
  }

  private float[] scrollIntoViewAndCenter(View view) {
    runOnMainSync(() -> view.requestRectangleOnScreen(new Rect(0, 0, view.getWidth(), view.getHeight()), true));
    waitForIdleSync();
    final int[] loc = new int[2];
    final int[] size = new int[2];
    runOnMainSync(() -> {
      view.getLocationOnScreen(loc);
      size[0] = view.getWidth();
      size[1] = view.getHeight();
    });
    return new float[] { loc[0] + size[0] / 2f, loc[1] + size[1] / 2f };
  }

  private View obscuringViewAt(PasskeyActivity activity, View target, float x, float y) {
    final View[] obscurer = new View[] { null };
    runOnMainSync(() -> {
      Set<View> chain = new HashSet<>();
      Object p = target;
      while (p instanceof View) {
        chain.add((View) p);
        p = ((View) p).getParent();
      }
      int[] loc = new int[2];
      View node = activity.getWindow() == null ? null : activity.getWindow().getDecorView();
      while (node instanceof ViewGroup && node != target) {
        ViewGroup group = (ViewGroup) node;
        View next = null;
        for (int idx = group.getChildCount() - 1; idx >= 0; idx--) {
          View child = group.getChildAt(idx);
          if (child.getVisibility() != View.VISIBLE) {
            continue;
          }
          child.getLocationOnScreen(loc);
          if (x >= loc[0] && x < loc[0] + child.getWidth() && y >= loc[1] && y < loc[1] + child.getHeight()) {
            next = child;
            break;
          }
        }
        if (next == null) {
          break;
        }
        if (!chain.contains(next)) {
          obscurer[0] = next;
          break;
        }
        node = next;
      }
    });
    return obscurer[0];
  }

  private static String describeView(View view) {
    String name = null;
    if (view.getId() != View.NO_ID) {
      try {
        name = view.getResources().getResourceEntryName(view.getId());
      } catch (Exception ignored) {
      }
    }
    return view.getClass().getName() + (name == null ? "" : "#" + name);
  }

  private static boolean recordObscured(
      JSONArray uiInteractions,
      String stepName,
      String mode,
      String targetId,
      float x,
      float y,
      View by) throws JSONException {
    uiInteractions.put(new JSONObject()
        .put("step", stepName)
        .put("mode", mode)
        .put("targetId", targetId)
        .put("found", true)
        .put("performed", false)
        .put("obscured", true)
        .put("obscuredBy", describeView(by))
        .put("x", (double) x)
        .put("y", (double) y));
    return false;
  }

  private void injectTap(float x, float y) throws InterruptedException {
    long now = SystemClock.uptimeMillis();
    MotionEvent down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, x, y, 0);
    down.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(down, true);
    down.recycle();
    Thread.sleep(30L);
    MotionEvent up = MotionEvent.obtain(now, now + 30L, MotionEvent.ACTION_UP, x, y, 0);
    up.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(up, true);
    up.recycle();
    waitForIdleSync();
  }

  private void injectLongPress(float x, float y) throws InterruptedException {
    long now = SystemClock.uptimeMillis();
    MotionEvent down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, x, y, 0);
    down.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(down, true);
    down.recycle();
    Thread.sleep(700L);
    MotionEvent up = MotionEvent.obtain(now, now + 700L, MotionEvent.ACTION_UP, x, y, 0);
    up.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(up, true);
    up.recycle();
    waitForIdleSync();
  }

  private void injectKey(int keyCode) throws InterruptedException {
    long now = SystemClock.uptimeMillis();
    KeyEvent down = new KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0);
    KeyEvent up = new KeyEvent(now, now + 20L, KeyEvent.ACTION_UP, keyCode, 0);
    getUiAutomation().injectInputEvent(down, true);
    Thread.sleep(20L);
    getUiAutomation().injectInputEvent(up, true);
    waitForIdleSync();
  }

  private static String resolveTemplate(String template, JSONObject step) {
    Matcher m = TEMPLATE_PATTERN.matcher(template);
    StringBuffer sb = new StringBuffer();
    while (m.find()) {
      String field = m.group(1);
      String rep = (step.has(field) && !step.isNull(field)) ? String.valueOf(step.opt(field)) : "";
      m.appendReplacement(sb, Matcher.quoteReplacement(rep));
    }
    m.appendTail(sb);
    return sb.toString();
  }

  private String required(String name) {
    String value = arguments.getString(name);
    if (value == null) {
      throw new IllegalArgumentException(name + " missing");
    }
    return value;
  }

  private String optional(String name, String fallback) {
    String value = arguments.getString(name);
    return value == null ? fallback : value;
  }

  private static long parseLong(String value, long fallback) {
    try {
      return Long.parseLong(value);
    } catch (NumberFormatException ignored) {
      return fallback;
    }
  }

  private static JSONObject decodeObject(String value) throws JSONException {
    byte[] bytes = Base64.decode(value, Base64.URL_SAFE | Base64.NO_WRAP | Base64.NO_PADDING);
    return new JSONObject(new String(bytes, StandardCharsets.UTF_8));
  }

  private void onMain(ThrowingRunnable action) throws Exception {
    AtomicReference<Exception> failure = new AtomicReference<>();
    runOnMainSync(() -> {
      try {
        action.run();
      } catch (Exception error) {
        failure.set(error);
      }
    });
    if (failure.get() != null) {
      throw failure.get();
    }
    waitForIdleSync();
  }

  private interface ThrowingRunnable {
    void run() throws Exception;
  }
}
