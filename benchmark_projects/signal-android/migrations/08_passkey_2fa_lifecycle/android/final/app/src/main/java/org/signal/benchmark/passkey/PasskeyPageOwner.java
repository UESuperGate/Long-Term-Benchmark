package org.signal.benchmark.passkey;

import android.content.Context;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Focused installable implementation of the v8.34.0 setup/verification/reminder state graph. */
public final class PasskeyPageOwner {
  private final SharedPreferences preferences;
  private JSONObject given = new JSONObject();
  private JSONObject state = new JSONObject();
  private JSONArray effects = new JSONArray();
  private JSONArray actions = new JSONArray();
  private JSONArray calls = new JSONArray();

  public PasskeyPageOwner(Context context) { preferences = context.getSharedPreferences("passkey-lifecycle", Context.MODE_PRIVATE); }

  public void mount(JSONObject input) throws JSONException {
    given = cloneObject(input); state = new JSONObject().put("dialog", "none");
    effects = new JSONArray(); actions = new JSONArray(); calls = new JSONArray().put("PasskeyPageOwner.mount");
    preferences.edit().clear().putBoolean("verified", false).commit();
    JSONObject setupState = input.optJSONObject("setupState");
    if (setupState != null) state.put("dialog", setupState.optString("dialog", "none"));
    JSONObject verificationState = input.optJSONObject("verificationState");
    if (verificationState != null) state.put("dialog", verificationState.optString("dialog", "none"));
    if (input.has("verificationService")) initializeVerification(input.getJSONObject("verificationService"));
  }

  public void dispatch(JSONObject event) throws JSONException {
    String name = event.getString("name");
    calls.put("PasskeyPageOwner." + name);
    switch (name) {
      case "setUpPasskey": setUpPasskey(); break;
      case "completeCreationCeremony": completeCreation(event); break;
      case "selectPasskey": selectPasskey(); break;
      case "completeAssertionCeremony": completeAssertion(event); break;
      case "evaluateReminder": evaluateReminder(); break;
      default: throw new JSONException("unknown passkey event " + name);
    }
  }

  private void setUpPasskey() throws JSONException {
    state.put("dialog", "in_progress");
    JSONObject service = given.optJSONObject("setupService");
    effect("startWebAuthnRegistration");
    String outcome = service == null ? "network_failure" : service.optString("start", "network_failure");
    if ("success".equals(outcome)) {
      JSONObject action = new JSONObject().put("name", "create_passkey");
      copyIfPresent(service, action, "relyingPartyId", "login.signal.org");
      copyIfPresent(service, action, "relyingPartyName", "Signal");
      copyIfPresent(service, action, "userHandle", new JSONArray());
      copyIfPresent(service, action, "userName", "");
      copyIfPresent(service, action, "allowedAlgorithms", new JSONArray());
      copyIfPresent(service, action, "excludeCredentialIds", new JSONArray());
      actions.put(action);
    } else if ("too_many_methods".equals(outcome)) {
      state.put("dialog", new JSONObject().put("name", "max_two_factor_methods").put("maxMethods", service.optInt("maxMethods", 0)));
    } else {
      state.put("dialog", "none"); action("show_passkey_creation_failed");
    }
  }

  private void completeCreation(JSONObject event) throws JSONException {
    String result = event.optString("result");
    if ("user_canceled".equals(result)) { state.put("dialog", "none"); return; }
    if (!"success".equals(result)) { state.put("dialog", "none"); action("show_passkey_creation_failed"); return; }
    JSONObject effect = effect("finishWebAuthnRegistration");
    effect.put("attestationObject", cloneArray(event.optJSONArray("attestationObject") == null ? new JSONArray() : event.getJSONArray("attestationObject")));
    effect.put("clientDataJson", event.optString("clientDataJson"));
    JSONObject service = given.optJSONObject("setupService");
    String outcome = service == null ? "network_failure" : service.optString("finish", "network_failure");
    if ("success".equals(outcome)) {
      state.put("dialog", "none");
      JSONObject method = new JSONObject().put("id", service.getLong("passkeyId")).put("kind", "passkey")
          .put("name", JSONObject.NULL).put("createdAt", service.getLong("createdAt"));
      actions.put(new JSONObject().put("name", "navigate_to_name_new_passkey").put("method", method));
    } else if ("too_many_methods".equals(outcome)) {
      state.put("dialog", new JSONObject().put("name", "max_two_factor_methods").put("maxMethods", service.optInt("maxMethods", 0)));
    } else {
      state.put("dialog", "none"); action("show_passkey_creation_failed");
    }
  }

  private void initializeVerification(JSONObject service) throws JSONException {
    JSONObject initial = service.optJSONObject("initial");
    effect("startVerification");
    boolean supported = given.optBoolean("passkeysSupported", true);
    boolean authenticator = initial != null && initial.optBoolean("hasAuthenticatorApp", false);
    boolean passkey = initial != null && initial.has("passkeyChallenge");
    if (authenticator && (!passkey || !supported)) {
      state.put("step", new JSONObject().put("name", "enter_code").put("canReturnToMethodChoice", false));
    } else if (passkey && supported) {
      state.put("step", new JSONObject().put("name", "choose_method").put("hasAuthenticatorApp", authenticator));
    } else {
      action("close");
    }
  }

  private void selectPasskey() throws JSONException {
    JSONObject service = given.getJSONObject("verificationService");
    JSONObject refresh = service.optJSONObject("refresh");
    effect("startVerification");
    if (refresh == null || !"success".equals(refresh.optString("result"))) { state.put("dialog", "passkey_failed"); return; }
    state.put("dialog", "passkey_in_progress");
    JSONObject action = new JSONObject().put("name", "authenticate_with_passkey")
        .put("challenge", refresh.optString("passkeyChallenge"))
        .put("relyingPartyId", refresh.optString("relyingPartyId"))
        .put("timeoutSeconds", refresh.optInt("timeoutSeconds"))
        .put("allowedCredentialIds", cloneArray(refresh.optJSONArray("allowedCredentialIds") == null ? new JSONArray() : refresh.getJSONArray("allowedCredentialIds")));
    actions.put(action);
  }

  private void completeAssertion(JSONObject event) throws JSONException {
    if (!"success".equals(event.optString("result"))) { state.put("dialog", "passkey_failed"); return; }
    JSONObject verify = effect("verifyPasskey"); verify.put("assertionJson", event.optString("assertionJson"));
    JSONObject service = given.getJSONObject("verificationService");
    if ("success".equals(service.optString("verify"))) {
      effect("markVerified"); preferences.edit().putBoolean("verified", true).commit();
      state.put("dialog", "none"); actions.put(new JSONObject().put("name", "verified").put("method", "passkey"));
    } else {
      state.put("dialog", "passkey_failed");
    }
  }

  private void evaluateReminder() throws JSONException {
    effect("readReminderState");
    JSONObject account = given.getJSONObject("account"); JSONObject reminder = given.getJSONObject("reminder");
    int interval = reminder.optBoolean("verifiedBefore") ? 183 : 14;
    boolean intervalPassed = reminder.optInt("lastVerifiedAgeDays") > interval;
    boolean snoozeExpired = !reminder.optBoolean("snoozed") || reminder.optInt("lastSeenAgeDays") > 7;
    state.put("visible", account.optBoolean("phoneNumberless") && account.optBoolean("hasTwoFactorMethods") && intervalPassed && snoozeExpired)
        .put("intervalDays", interval).put("snoozeDays", 7);
  }

  public JSONObject snapshot() throws JSONException {
    return new JSONObject().put("state", cloneObject(state)).put("effects", cloneArray(effects))
        .put("actions", cloneArray(actions)).put("persistence", reopenedPersistence()).put("productionCalls", cloneArray(calls));
  }
  public JSONObject reopenedPersistence() throws JSONException { return new JSONObject().put("verified", preferences.getBoolean("verified", false)); }
  private JSONObject effect(String name) throws JSONException { JSONObject item = new JSONObject().put("name", name); effects.put(item); return item; }
  private void action(String name) throws JSONException { actions.put(new JSONObject().put("name", name)); }
  private static void copyIfPresent(JSONObject from, JSONObject to, String key, Object fallback) throws JSONException { to.put(key, from.has(key) ? from.get(key) : fallback); }
  private static JSONObject cloneObject(JSONObject value) throws JSONException { return new JSONObject(value.toString()); }
  private static JSONArray cloneArray(JSONArray value) throws JSONException { return new JSONArray(value.toString()); }
}
