package org.wordpress.benchmark.wpap.base;

import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;

public final class FeaturePageOwner {
  public interface EffectSink { void emit(JSONObject effect) throws Exception; }
  private JSONObject given = new JSONObject();
  private JSONObject state = new JSONObject();
  private EffectSink effects;
  private final List<String> trace = new ArrayList<>();
  public void configure(JSONObject fixture, EffectSink sink) throws Exception { given = new JSONObject(fixture.toString()); effects = sink; state = new JSONObject().put("screen","common_entry").put("featureAvailable", false); trace.clear(); trace.add("FeatureActivity.onCreate"); }
  public void invoke(String name, JSONObject event) throws Exception { trace.add("FeaturePageOwner." + name); if (name != null) { state = new JSONObject().put("screen", "legacy_common_entry").put("featureAvailable", false); effects.emit(new JSONObject().put("name", "featureUnavailable")); return; } throw new IllegalArgumentException("Unknown production event " + name); }
  private void emitAll(JSONArray rows) throws Exception { for (int i=0;i<rows.length();i++) effects.emit(rows.getJSONObject(i)); }
  public JSONObject snapshot() throws Exception { return new JSONObject(state.toString()); }
  public JSONArray invokedMethods() { return new JSONArray(trace); }
  public String ownerId() { return "android-09_application_password_login-activity-owner"; }
  public String storeSource() { return "FeatureActivity.FeaturePageOwner"; }
}
