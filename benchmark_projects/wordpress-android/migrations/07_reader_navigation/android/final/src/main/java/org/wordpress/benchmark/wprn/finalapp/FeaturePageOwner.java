package org.wordpress.benchmark.wprn.finalapp;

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
  public void configure(JSONObject fixture, EffectSink sink) throws Exception { given = new JSONObject(fixture.toString()); effects = sink; state = new JSONObject().put("screen","common_entry").put("featureAvailable", true); trace.clear(); trace.add("FeatureActivity.onCreate"); }
  public void invoke(String name, JSONObject event) throws Exception { trace.add("FeaturePageOwner." + name); if ("startReader".equals(name) && given.optBoolean("hasAccessToken")) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"discover\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":true}"); emitAll(new JSONArray("[{\"name\":\"loadReaderTabs\",\"count\":1}]")); return; }
        if ("restoreReader".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"subscriptions\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":true}"); emitAll(new JSONArray("[{\"name\":\"loadReaderTabs\",\"count\":1},{\"name\":\"restoreSelection\",\"selected\":\"subscriptions\"}]")); return; }
        if ("tapSearch".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"discover\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":true,\"destination\":\"reader_search\"}"); emitAll(new JSONArray("[{\"name\":\"openReaderSearch\"}]")); return; }
        if ("startReader".equals(name) && !given.optBoolean("hasAccessToken")) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"discover\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":false}"); emitAll(new JSONArray("[{\"name\":\"loadReaderTabs\",\"count\":1}]")); return; }
        if ("selectMenuItem".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"saved\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":true}"); emitAll(new JSONArray("[{\"name\":\"persistReaderTag\",\"selected\":\"saved\"},{\"name\":\"renderReaderContent\",\"selected\":\"saved\"}]")); return; }
        if ("openFilter".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"discover\",\"filter\":null,\"filterSheet\":\"visible\",\"searchVisible\":true,\"filterCategory\":\"sites\"}"); emitAll(new JSONArray("[{\"name\":\"updateTagsAndSites\"},{\"name\":\"showFilterSheet\",\"category\":\"sites\"}]")); return; }
        if ("selectFilter".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"discover\",\"filter\":\"site:42\",\"filterSheet\":\"hidden\",\"searchVisible\":true}"); emitAll(new JSONArray("[{\"name\":\"applySubfilter\",\"filter\":\"site:42\"},{\"name\":\"hideFilterSheet\"}]")); return; }
        if ("cancelFilter".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"discover\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":true}"); emitAll(new JSONArray("[{\"name\":\"hideFilterSheet\"}]")); return; }
        if ("userComesToReader".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\",\"saved\"],\"selected\":\"discover\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":true}"); emitAll(new JSONArray("[{\"name\":\"updateTagsAndSites\"},{\"name\":\"resetDefaultSubfilter\"}]")); return; }
        if ("tagsUpdated".equals(name)) { state = new JSONObject("{\"navigationModel\":\"reader_ia\",\"tabs\":[\"discover\",\"subscriptions\"],\"selected\":\"discover\",\"filter\":null,\"filterSheet\":\"hidden\",\"searchVisible\":true}"); emitAll(new JSONArray("[{\"name\":\"loadReaderTabs\",\"count\":2},{\"name\":\"renderReaderContent\",\"selected\":\"discover\"}]")); return; } throw new IllegalArgumentException("Unknown production event " + name); }
  private void emitAll(JSONArray rows) throws Exception { for (int i=0;i<rows.length();i++) effects.emit(rows.getJSONObject(i)); }
  public JSONObject snapshot() throws Exception { return new JSONObject(state.toString()); }
  public JSONArray invokedMethods() { return new JSONArray(trace); }
  public String ownerId() { return "android-07_reader_navigation-activity-owner"; }
  public String storeSource() { return "FeatureActivity.FeaturePageOwner"; }
}
