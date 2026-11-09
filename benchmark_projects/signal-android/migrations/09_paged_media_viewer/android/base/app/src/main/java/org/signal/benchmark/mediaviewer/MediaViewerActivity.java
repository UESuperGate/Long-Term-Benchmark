package org.signal.benchmark.mediaviewer;

import android.app.Activity;
import android.os.Bundle;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONException;
import org.json.JSONObject;

public final class MediaViewerActivity extends Activity {
  private MediaViewerPageOwner owner; private TextView status;
  @Override public void onCreate(Bundle state) {
    super.onCreate(state); owner = new MediaViewerPageOwner();
    LinearLayout page = new LinearLayout(this); page.setOrientation(LinearLayout.VERTICAL); page.setPadding(32, 32, 32, 32);
    TextView title = new TextView(this); title.setText("Media viewer"); title.setTextSize(24); status = new TextView(this);
    Button next = new Button(this); next.setText("Next media"); next.setOnClickListener(view -> dispatch(nextEvent()));
    Button dismiss = new Button(this); dismiss.setText("Dismiss"); dismiss.setOnClickListener(view -> dispatch(dismissEvent()));
    page.addView(title); page.addView(next); page.addView(dismiss); page.addView(status); setContentView(page);
    try { owner.mount(new JSONObject()); syncSurface(); } catch (JSONException error) { status.setText(error.getMessage()); }
  }
  public void prepare(JSONObject given) throws JSONException { owner.mount(given); syncSurface(); }
  public void dispatch(JSONObject event) { try { owner.dispatch(event); syncSurface(); } catch (JSONException error) { status.setText(error.getMessage()); } }
  public MediaViewerPageOwner owner() { return owner; }
  public String pageOwnerId() { return "MediaViewerActivity:" + System.identityHashCode(this); }
  private void syncSurface() throws JSONException { status.setText(owner.snapshot().getJSONObject("state").toString()); }
  private static JSONObject nextEvent() { try { return new JSONObject().put("name", "pageScrolledAndSettled").put("positions", new org.json.JSONArray().put(1)); } catch (JSONException error) { throw new IllegalStateException(error); } }
  private static JSONObject dismissEvent() { try { return new JSONObject().put("name", "dragDismissed").put("toSharedElement", false); } catch (JSONException error) { throw new IllegalStateException(error); } }
}
