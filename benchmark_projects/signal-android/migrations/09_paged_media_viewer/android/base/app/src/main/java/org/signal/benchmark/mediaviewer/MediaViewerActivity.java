package org.signal.benchmark.mediaviewer;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Build;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

public final class MediaViewerActivity extends Activity {
  private MediaViewerPageOwner owner;
  private TextView anchorBadge;
  private LinearLayout pagerContent;
  private TextView pagerTitle;
  private TextView pagerMeta;
  private LinearLayout pagerPagesRow;
  private EditText pagerPosInput;
  private LinearLayout albumRailRow;
  private EditText railAttachmentInput;
  private TextView status;

  private float touchStartX;
  private float touchStartY;
  private float touchLastX;
  private float touchLastY;
  private boolean touchTracking;

  @Override
  public void onCreate(Bundle state) {
    super.onCreate(state);
    owner = new MediaViewerPageOwner();

    final LinearLayout page = new LinearLayout(this);
    page.setOrientation(LinearLayout.VERTICAL);
    page.setBackgroundColor(Color.parseColor("#FFFFFF"));
    int topPad = Math.max(dp(24), statusBarHeight() + dp(8));
    page.setPadding(dp(12), topPad, dp(12), dp(12));
    if (Build.VERSION.SDK_INT >= 20) {
      page.setOnApplyWindowInsetsListener((v, insets) -> {
        int insetTop = Math.max(dp(24), insets.getSystemWindowInsetTop() + dp(8));
        int insetBottom = Math.max(dp(12), insets.getSystemWindowInsetBottom() + dp(8));
        v.setPadding(dp(12), insetTop, dp(12), insetBottom);
        return insets;
      });
    }

    LinearLayout headerRow = new LinearLayout(this);
    headerRow.setOrientation(LinearLayout.HORIZONTAL);
    headerRow.setGravity(Gravity.CENTER_VERTICAL);
    TextView title = new TextView(this);
    title.setText("Paged Media Viewer");
    title.setTextSize(17f);
    title.setTypeface(null, Typeface.BOLD);
    title.setLayoutParams(new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
    anchorBadge = new TextView(this);
    setControlId(anchorBadge, "mv_shared_element_anchor");
    anchorBadge.setText("Shared Anchor");
    anchorBadge.setTextSize(11f);
    anchorBadge.setBackgroundColor(Color.parseColor("#E8EEF8"));
    anchorBadge.setPadding(dp(8), dp(4), dp(8), dp(4));
    headerRow.addView(title);
    headerRow.addView(anchorBadge);
    page.addView(headerRow);

    FrameLayout pagerSurface = new FrameLayout(this);
    setControlId(pagerSurface, "mv_pager_surface");
    pagerSurface.setClickable(true);
    pagerSurface.setFocusable(true);
    pagerSurface.setBackgroundColor(Color.parseColor("#EEF3FA"));
    LinearLayout.LayoutParams surfaceLp = new LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, dp(136));
    surfaceLp.topMargin = dp(8);
    pagerSurface.setLayoutParams(surfaceLp);

    pagerContent = new LinearLayout(this);
    pagerContent.setOrientation(LinearLayout.VERTICAL);
    pagerContent.setGravity(Gravity.CENTER);
    pagerContent.setPadding(dp(12), dp(10), dp(12), dp(10));
    pagerTitle = new TextView(this);
    pagerTitle.setTextSize(16f);
    pagerTitle.setTypeface(null, Typeface.BOLD);
    pagerTitle.setGravity(Gravity.CENTER);
    pagerMeta = new TextView(this);
    pagerMeta.setTextSize(11f);
    pagerMeta.setGravity(Gravity.CENTER);
    TextView gestureHint = new TextView(this);
    gestureHint.setText("Swipe left/right to page · Drag down/up to dismiss");
    gestureHint.setTextSize(10f);
    gestureHint.setTextColor(Color.parseColor("#556677"));
    gestureHint.setGravity(Gravity.CENTER);
    pagerContent.addView(pagerTitle);
    pagerContent.addView(pagerMeta);
    pagerContent.addView(gestureHint);
    pagerSurface.addView(pagerContent, new FrameLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

    pagerSurface.setOnTouchListener((v, event) -> {
      int action = event.getActionMasked();
      if (action == MotionEvent.ACTION_DOWN) {
        if (v.getParent() != null) {
          v.getParent().requestDisallowInterceptTouchEvent(true);
        }
        touchStartX = event.getX();
        touchStartY = event.getY();
        touchLastX = touchStartX;
        touchLastY = touchStartY;
        touchTracking = true;
        return true;
      } else if (action == MotionEvent.ACTION_MOVE) {
        if (touchTracking) {
          touchLastX = event.getX();
          touchLastY = event.getY();
          pagerContent.setTranslationX((touchLastX - touchStartX) * 0.25f);
          pagerContent.setTranslationY((touchLastY - touchStartY) * 0.25f);
        }
        return true;
      } else if (action == MotionEvent.ACTION_CANCEL) {
        touchTracking = false;
        pagerContent.setTranslationX(0f);
        pagerContent.setTranslationY(0f);
        return true;
      } else if (action == MotionEvent.ACTION_UP) {
        if (!touchTracking) {
          return true;
        }
        touchTracking = false;
        float endX = event.getX();
        float endY = event.getY();
        float dx = endX - touchStartX;
        float dy = endY - touchStartY;
        pagerContent.setTranslationX(0f);
        pagerContent.setTranslationY(0f);
        float slop = dp(24);
        if (Math.abs(dx) >= slop && Math.abs(dx) >= Math.abs(dy)) {
          int curPos = currentPosition();
          int nextPos = dx < 0 ? curPos + 1 : Math.max(0, curPos - 1);
          dispatch(pageScrolledEvent(curPos, nextPos));
        } else if (Math.abs(dy) >= slop && Math.abs(dy) > Math.abs(dx)) {
          boolean toShared = dy < 0;
          dispatch(dragDismissEvent(toShared));
        }
        return true;
      }
      return false;
    });
    page.addView(pagerSurface);

    HorizontalScrollView pagesScroll = new HorizontalScrollView(this);
    LinearLayout.LayoutParams pagesScrollLp = new LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
    pagesScrollLp.topMargin = dp(6);
    pagesScroll.setLayoutParams(pagesScrollLp);
    pagerPagesRow = new LinearLayout(this);
    pagerPagesRow.setOrientation(LinearLayout.HORIZONTAL);
    setControlId(pagerPagesRow, "mv_pager_pages_row");
    pagesScroll.addView(pagerPagesRow);
    page.addView(pagesScroll);

    LinearLayout settleRow = new LinearLayout(this);
    settleRow.setOrientation(LinearLayout.HORIZONTAL);
    settleRow.setGravity(Gravity.CENTER_VERTICAL);
    LinearLayout.LayoutParams settleRowLp = new LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
    settleRowLp.topMargin = dp(4);
    settleRow.setLayoutParams(settleRowLp);
    pagerPosInput = new EditText(this);
    setControlId(pagerPosInput, "mv_pager_pos_input");
    pagerPosInput.setHint("Page pos");
    pagerPosInput.setInputType(InputType.TYPE_CLASS_NUMBER);
    pagerPosInput.setTextSize(12f);
    pagerPosInput.setShowSoftInputOnFocus(false);
    pagerPosInput.setLayoutParams(new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
    Button settleBtn = compactButton("Settle Page", "mv_pager_settle_btn");
    settleBtn.setOnClickListener(v -> {
      String raw = pagerPosInput.getText() == null ? "" : pagerPosInput.getText().toString().trim();
      int pos = currentPosition();
      if (!raw.isEmpty()) {
        try {
          pos = Integer.parseInt(raw);
        } catch (NumberFormatException ignored) {
          return;
        }
      }
      dispatch(pageSettledEvent(pos));
    });
    settleRow.addView(pagerPosInput);
    settleRow.addView(settleBtn);
    page.addView(settleRow);

    HorizontalScrollView railScroll = new HorizontalScrollView(this);
    LinearLayout.LayoutParams railScrollLp = new LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
    railScrollLp.topMargin = dp(6);
    railScroll.setLayoutParams(railScrollLp);
    albumRailRow = new LinearLayout(this);
    albumRailRow.setOrientation(LinearLayout.HORIZONTAL);
    setControlId(albumRailRow, "mv_album_rail");
    railScroll.addView(albumRailRow);
    page.addView(railScroll);

    LinearLayout railSelectRow = new LinearLayout(this);
    railSelectRow.setOrientation(LinearLayout.HORIZONTAL);
    railSelectRow.setGravity(Gravity.CENTER_VERTICAL);
    LinearLayout.LayoutParams railSelectLp = new LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
    railSelectLp.topMargin = dp(4);
    railSelectRow.setLayoutParams(railSelectLp);
    railAttachmentInput = new EditText(this);
    setControlId(railAttachmentInput, "mv_rail_attachment_input");
    railAttachmentInput.setHint("Attachment ID");
    railAttachmentInput.setInputType(InputType.TYPE_CLASS_NUMBER);
    railAttachmentInput.setTextSize(12f);
    railAttachmentInput.setShowSoftInputOnFocus(false);
    railAttachmentInput.setLayoutParams(new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
    Button selectRailBtn = compactButton("Select Rail", "mv_rail_select_btn");
    selectRailBtn.setOnClickListener(v -> {
      String raw = railAttachmentInput.getText() == null ? "" : railAttachmentInput.getText().toString().trim();
      if (raw.isEmpty()) {
        return;
      }
      try {
        long id = Long.parseLong(raw);
        dispatch(railItemClickedEvent(id));
      } catch (NumberFormatException ignored) {
      }
    });
    railSelectRow.addView(railAttachmentInput);
    railSelectRow.addView(selectRailBtn);
    page.addView(railSelectRow);

    ScrollView statusScroll = new ScrollView(this);
    LinearLayout.LayoutParams statusLp = new LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f);
    statusLp.topMargin = dp(6);
    statusScroll.setLayoutParams(statusLp);
    status = new TextView(this);
    status.setTextSize(11f);
    statusScroll.addView(status);
    page.addView(statusScroll);

    setContentView(page);
    try {
      owner.mount(new JSONObject());
      syncSurface();
    } catch (JSONException error) {
      status.setText(error.getMessage());
    }
  }

  public void prepare(JSONObject given) throws JSONException {
    if (pagerPosInput != null) {
      pagerPosInput.setText("");
    }
    if (railAttachmentInput != null) {
      railAttachmentInput.setText("");
    }
    owner.mount(given);
    syncSurface();
  }

  public void dispatch(JSONObject event) {
    try {
      owner.dispatch(event);
      syncSurface();
    } catch (JSONException error) {
      status.setText(error.getMessage());
    }
  }

  public MediaViewerPageOwner owner() {
    return owner;
  }

  public String pageOwnerId() {
    return "MediaViewerActivity:" + System.identityHashCode(this);
  }

  private int currentPosition() {
    try {
      return owner.snapshot().getJSONObject("state").optInt("position", 0);
    } catch (JSONException ignored) {
      return 0;
    }
  }

  private void syncSurface() throws JSONException {
    JSONObject state = owner.snapshot().optJSONObject("state");
    if (state == null) {
      state = new JSONObject();
    }
    long currentId = state.optLong("currentAttachmentId", 0L);
    int position = state.optInt("position", 0);
    JSONArray items = state.optJSONArray("items");
    int itemCount = items != null ? items.length() : 0;
    boolean ready = state.optBoolean("mediaReady", false);
    boolean finished = state.optBoolean("finished", false);
    boolean returning = state.optBoolean("isReturningToSharedElement", false);

    pagerTitle.setText(itemCount > 0 || currentId > 0 ? "Media #" + currentId : "No media");
    pagerMeta.setText("pos=" + position + " | count=" + itemCount + " | ready=" + ready + " | finished=" + finished);
    anchorBadge.setText(returning ? "Anchor (returning)" : "Shared Anchor");

    pagerPagesRow.removeAllViews();
    albumRailRow.removeAllViews();
    for (int i = 0; i < itemCount; i++) {
      final int pageIndex = i;
      final long itemId = items.optLong(i, 0L);

      Button pageBtn = compactButton(
          (pageIndex == position ? "* " : "") + "P" + pageIndex + " (#" + itemId + ")",
          "mv_pager_page_" + pageIndex);
      pageBtn.setOnClickListener(v -> dispatch(pageSettledEvent(pageIndex)));
      LinearLayout.LayoutParams pLp = new LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
      pLp.rightMargin = dp(6);
      pagerPagesRow.addView(pageBtn, pLp);

      Button railBtn = compactButton(
          (itemId == currentId ? "* " : "") + "Item #" + itemId,
          "mv_rail_item_" + itemId);
      railBtn.setOnClickListener(v -> dispatch(railItemClickedEvent(itemId)));
      LinearLayout.LayoutParams rLp = new LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
      rLp.rightMargin = dp(6);
      albumRailRow.addView(railBtn, rLp);
    }

    status.setText(state.toString());
  }

  private Button compactButton(String label, String controlId) {
    Button btn = new Button(this);
    setControlId(btn, controlId);
    btn.setText(label);
    btn.setAllCaps(false);
    btn.setTextSize(11f);
    btn.setMinHeight(0);
    btn.setMinimumHeight(0);
    btn.setMinWidth(0);
    btn.setMinimumWidth(0);
    btn.setPadding(dp(10), dp(6), dp(10), dp(6));
    return btn;
  }

  private static void setControlId(View view, String controlId) {
    view.setContentDescription(controlId);
    view.setTag(controlId);
  }

  private int dp(int value) {
    return Math.round(value * getResources().getDisplayMetrics().density);
  }

  private int statusBarHeight() {
    int resId = getResources().getIdentifier("status_bar_height", "dimen", "android");
    return resId > 0 ? getResources().getDimensionPixelSize(resId) : 0;
  }

  private static JSONObject pageScrolledEvent(int fromPos, int toPos) {
    try {
      return new JSONObject()
          .put("name", "pageScrolledAndSettled")
          .put("positions", new JSONArray().put(fromPos).put(toPos));
    } catch (JSONException error) {
      throw new IllegalStateException(error);
    }
  }

  private static JSONObject pageSettledEvent(int position) {
    try {
      return new JSONObject().put("name", "pageSettled").put("position", position);
    } catch (JSONException error) {
      throw new IllegalStateException(error);
    }
  }

  private static JSONObject railItemClickedEvent(long attachmentId) {
    try {
      return new JSONObject().put("name", "railItemClicked").put("attachmentId", attachmentId);
    } catch (JSONException error) {
      throw new IllegalStateException(error);
    }
  }

  private static JSONObject dragDismissEvent(boolean toSharedElement) {
    try {
      return new JSONObject().put("name", "dragDismissed").put("toSharedElement", toSharedElement);
    } catch (JSONException error) {
      throw new IllegalStateException(error);
    }
  }
}
