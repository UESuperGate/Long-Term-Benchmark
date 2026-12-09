package org.signal.benchmark.passkey;

import android.app.Activity;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Base v8.30.3 account-security page: interactive shell wired to PasskeyPageOwner. */
public final class PasskeyActivity extends Activity {
  private PasskeyPageOwner owner;
  private TextView stepView;
  private TextView dialogView;
  private TextView verificationView;
  private TextView reminderView;
  private TextView status;
  private String currentStepLabel = "Ready";

  @Override
  public void onCreate(Bundle state) {
    super.onCreate(state);
    requestWindowFeature(Window.FEATURE_NO_TITLE);
    owner = new PasskeyPageOwner(this);

    LinearLayout root = new LinearLayout(this);
    root.setOrientation(LinearLayout.VERTICAL);
    root.setPadding(32, 36, 32, 32);
    root.setBackgroundColor(Color.parseColor("#FAFAFC"));

    TextView title = new TextView(this);
    title.setText("Account security (v8.30.3 base)");
    title.setTextSize(22f);
    title.setTextColor(Color.parseColor("#111827"));
    root.addView(title);

    stepView = new TextView(this);
    stepView.setTextSize(12f);
    stepView.setTextColor(Color.parseColor("#2563EB"));
    stepView.setPadding(0, 6, 0, 12);
    stepView.setText("Step: Ready");
    root.addView(stepView);

    LinearLayout content = new LinearLayout(this);
    content.setOrientation(LinearLayout.VERTICAL);

    Button setup = new Button(this);
    setup.setText("Set up passkey");
    bindId(setup, "set_up_passkey_btn");
    setup.setOnClickListener(view -> {
      currentStepLabel = "ui: setUpPasskey";
      dispatch(event("setUpPasskey"));
    });
    content.addView(setup);

    Button verify = new Button(this);
    verify.setText("Verify passkey");
    bindId(verify, "verify_passkey_btn");
    verify.setOnClickListener(view -> {
      currentStepLabel = "ui: selectPasskey";
      dispatch(event("selectPasskey"));
    });
    content.addView(verify);

    dialogView = new TextView(this);
    dialogView.setTextSize(13f);
    dialogView.setPadding(0, 12, 0, 4);
    content.addView(dialogView);

    verificationView = new TextView(this);
    verificationView.setTextSize(13f);
    verificationView.setPadding(0, 4, 0, 4);
    content.addView(verificationView);

    reminderView = new TextView(this);
    reminderView.setTextSize(13f);
    reminderView.setPadding(0, 4, 0, 8);
    content.addView(reminderView);

    status = new TextView(this);
    status.setTextSize(11f);
    status.setPadding(12, 12, 12, 12);
    status.setBackgroundColor(Color.parseColor("#EEF2F7"));
    content.addView(status);

    ScrollView scroll = new ScrollView(this);
    scroll.addView(content);
    root.addView(scroll);

    padForSystemBars(root);
    setContentView(root);

    boolean managed = getIntent() != null && getIntent().getBooleanExtra("ltbManagedByHarness", false);
    if (!managed) {
      try {
        owner.mount(new JSONObject());
        syncSurface();
      } catch (JSONException error) {
        status.setText(error.getMessage());
      }
    }
  }

  public void prepare(JSONObject given) throws JSONException {
    currentStepLabel = "mounted given";
    owner.mount(given);
    syncSurface();
  }

  public void dispatch(JSONObject event) {
    try {
      owner.dispatch(event);
      syncSurface();
    } catch (JSONException error) {
      status.setText(error.getMessage());
    }
  }

  public void renderLiveState(String stepLabel, String snapshotJson) {
    currentStepLabel = stepLabel == null ? "Ready" : stepLabel;
    try {
      syncSurface();
    } catch (JSONException error) {
      status.setText(snapshotJson != null ? snapshotJson : error.getMessage());
    }
  }

  public PasskeyPageOwner pageOwner() {
    return owner;
  }

  public PasskeyPageOwner owner() {
    return owner;
  }

  public String pageOwnerId() {
    return "PasskeyActivity:" + System.identityHashCode(this);
  }

  private void syncSurface() throws JSONException {
    stepView.setText("Step: " + currentStepLabel);
    JSONObject snap = owner.snapshot();
    JSONObject state = snap.optJSONObject("state");
    if (state == null) {
      state = new JSONObject();
    }
    JSONObject persistence = snap.optJSONObject("persistence");
    boolean verified = persistence != null && persistence.optBoolean("verified", false);
    JSONArray actions = snap.optJSONArray("actions");
    JSONArray effects = snap.optJSONArray("effects");

    Object dialogObj = state.opt("dialog");
    String dialogDesc;
    if (dialogObj instanceof JSONObject) {
      JSONObject d = (JSONObject) dialogObj;
      dialogDesc = d.optString("name", "dialog") + " (max=" + d.optInt("maxMethods", 0) + ")";
    } else {
      dialogDesc = state.optString("dialog", "none");
    }
    dialogView.setText("Dialog: " + dialogDesc);

    JSONObject stepObj = state.optJSONObject("step");
    String stepDesc = stepObj != null ? stepObj.optString("name", "none") : "none";
    verificationView.setText("Verification step: " + stepDesc + " | verified=" + verified
        + " | actions=" + (actions == null ? 0 : actions.length())
        + " | effects=" + (effects == null ? 0 : effects.length()));

    if (state.has("visible")) {
      reminderView.setText("Reminder visible=" + state.optBoolean("visible", false)
          + " intervalDays=" + state.optInt("intervalDays", 0)
          + " snoozeDays=" + state.optInt("snoozeDays", 0));
    } else {
      reminderView.setText("Legacy authenticator only=" + state.optBoolean("legacyAuthenticatorOnly", false));
    }
    status.setText(state.toString(2));
  }

  private static void bindId(View view, String id) {
    view.setContentDescription(id);
    view.setTag(id);
  }

  @SuppressWarnings("deprecation")
  private static void padForSystemBars(View root) {
    final int left = root.getPaddingLeft();
    final int top = root.getPaddingTop();
    final int right = root.getPaddingRight();
    final int bottom = root.getPaddingBottom();
    root.setOnApplyWindowInsetsListener((v, insets) -> {
      if (Build.VERSION.SDK_INT >= 30) {
        android.graphics.Insets bars = insets.getInsets(
            WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
        v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom);
      } else {
        v.setPadding(
            left + insets.getSystemWindowInsetLeft(),
            top + insets.getSystemWindowInsetTop(),
            right + insets.getSystemWindowInsetRight(),
            bottom + insets.getSystemWindowInsetBottom());
      }
      return insets;
    });
  }

  private static JSONObject event(String name) {
    try {
      return new JSONObject().put("name", name);
    } catch (JSONException error) {
      throw new IllegalStateException(error);
    }
  }
}
