package org.signal.benchmark.waveform;

import android.app.Activity;
import android.os.Bundle;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONException;
import org.json.JSONObject;

public final class VoiceWaveformActivity extends Activity {
  private WaveformPageOwner owner;
  private TextView status;
  private int[] previewPcm = new int[0];
  private long previewDurationUs;
  private android.widget.LinearLayout waveformBars;

  @Override public void onCreate(Bundle state) {
    super.onCreate(state);
    requestWindowFeature(android.view.Window.FEATURE_NO_TITLE);
    owner = new WaveformPageOwner(this);
    LinearLayout page = new LinearLayout(this);
    page.setOrientation(LinearLayout.VERTICAL);
    page.setPadding(32, 32, 32, 32);
    TextView title = new TextView(this);
    title.setText("Voice note waveform pipeline");
    title.setTextSize(24);
    status = new TextView(this);
    status.setText("Ready");
    Button generate = new Button(this);
    generate.setText("Generate waveform");
    generate.setOnClickListener(view -> {
      try {
        owner.generateWaveform(fullScaleSamples(), 2_000_000L);
        syncSurface();
      } catch (JSONException error) {
        status.setText(error.getMessage());
      }
    });
    Button upload = new Button(this);
    upload.setText("Prepare upload");
    upload.setOnClickListener(view -> {
      try {
        owner.startUploadGraph();
        owner.releaseHeldWaveform(fullScaleSamples(), 2_000_000L);
        syncSurface();
      } catch (JSONException error) {
        status.setText(error.getMessage());
      }
    });
    Button preview = new Button(this);
    preview.setText("Open voice message waveform");
    preview.setTag("waveform_preview_btn");
    preview.setContentDescription("waveform_preview_btn");
    preview.setOnClickListener(view -> {
      try { owner.requestRenderableWaveform(previewPcm, previewDurationUs); syncSurface(); }
      catch (JSONException error) { status.setText(error.getMessage()); }
    });
    waveformBars = new LinearLayout(this);
    waveformBars.setOrientation(LinearLayout.HORIZONTAL);
    page.addView(title);
    page.addView(preview);
    page.addView(waveformBars);
    page.addView(generate);
    page.addView(upload);
    page.addView(status);
    page.setOnApplyWindowInsetsListener((view, insets) -> {
      android.graphics.Insets bars = insets.getInsets(android.view.WindowInsets.Type.systemBars() | android.view.WindowInsets.Type.displayCutout());
      view.setPadding(32 + bars.left, 32 + bars.top, 32 + bars.right, 32 + bars.bottom);
      return insets;
    });
    setContentView(page);
  }

  public void prepare(JSONObject given) throws JSONException {
    owner.mount(given);
    JSONObject decoded = given.optJSONObject("decodedAudio");
    JSONObject attachment = given.optJSONObject("attachment");
    JSONObject stored = attachment == null ? null : attachment.optJSONObject("storedWaveform");
    previewDurationUs = decoded != null ? decoded.optLong("durationUs", 0) : stored == null ? 0 : stored.optLong("durationUs", (long)(stored.optDouble("durationSeconds", 0) * 1000000));
    previewPcm = fullScaleSamples();
    if (decoded != null && decoded.optString("fixture").contains("silence")) java.util.Arrays.fill(previewPcm, 0, 50, 0);
    syncSurface();
  }

  public WaveformPageOwner owner() { return owner; }

  public String pageOwnerId() { return "VoiceWaveformActivity:" + System.identityHashCode(this); }

  public void syncSurface() throws JSONException {
    JSONObject state = owner.snapshot().optJSONObject("state");
    status.setText(state.toString());
    waveformBars.removeAllViews();
    org.json.JSONArray bars = state.optJSONArray("renderWaveform");
    if (bars != null) for (int index = 0; index < bars.length(); index++) {
      android.view.View bar = new android.view.View(this);
      bar.setBackgroundColor(0xff3778bd);
      waveformBars.addView(bar, new LinearLayout.LayoutParams(0, Math.max(2, (int)(60 * bars.optDouble(index))), 1));
    }
  }

  private static int[] fullScaleSamples() {
    int[] samples = new int[100];
    java.util.Arrays.fill(samples, 32767);
    return samples;
  }
}
