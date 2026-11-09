package org.signal.benchmark.passkey;

import android.app.Activity;
import android.os.Bundle;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONException;
import org.json.JSONObject;

public final class PasskeyActivity extends Activity {
  private PasskeyPageOwner owner;
  private TextView status;

  @Override public void onCreate(Bundle state) {
    super.onCreate(state);
    owner = new PasskeyPageOwner(this);
    LinearLayout page = new LinearLayout(this);
    page.setOrientation(LinearLayout.VERTICAL);
    page.setPadding(32, 32, 32, 32);
    TextView title = new TextView(this);
    title.setText("Account security");
    title.setTextSize(24);
    status = new TextView(this);
    Button setup = new Button(this);
    setup.setText("Set up passkey");
    setup.setOnClickListener(view -> dispatch(event("setUpPasskey")));
    Button verify = new Button(this);
    verify.setText("Verify passkey");
    verify.setOnClickListener(view -> dispatch(event("selectPasskey")));
    page.addView(title); page.addView(setup); page.addView(verify); page.addView(status);
    setContentView(page);
    try { owner.mount(new JSONObject()); syncSurface(); } catch (JSONException error) { status.setText(error.getMessage()); }
  }

  public void prepare(JSONObject given) throws JSONException { owner.mount(given); syncSurface(); }
  public void dispatch(JSONObject event) { try { owner.dispatch(event); syncSurface(); } catch (JSONException error) { status.setText(error.getMessage()); } }
  public PasskeyPageOwner owner() { return owner; }
  public String pageOwnerId() { return "PasskeyActivity:" + System.identityHashCode(this); }
  private void syncSurface() throws JSONException { status.setText(owner.snapshot().getJSONObject("state").toString()); }
  private static JSONObject event(String name) { try { return new JSONObject().put("name", name); } catch (JSONException error) { throw new IllegalStateException(error); } }
}
