package org.signal.benchmark.mediaviewer;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Focused installable implementation of the v8.34.0 paged viewer state graph. */
public final class MediaViewerPageOwner {
  private JSONObject given = new JSONObject(); private JSONObject state = new JSONObject(); private JSONObject heldCheckpoint = new JSONObject();
  private JSONArray effects = new JSONArray(); private JSONArray actions = new JSONArray(); private JSONArray calls = new JSONArray();
  private boolean hasAppliedPagedData; private JSONArray pendingPage; private long nextRequestId = 1;

  public void mount(JSONObject input) throws JSONException {
    given = new JSONObject(input.toString()); effects = new JSONArray(); actions = new JSONArray(); calls = new JSONArray().put("MediaViewerPageOwner.mount"); heldCheckpoint = new JSONObject(); pendingPage = null;
    state = new JSONObject().put("items", new JSONArray()).put("position", 0).put("finished", false).put("mediaReady", input.optBoolean("mediaReady", false))
        .put("dataSourceGeneration", 1).put("pagerScrollInProgress", input.optBoolean("pagerScrollInProgress", false)).put("registeredAttachmentObserver", true);
    JSONObject initial = input.optJSONObject("initialItem");
    if (initial != null) { state.getJSONArray("items").put(initial.optLong("id")); state.put("currentAttachmentId", initial.optLong("id")); }
    hasAppliedPagedData = input.optBoolean("pagedDataApplied", false) || (input.has("page") && input.has("position"));
    if (hasAppliedPagedData) {
      setItems(input.getJSONArray("page")); state.put("position", input.optInt("position", 0)); updateCurrent();
    }
    if (input.has("scrollRequest")) { state.put("scrollRequest", new JSONObject(input.getJSONObject("scrollRequest").toString())); nextRequestId = input.getJSONObject("scrollRequest").optLong("id", 0) + 1; }
  }

  public void dispatch(JSONObject event) throws JSONException {
    String name = event.getString("name"); calls.put("MediaViewerPageOwner." + name);
    switch (name) {
      case "applyPagedData": applyPagedData(given.getJSONArray("page")); break;
      case "applyPagedDataThenPagerIdle": applyPagedDataThenIdle(given.getJSONArray("page")); break;
      case "pageScrolledAndSettled": preloadCallbacks(event.optJSONArray("positions")); break;
      case "railItemClicked": railItemClicked(event.getLong("attachmentId")); break;
      case "pageSettled": pageSettled(event.getInt("position")); break;
      case "dataInvalidated": dataInvalidated(); break;
      case "mediaReadyThenApplyPagedData": mediaReadyThenPage(); break;
      case "dragDismissed": dragDismissed(event.optBoolean("toSharedElement")); break;
      default: throw new JSONException("unknown media viewer event " + name);
    }
  }

  private void applyPagedData(JSONArray page) throws JSONException {
    if (!hasAppliedPagedData && state.optBoolean("pagerScrollInProgress")) { pendingPage = new JSONArray(page.toString()); state.put("pendingPage", ids(page)); return; }
    boolean first = !hasAppliedPagedData; hasAppliedPagedData = true; setItems(page);
    if (first) {
      long start = given.optLong("startingAttachmentId"); int index = findIndex(start); effect("findDisplayIndex").put("attachmentId", start);
      if (index >= 0) { state.put("position", index).put("scrollRequest", new JSONObject().put("position", index).put("animated", false)); }
    }
    updateCurrent();
  }

  private void applyPagedDataThenIdle(JSONArray page) throws JSONException {
    applyPagedData(page); heldCheckpoint = snapshot(); state.put("pagerScrollInProgress", false);
    if (pendingPage != null) { JSONArray held = pendingPage; pendingPage = null; state.put("pendingPage", new JSONArray()); effect("applyPendingPagedData"); applyPagedData(held); }
  }

  private void preloadCallbacks(JSONArray positions) throws JSONException {
    if (!hasAppliedPagedData) return;
    for (int i = 0; positions != null && i < positions.length(); i++) { state.put("position", positions.getInt(i)); updateCurrent(); }
  }

  private void railItemClicked(long attachmentId) throws JSONException {
    int index = findIndex(attachmentId); if (index < 0) return;
    state.put("position", index).put("scrollRequest", new JSONObject().put("id", nextRequestId++).put("position", index).put("animated", true)); updateCurrent();
    effect("railSelectionChanged").put("attachmentId", attachmentId);
  }

  private void pageSettled(int position) throws JSONException {
    state.put("position", position).put("pagingControllerPosition", position); updateCurrent();
    JSONObject request = state.optJSONObject("scrollRequest"); if (request != null && request.optInt("position") == position) state.put("scrollRequest", JSONObject.NULL);
    effect("pagingControllerOnSettled").put("position", position);
  }

  private void dataInvalidated() throws JSONException {
    long current = state.optLong("currentAttachmentId"); effect("attachmentExists").put("attachmentId", current);
    JSONObject repository = given.getJSONObject("repository");
    if (!repository.optBoolean("currentExists")) { state.put("finished", true); action("finish"); return; }
    state.put("dataSourceGeneration", state.optInt("dataSourceGeneration") + 1); effect("rebuildPagedData");
  }

  private void mediaReadyThenPage() throws JSONException { state.put("mediaReady", true); effect("applyPagedData"); applyPagedData(given.getJSONArray("laterPage")); state.put("mediaReady", true); }
  private void dragDismissed(boolean toShared) throws JSONException {
    effect("completeDragDismiss").put("toSharedElement", toShared); state.put("finished", true).put("isReturningToSharedElement", toShared);
    action(toShared ? "finish_after_transition" : "finish_after_drag_dismiss");
  }
  private void setItems(JSONArray page) throws JSONException { state.put("items", ids(page)); }
  private JSONArray ids(JSONArray page) throws JSONException { JSONArray ids = new JSONArray(); for (int i = 0; i < page.length(); i++) ids.put(page.getJSONObject(i).getLong("id")); return ids; }
  private int findIndex(long id) throws JSONException { JSONArray items = state.getJSONArray("items"); for (int i = 0; i < items.length(); i++) if (items.getLong(i) == id) return i; return -1; }
  private void updateCurrent() throws JSONException { JSONArray items = state.getJSONArray("items"); int position = state.optInt("position"); if (position >= 0 && position < items.length()) state.put("currentAttachmentId", items.getLong(position)); }
  private JSONObject effect(String name) throws JSONException { JSONObject item = new JSONObject().put("name", name); effects.put(item); return item; }
  private void action(String name) throws JSONException { actions.put(new JSONObject().put("name", name)); state.put("action", new JSONObject().put("name", name)); }
  public JSONObject checkpoint() throws JSONException { return new JSONObject(heldCheckpoint.toString()); }
  public JSONObject snapshot() throws JSONException { return new JSONObject().put("state", new JSONObject(state.toString())).put("effects", new JSONArray(effects.toString())).put("actions", new JSONArray(actions.toString())).put("productionCalls", new JSONArray(calls.toString())); }
}
