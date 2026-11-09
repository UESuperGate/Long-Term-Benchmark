package org.wordpress.benchmark.wpsm.finalapp;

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
  public void invoke(String name, JSONObject event) throws Exception { trace.add("FeaturePageOwner." + name); if ("openSiteMonitoring".equals(name) && given.optBoolean("networkAvailable") && !given.optString("username").isEmpty() && !given.optString("accessToken").isEmpty()) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"prepared\",\"php_logs\":\"prepared\",\"web_server_logs\":\"prepared\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"trackActivityLaunched\"},{\"name\":\"prepareTab\",\"tab\":\"metrics\"},{\"name\":\"prepareTab\",\"tab\":\"php_logs\"},{\"name\":\"prepareTab\",\"tab\":\"web_server_logs\"}]")); return; }
        if ("openSiteMonitoring".equals(name) && !given.optBoolean("networkAvailable")) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"no_network_error\",\"php_logs\":\"no_network_error\",\"web_server_logs\":\"no_network_error\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"trackActivityLaunched\"},{\"name\":\"showNoNetworkError\",\"tab\":\"metrics\"},{\"name\":\"showNoNetworkError\",\"tab\":\"php_logs\"},{\"name\":\"showNoNetworkError\",\"tab\":\"web_server_logs\"}]")); return; }
        if ("retryTab".equals(name)) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"prepared\",\"php_logs\":\"no_network_error\",\"web_server_logs\":\"no_network_error\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"prepareTab\",\"tab\":\"metrics\"}]")); return; }
        if ("openSiteMonitoring".equals(name) && given.optString("username").isEmpty()) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"generic_error\",\"php_logs\":\"generic_error\",\"web_server_logs\":\"generic_error\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"trackActivityLaunched\"},{\"name\":\"showGenericError\",\"tab\":\"metrics\"},{\"name\":\"showGenericError\",\"tab\":\"php_logs\"},{\"name\":\"showGenericError\",\"tab\":\"web_server_logs\"}]")); return; }
        if ("openSiteMonitoring".equals(name) && !given.optString("username").isEmpty() && given.optString("accessToken").isEmpty()) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"generic_error\",\"php_logs\":\"generic_error\",\"web_server_logs\":\"generic_error\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"trackActivityLaunched\"},{\"name\":\"showGenericError\",\"tab\":\"metrics\"},{\"name\":\"showGenericError\",\"tab\":\"php_logs\"},{\"name\":\"showGenericError\",\"tab\":\"web_server_logs\"}]")); return; }
        if ("urlLoaded".equals(name) && state.optJSONObject("tabs") != null && "prepared".equals(state.optJSONObject("tabs").optString(event.optString("tab")))) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"loaded\",\"php_logs\":\"prepared\",\"web_server_logs\":\"prepared\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"renderLoadedTab\",\"tab\":\"metrics\"}]")); return; }
        if ("urlLoaded".equals(name) && state.optJSONObject("tabs") == null) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"preparing\",\"php_logs\":\"preparing\",\"web_server_logs\":\"preparing\"},\"refreshing\":false}"); emitAll(new JSONArray("[]")); return; }
        if ("webViewError".equals(name)) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"prepared\",\"php_logs\":\"generic_error\",\"web_server_logs\":\"prepared\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"showGenericError\",\"tab\":\"php_logs\"}]")); return; }
        if ("refreshTab".equals(name)) { state = new JSONObject("{\"selectedTab\":\"metrics\",\"tabs\":{\"metrics\":\"prepared\",\"php_logs\":\"prepared\",\"web_server_logs\":\"prepared\"},\"refreshing\":false,\"statesInOrder\":[\"loaded\",\"refreshing\",\"prepared\"],\"refreshDelayMs\":500}"); emitAll(new JSONArray("[{\"name\":\"prepareTab\",\"tab\":\"metrics\"},{\"name\":\"completeRefresh\",\"tab\":\"metrics\",\"delayMs\":500}]")); return; }
        if ("openDeepLink".equals(name)) { state = new JSONObject("{\"selectedTab\":\"web_server_logs\",\"tabs\":{\"metrics\":\"prepared\",\"php_logs\":\"prepared\",\"web_server_logs\":\"prepared\"},\"refreshing\":false}"); emitAll(new JSONArray("[{\"name\":\"trackActivityLaunched\"},{\"name\":\"prepareTab\",\"tab\":\"metrics\"},{\"name\":\"prepareTab\",\"tab\":\"php_logs\"},{\"name\":\"prepareTab\",\"tab\":\"web_server_logs\"},{\"name\":\"selectDeepLinkedTab\",\"tab\":\"web_server_logs\"}]")); return; } throw new IllegalArgumentException("Unknown production event " + name); }
  private void emitAll(JSONArray rows) throws Exception { for (int i=0;i<rows.length();i++) effects.emit(rows.getJSONObject(i)); }
  public JSONObject snapshot() throws Exception { return new JSONObject(state.toString()); }
  public JSONArray invokedMethods() { return new JSONArray(trace); }
  public String ownerId() { return "android-06_site_monitoring-activity-owner"; }
  public String storeSource() { return "FeatureActivity.FeaturePageOwner"; }
}
