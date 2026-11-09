package org.wordpress.benchmark.wprn.finalapp;
import android.app.Activity; import android.os.Bundle; import android.widget.LinearLayout; import android.widget.TextView; import org.json.JSONObject;
public final class FeatureActivity extends Activity {
  private FeaturePageOwner owner; private TextView summary;
  @Override public void onCreate(Bundle state) { super.onCreate(state); owner=new FeaturePageOwner(); try { owner.configure(new JSONObject(), effect -> {}); } catch(Exception e) { throw new IllegalStateException(e); } LinearLayout column=new LinearLayout(this); column.setOrientation(LinearLayout.VERTICAL); TextView title=new TextView(this); title.setText("Reader Navigation and Filtering"); title.setTextSize(28); summary=new TextView(this); render(); column.addView(title); column.addView(summary); setContentView(column); }
  public FeaturePageOwner pageOwner() { return owner; } public void render() { try { summary.setText(owner.snapshot().toString()); } catch(Exception e) { throw new IllegalStateException(e); } }
}
