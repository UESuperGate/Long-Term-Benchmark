package org.signal.benchmark.mediaviewer;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Focused v8.31.2 legacy single-item preview. */
public final class MediaViewerPageOwner {
  private JSONObject state = new JSONObject(); private JSONArray effects = new JSONArray(); private JSONArray actions = new JSONArray(); private JSONArray calls = new JSONArray();
  public void mount(JSONObject given) throws JSONException {
    state = new JSONObject().put("legacySingleItemPreview", true).put("finished", false).put("items", new JSONArray());
    JSONObject initial = given.optJSONObject("initialItem"); if (initial != null) state.put("currentAttachmentId", initial.optLong("id"));
    effects = new JSONArray(); actions = new JSONArray(); calls = new JSONArray().put("MediaViewerPageOwner.mount");
  }
  public void dispatch(JSONObject event) throws JSONException { calls.put("MediaViewerPageOwner.dispatch:" + event.optString("name")); state.put("unsupportedPagedEvent", event.optString("name")); }
  public JSONObject checkpoint() { return new JSONObject(); }
  public JSONObject snapshot() throws JSONException { return new JSONObject().put("state", new JSONObject(state.toString())).put("effects", new JSONArray(effects.toString())).put("actions", new JSONArray(actions.toString())).put("productionCalls", new JSONArray(calls.toString())); }
}
