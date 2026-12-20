package evaluator.harness;

import android.app.Activity;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/** Observer-side OS-input rendezvous. It cannot dispatch an application callback. */
public final class NativeUi {
  public static Activity activity;
  public static Runnable recreationCallback;
  public static boolean restoreAfterRecreation() {
    if (recreationCallback == null) return false;
    recreationCallback.run(); return true;
  }
  public static void finishCurrent() { if (activity != null) activity.runOnUiThread(() -> activity.finish()); }
  private static int sequence;
  private static final List<Integer> requests = new ArrayList<>();
  public static void install(Activity value) { activity = value; }
  public static List<Integer> drainRequests() {
    List<Integer> copy = new ArrayList<>(requests); requests.clear(); return copy;
  }
  public static void request(String control) { request(control, "click", ""); }
  public static void request(String control, String kind, String text) {
    try {
      int id = ++sequence;
      JSONObject request = new JSONObject();
      request.put("sequence", id); request.put("control", control);
      request.put("kind", kind); request.put("text", text);
      File pending = new File(activity.getFilesDir(), "ui-request.tmp");
      try (FileOutputStream output = new FileOutputStream(pending)) {
        output.write(request.toString().getBytes(StandardCharsets.UTF_8));
      }
      if (!pending.renameTo(new File(activity.getFilesDir(), "ui-request.json"))) throw new IllegalStateException("Could not publish input request");
      File ack = new File(activity.getFilesDir(), "ui-ack-" + id);
      long deadline = System.currentTimeMillis() + 45000;
      while (!ack.exists() && System.currentTimeMillis() < deadline) Thread.sleep(25);
      if (!ack.exists()) throw new IllegalStateException("No OS-input acknowledgement for " + control);
      requests.add(id);
    } catch (Exception error) { throw new IllegalStateException(error); }
  }
}
