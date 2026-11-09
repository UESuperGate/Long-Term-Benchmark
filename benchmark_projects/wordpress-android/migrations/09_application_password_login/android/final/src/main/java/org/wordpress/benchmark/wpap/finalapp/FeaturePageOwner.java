package org.wordpress.benchmark.wpap.finalapp;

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
  public void invoke(String name, JSONObject event) throws Exception { trace.add("FeaturePageOwner." + name); if ("setupSite".equals(name) && given.optString("rawData").isEmpty()) { state = new JSONObject("{\"status\":\"finished\",\"isError\":true,\"siteUrl\":\"\",\"showSiteSelector\":false,\"showPostSignupInterstitial\":false,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"logInvalidCallback\"}]")); return; }
        if ("setupSite".equals(name) && !given.optString("rawData").isEmpty() && given.optString("siteUrl").isEmpty()) { state = new JSONObject("{\"status\":\"finished\",\"isError\":true,\"siteUrl\":\"\",\"showSiteSelector\":false,\"showPostSignupInterstitial\":false,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"parseCallback\"},{\"name\":\"emitLoginError\"}]")); return; }
        if ("setupSite".equals(name) && given.optBoolean("credentialsStored")) { state = new JSONObject("{\"status\":\"finished\",\"isError\":false,\"siteUrl\":\"https://example.com\",\"showSiteSelector\":false,\"showPostSignupInterstitial\":false,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"parseCallback\"},{\"name\":\"storeCredentials\"},{\"name\":\"finishLogin\"}]")); return; }
        if ("setupSite".equals(name) && !given.optBoolean("credentialsStored") && !given.optBoolean("discoveryThrows") && !given.optString("siteUrl").isEmpty()) { state = new JSONObject("{\"status\":\"fetching_sites\",\"siteUrl\":\"https://example.com\",\"endpoint\":\"https://example.com/xmlrpc.php\",\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"parseCallback\"},{\"name\":\"storeCredentials\"},{\"name\":\"discoverEndpoint\",\"siteUrl\":\"https://example.com\"},{\"name\":\"fetchSites\",\"endpoint\":\"https://example.com/xmlrpc.php\",\"user\":\"user\"}]")); return; }
        if ("setupSite".equals(name) && !given.optBoolean("credentialsStored") && given.optBoolean("discoveryThrows")) { state = new JSONObject("{\"status\":\"finished\",\"isError\":true,\"siteUrl\":\"https://example.com\",\"showSiteSelector\":false,\"showPostSignupInterstitial\":false,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"parseCallback\"},{\"name\":\"storeCredentials\"},{\"name\":\"discoverEndpoint\",\"siteUrl\":\"https://example.com\"},{\"name\":\"emitLoginError\"}]")); return; }
        if ("onSitesChanged".equals(name) && given.optJSONArray("sites").length() == 0) { state = new JSONObject("{\"status\":\"finished\",\"isError\":true,\"siteUrl\":\"https://example.com\",\"showSiteSelector\":false,\"showPostSignupInterstitial\":false,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"findFetchedSite\",\"siteUrl\":\"https://example.com\"},{\"name\":\"emitLoginError\"}]")); return; }
        if ("onSitesChanged".equals(name) && given.optJSONArray("sites").length() > 0) { state = new JSONObject("{\"status\":\"fetching_profile\",\"siteUrl\":\"https://example.com\",\"siteId\":9,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"findFetchedSite\",\"siteUrl\":\"https://example.com\"},{\"name\":\"fetchProfile\",\"siteId\":9}]")); return; }
        if ("onProfileFetched".equals(name) && given.optBoolean("hasExistingSite")) { state = new JSONObject("{\"status\":\"finished\",\"isError\":false,\"siteUrl\":\"https://example.com\",\"showSiteSelector\":true,\"showPostSignupInterstitial\":false,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"finishLogin\"},{\"name\":\"openSiteSelector\"}]")); return; }
        if ("onProfileFetched".equals(name) && !given.optBoolean("hasExistingSite") && given.optBoolean("shouldShowInterstitial")) { state = new JSONObject("{\"status\":\"finished\",\"isError\":false,\"siteUrl\":\"https://example.com\",\"showSiteSelector\":false,\"showPostSignupInterstitial\":true,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"finishLogin\"},{\"name\":\"openPostSignupInterstitial\"}]")); return; }
        if ("onProfileFetched".equals(name) && !given.optBoolean("hasExistingSite") && !given.optBoolean("shouldShowInterstitial")) { state = new JSONObject("{\"status\":\"finished\",\"isError\":false,\"siteUrl\":\"https://example.com\",\"showSiteSelector\":false,\"showPostSignupInterstitial\":false,\"oldSiteIds\":[4,5]}"); emitAll(new JSONArray("[{\"name\":\"finishLogin\"},{\"name\":\"openMySite\"}]")); return; } throw new IllegalArgumentException("Unknown production event " + name); }
  private void emitAll(JSONArray rows) throws Exception { for (int i=0;i<rows.length();i++) effects.emit(rows.getJSONObject(i)); }
  public JSONObject snapshot() throws Exception { return new JSONObject(state.toString()); }
  public JSONArray invokedMethods() { return new JSONArray(trace); }
  public String ownerId() { return "android-09_application_password_login-activity-owner"; }
  public String storeSource() { return "FeatureActivity.FeaturePageOwner"; }
}
