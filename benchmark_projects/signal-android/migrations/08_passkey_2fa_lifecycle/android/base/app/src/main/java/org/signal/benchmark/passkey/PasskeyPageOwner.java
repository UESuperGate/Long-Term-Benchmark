package org.signal.benchmark.passkey;

import android.content.Context;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Focused v8.30.3 account-security page: authenticator-app second factors only. */
public final class PasskeyPageOwner {
  private final SharedPreferences preferences;
  private JSONObject given = new JSONObject();
  private JSONObject state = new JSONObject();
  private JSONArray effects = new JSONArray();
  private JSONArray actions = new JSONArray();
  private JSONArray calls = new JSONArray();

  public PasskeyPageOwner(Context context) { preferences = context.getSharedPreferences("passkey-lifecycle", Context.MODE_PRIVATE); }

  public void mount(JSONObject input) throws JSONException {
    given = cloneObject(input); state = new JSONObject().put("legacyAuthenticatorOnly", true).put("dialog", "none");
    effects = new JSONArray(); actions = new JSONArray(); calls = new JSONArray().put("PasskeyPageOwner.mount");
    preferences.edit().clear().commit();
  }

  public void dispatch(JSONObject event) throws JSONException {
    calls.put("PasskeyPageOwner.dispatch:" + event.optString("name"));
    state.put("unsupportedPasskeyEvent", event.optString("name"));
    effects.put(new JSONObject().put("name", "openLegacyAuthenticatorFlow"));
  }

  public JSONObject snapshot() throws JSONException {
    return new JSONObject().put("state", cloneObject(state)).put("effects", cloneArray(effects))
        .put("actions", cloneArray(actions)).put("persistence", reopenedPersistence()).put("productionCalls", cloneArray(calls));
  }
  public JSONObject reopenedPersistence() throws JSONException { return new JSONObject().put("verified", preferences.getBoolean("verified", false)); }
  private static JSONObject cloneObject(JSONObject value) throws JSONException { return new JSONObject(value.toString()); }
  private static JSONArray cloneArray(JSONArray value) throws JSONException { return new JSONArray(value.toString()); }
}
