package org.signal.benchmark.mediaviewer.evaluator;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Intent;
import android.graphics.Rect;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Base64;
import android.view.InputDevice;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewParent;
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
import org.signal.benchmark.mediaviewer.MediaViewerActivity;
import org.signal.benchmark.mediaviewer.MediaViewerPageOwner;

public final class MediaViewerInstrumentation extends Instrumentation {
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
    MediaViewerActivity activity = null;
    try {
      String key = required("caseKey");
      JSONObject given = decode(required("given"));
      JSONObject event = decode(required("event"));
      String uiMode = arguments.getString("uiInteractionMode", "");
      String uiActionsRaw = arguments.getString("uiActions");
      JSONObject uiActions = uiActionsRaw != null && !uiActionsRaw.isEmpty() ? decode(uiActionsRaw) : null;
      long visualDelayMs = parseLongArg("visualDelayMs", "real_ui".equals(uiMode) ? 120L : 25L);

      Intent intent = new Intent(Intent.ACTION_MAIN)
          .setClassName(getTargetContext().getPackageName(), MediaViewerActivity.class.getName())
          .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
      activity = (MediaViewerActivity) startActivitySync(intent);
      waitForIdleSync();
      final MediaViewerActivity target = activity;
      boolean activityMounted = target != null && !target.isFinishing() && !target.isDestroyed();

      onMain(() -> target.prepare(given));
      if (visualDelayMs > 0L) {
        SystemClock.sleep(visualDelayMs);
      }

      MediaViewerPageOwner owner = target.owner();
      JSONObject before = owner.snapshot();
      int renderedFrames = 1;

      JSONArray uiInteractions = new JSONArray();
      JSONArray dispatched = new JSONArray();
      String eventName = event.getString("name");
      dispatched.put(new JSONObject().put("name", eventName));

      JSONObject actionSpec = "real_ui".equals(uiMode) && uiActions != null
          ? uiActions.optJSONObject(eventName)
          : null;
      if (actionSpec != null) {
        boolean performed = performUiAction(target, eventName, actionSpec, event, uiInteractions, visualDelayMs);
        if (performed) {
          renderedFrames += 1;
        }
      } else {
        onMain(() -> target.dispatch(event));
        if (visualDelayMs > 0L) {
          SystemClock.sleep(visualDelayMs);
        }
        renderedFrames += 1;
      }

      activityMounted = activityMounted && !target.isFinishing() && !target.isDestroyed();
      JSONObject after = owner.snapshot();
      JSONObject checkpoint = owner.checkpoint();

      JSONObject episode = new JSONObject()
          .put("schemaVersion", 1)
          .put("taskId", "09_paged_media_viewer")
          .put("key", key)
          .put("given", given)
          .put("event", event)
          .put("givenEstablished", true)
          .put("mounted", true)
          .put("activityMounted", activityMounted)
          .put("uiRendered", renderedFrames > 0)
          .put("renderedFrames", renderedFrames)
          .put("pageOwnerId", target.pageOwnerId())
          .put("commonEntryObserved", true)
          .put("dispatched", dispatched)
          .put("before", before)
          .put("checkpoint", checkpoint)
          .put("after", after)
          .put("observed", after)
          .put("productionCalls", after.getJSONArray("productionCalls"))
          .put("transitionExecuted", true)
          .put("storageReopened", true);
      if ("real_ui".equals(uiMode)) {
        episode.put("uiInteractionMode", "real_ui");
        episode.put("uiInteractions", uiInteractions);
      }
      try (FileOutputStream output = getTargetContext().openFileOutput("runtime-episode.json", 0)) {
        output.write(episode.toString().getBytes(StandardCharsets.UTF_8));
      }
      finishActivityOnMain(target);
      finish(0, new Bundle());
    } catch (Exception error) {
      if (activity != null) {
        finishActivityOnMain(activity);
      }
      Bundle result = new Bundle();
      result.putString("error", error.toString());
      finish(1, result);
    }
  }

  private boolean performUiAction(
      Activity activity,
      String stepName,
      JSONObject spec,
      JSONObject step,
      JSONArray uiInteractions,
      long visualDelayMs) throws Exception {
    String type = spec.getString("type");
    switch (type) {
      case "click": {
        String targetId = resolveTemplate(spec.getString("targetId"), step);
        View view = findVisibleViewById(activity, targetId);
        if (view == null) {
          recordNotFound(uiInteractions, stepName, "android_touch", targetId);
          return false;
        }
        float[] center = scrollIntoViewAndCenter(view);
        View obscurer = obscuringViewAt(activity, view, center[0], center[1]);
        if (obscurer != null) {
          return recordObscured(uiInteractions, stepName, "android_touch", targetId, center[0], center[1], obscurer);
        }
        injectTap(center[0], center[1]);
        if (visualDelayMs > 0L) {
          SystemClock.sleep(visualDelayMs);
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
      case "inputText": {
        String targetId = resolveTemplate(spec.getString("targetId"), step);
        String field = spec.getString("field");
        Object rawVal = step.opt(field);
        String text = rawVal == null || rawVal == JSONObject.NULL ? "" : String.valueOf(rawVal);
        View view = findVisibleViewById(activity, targetId);
        if (!(view instanceof EditText)) {
          recordNotFound(uiInteractions, stepName, "android_input", targetId);
          return false;
        }
        float[] center = scrollIntoViewAndCenter(view);
        View obscurer = obscuringViewAt(activity, view, center[0], center[1]);
        if (obscurer != null) {
          return recordObscured(uiInteractions, stepName, "android_input", targetId, center[0], center[1], obscurer);
        }
        injectTap(center[0], center[1]);
        View refreshed = findVisibleViewById(activity, targetId);
        final EditText editText = refreshed instanceof EditText ? (EditText) refreshed : (EditText) view;
        onMain(() -> {
          editText.requestFocus();
          editText.setText(text);
          if (editText.getText() != null) {
            editText.setSelection(editText.getText().length());
          }
        });
        if (visualDelayMs > 0L) {
          SystemClock.sleep(visualDelayMs);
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
      case "clickOrInputThenClick": {
        String targetId = resolveTemplate(spec.getString("targetId"), step);
        View direct = findVisibleViewById(activity, targetId);
        if (direct != null) {
          return performUiAction(
              activity,
              stepName,
              new JSONObject().put("type", "click").put("targetId", targetId),
              step,
              uiInteractions,
              visualDelayMs);
        }
        boolean okInput = performUiAction(
            activity,
            stepName,
            new JSONObject()
                .put("type", "inputText")
                .put("targetId", spec.getString("inputTargetId"))
                .put("field", spec.getString("field")),
            step,
            uiInteractions,
            visualDelayMs);
        if (!okInput) {
          return false;
        }
        return performUiAction(
            activity,
            stepName,
            new JSONObject().put("type", "click").put("targetId", spec.getString("submitTargetId")),
            step,
            uiInteractions,
            visualDelayMs);
      }
      case "swipe":
      case "drag": {
        String targetId = resolveTemplate(spec.getString("targetId"), step);
        String mode = "swipe".equals(type) ? "android_swipe" : "android_drag";
        View view = findVisibleViewById(activity, targetId);
        if (view == null) {
          recordNotFound(uiInteractions, stepName, mode, targetId);
          return false;
        }
        String direction = resolveDirection(spec, step);
        onMain(() -> view.requestRectangleOnScreen(new Rect(0, 0, view.getWidth(), view.getHeight()), true));
        final int[] loc = new int[2];
        onMain(() -> view.getLocationOnScreen(loc));
        float w = view.getWidth();
        float h = view.getHeight();
        float startX;
        float startY;
        float endX;
        float endY;
        if ("left".equals(direction)) {
          startX = loc[0] + w * 0.80f;
          endX = loc[0] + w * 0.20f;
          startY = loc[1] + h * 0.50f;
          endY = startY;
        } else if ("right".equals(direction)) {
          startX = loc[0] + w * 0.20f;
          endX = loc[0] + w * 0.80f;
          startY = loc[1] + h * 0.50f;
          endY = startY;
        } else if ("up".equals(direction)) {
          startX = loc[0] + w * 0.50f;
          endX = startX;
          startY = loc[1] + h * 0.75f;
          endY = loc[1] + h * 0.15f;
        } else {
          startX = loc[0] + w * 0.50f;
          endX = startX;
          startY = loc[1] + h * 0.25f;
          endY = loc[1] + h * 0.85f;
        }
        View obscurerStart = obscuringViewAt(activity, view, startX, startY);
        if (obscurerStart != null) {
          return recordObscured(uiInteractions, stepName, mode, targetId, startX, startY, obscurerStart);
        }
        View obscurerEnd = obscuringViewAt(activity, view, endX, endY);
        if (obscurerEnd != null) {
          return recordObscured(uiInteractions, stepName, mode, targetId, endX, endY, obscurerEnd);
        }
        injectDrag(startX, startY, endX, endY, 12);
        if (visualDelayMs > 0L) {
          SystemClock.sleep(visualDelayMs);
        }
        uiInteractions.put(new JSONObject()
            .put("step", stepName)
            .put("mode", mode)
            .put("targetId", targetId)
            .put("direction", direction)
            .put("found", true)
            .put("performed", true)
            .put("startX", (double) startX)
            .put("startY", (double) startY)
            .put("endX", (double) endX)
            .put("endY", (double) endY));
        return true;
      }
      default:
        throw new IllegalArgumentException("Unsupported uiAction type: " + type);
    }
  }

  private static String resolveDirection(JSONObject spec, JSONObject step) {
    String field = spec.optString("directionField", "");
    if (!field.isEmpty()) {
      boolean flag = step.optBoolean(field, false);
      return flag ? spec.optString("trueDirection", "up") : spec.optString("falseDirection", "down");
    }
    return spec.optString("direction", "left");
  }

  private static String resolveTemplate(String template, JSONObject step) {
    Matcher matcher = TEMPLATE_PATTERN.matcher(template);
    StringBuffer sb = new StringBuffer();
    while (matcher.find()) {
      String field = matcher.group(1);
      Object val = step.has(field) && !step.isNull(field) ? step.opt(field) : "";
      matcher.appendReplacement(sb, Matcher.quoteReplacement(val == null ? "" : String.valueOf(val)));
    }
    matcher.appendTail(sb);
    return sb.toString();
  }

  private View findVisibleViewById(Activity activity, String targetId) throws Exception {
    final AtomicReference<View> found = new AtomicReference<>();
    onMain(() -> {
      View root = activity.getWindow() != null ? activity.getWindow().getDecorView() : null;
      if (root != null) {
        found.set(walkVisibleById(root, targetId));
      }
    });
    return found.get();
  }

  private static View walkVisibleById(View v, String targetId) {
    if (v.getVisibility() != View.VISIBLE || !v.isShown()) {
      return null;
    }
    CharSequence cd = v.getContentDescription();
    Object tg = v.getTag();
    if (((cd != null && targetId.equals(cd.toString())) || (tg != null && targetId.equals(tg.toString())))
        && v.getWidth() > 0 && v.getHeight() > 0) {
      return v;
    }
    if (v instanceof ViewGroup) {
      ViewGroup vg = (ViewGroup) v;
      for (int idx = 0; idx < vg.getChildCount(); idx++) {
        View hit = walkVisibleById(vg.getChildAt(idx), targetId);
        if (hit != null) {
          return hit;
        }
      }
    }
    return null;
  }

  private float[] scrollIntoViewAndCenter(View view) throws Exception {
    onMain(() -> view.requestRectangleOnScreen(new Rect(0, 0, view.getWidth(), view.getHeight()), true));
    final int[] loc = new int[2];
    onMain(() -> view.getLocationOnScreen(loc));
    return new float[] { loc[0] + view.getWidth() / 2f, loc[1] + view.getHeight() / 2f };
  }

  private View obscuringViewAt(Activity activity, View target, float x, float y) throws Exception {
    final AtomicReference<View> obscurer = new AtomicReference<>();
    onMain(() -> {
      Set<View> chain = new HashSet<>();
      Object p = target;
      while (p instanceof View) {
        View pv = (View) p;
        chain.add(pv);
        ViewParent parent = pv.getParent();
        p = parent;
      }
      int[] loc = new int[2];
      View node = activity.getWindow() != null ? activity.getWindow().getDecorView() : null;
      while (node instanceof ViewGroup && node != target) {
        ViewGroup vg = (ViewGroup) node;
        View next = null;
        for (int idx = vg.getChildCount() - 1; idx >= 0; idx--) {
          View child = vg.getChildAt(idx);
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
          obscurer.set(next);
          break;
        }
        node = next;
      }
    });
    return obscurer.get();
  }

  private static String describeView(View view) {
    String name = null;
    if (view.getId() != View.NO_ID) {
      try {
        name = view.getResources().getResourceEntryName(view.getId());
      } catch (Exception ignored) {
      }
    }
    return view.getClass().getName() + (name != null ? "#" + name : "");
  }

  private static void recordNotFound(JSONArray uiInteractions, String stepName, String mode, String targetId)
      throws JSONException {
    uiInteractions.put(new JSONObject()
        .put("step", stepName)
        .put("mode", mode)
        .put("targetId", targetId)
        .put("found", false)
        .put("performed", false));
  }

  private static boolean recordObscured(
      JSONArray uiInteractions, String stepName, String mode, String targetId, float x, float y, View by)
      throws JSONException {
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

  private void injectTap(float x, float y) {
    long downTime = SystemClock.uptimeMillis();
    MotionEvent down = MotionEvent.obtain(downTime, downTime, MotionEvent.ACTION_DOWN, x, y, 0);
    down.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(down, true);
    down.recycle();
    SystemClock.sleep(30L);
    MotionEvent up = MotionEvent.obtain(downTime, downTime + 30L, MotionEvent.ACTION_UP, x, y, 0);
    up.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(up, true);
    up.recycle();
    waitForIdleSync();
  }

  private void injectDrag(float startX, float startY, float endX, float endY, int steps) {
    long downTime = SystemClock.uptimeMillis();
    MotionEvent down = MotionEvent.obtain(downTime, downTime, MotionEvent.ACTION_DOWN, startX, startY, 0);
    down.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(down, true);
    down.recycle();
    for (int s = 1; s <= steps; s++) {
      SystemClock.sleep(16L);
      float t = (float) s / (float) steps;
      float mx = startX + (endX - startX) * t;
      float my = startY + (endY - startY) * t;
      MotionEvent move = MotionEvent.obtain(downTime, downTime + s * 16L, MotionEvent.ACTION_MOVE, mx, my, 0);
      move.setSource(InputDevice.SOURCE_TOUCHSCREEN);
      getUiAutomation().injectInputEvent(move, true);
      move.recycle();
    }
    SystemClock.sleep(16L);
    MotionEvent up = MotionEvent.obtain(downTime, downTime + (steps + 1) * 16L, MotionEvent.ACTION_UP, endX, endY, 0);
    up.setSource(InputDevice.SOURCE_TOUCHSCREEN);
    getUiAutomation().injectInputEvent(up, true);
    up.recycle();
    waitForIdleSync();
  }

  private void finishActivityOnMain(final Activity act) {
    try {
      runOnMainSync(() -> {
        if (!act.isFinishing() && !act.isDestroyed()) {
          act.finish();
        }
      });
    } catch (Throwable ignored) {
    }
  }

  private String required(String name) {
    String value = arguments.getString(name);
    if (value == null) {
      throw new IllegalArgumentException(name + " missing");
    }
    return value;
  }

  private long parseLongArg(String name, long fallback) {
    String raw = arguments.getString(name);
    if (raw == null || raw.isEmpty()) {
      return fallback;
    }
    try {
      return Long.parseLong(raw);
    } catch (NumberFormatException ignored) {
      return fallback;
    }
  }

  private static JSONObject decode(String value) throws JSONException {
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
