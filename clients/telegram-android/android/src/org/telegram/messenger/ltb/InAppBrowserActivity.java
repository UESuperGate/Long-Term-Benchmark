package org.telegram.messenger.ltb;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

public class InAppBrowserActivity extends Activity {
    private TelegramStateStore store;
    private Button bookmarkBtn;
    private TextView historyTv;
    private TextView storyVal;
    private TextView permsVal;
    private LinearLayout tabBar;
    private TextView tabPillTv;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new TelegramStateStore(this);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F0F2F5"));

        // Browser ActionBar
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(Color.parseColor("#517DA2"));
        bar.setPadding(UiKit.dp(this, 8), UiKit.dp(this, 10), UiKit.dp(this, 12), UiKit.dp(this, 10));
        bar.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, UiKit.dp(this, 56)));

        TextView back = new TextView(this);
        back.setText("←");
        back.setContentDescription("tg-browser-back");
        back.setTextColor(Color.WHITE);
        back.setTextSize(22);
        back.setGravity(Gravity.CENTER);
        back.setLayoutParams(new LinearLayout.LayoutParams(UiKit.dp(this, 34), UiKit.dp(this, 34)));
        back.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { finish(); }
        });
        bar.addView(back);

        TextView urlPill = new TextView(this);
        urlPill.setText("telegram.org");
        urlPill.setTextColor(Color.parseColor("#1A1A1A"));
        urlPill.setTextSize(14);
        urlPill.setBackground(UiKit.pill(Color.parseColor("#EBF2F7"), 16, this));
        urlPill.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 6), UiKit.dp(this, 12), UiKit.dp(this, 6));
        LinearLayout.LayoutParams ulp = new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f);
        ulp.leftMargin = UiKit.dp(this, 8);
        ulp.rightMargin = UiKit.dp(this, 8);
        urlPill.setLayoutParams(ulp);
        bar.addView(urlPill);

        TextView minBtn = new TextView(this);
        minBtn.setText("Minimize");
        minBtn.setContentDescription("tg-browser-minimize-btn");
        minBtn.setTextColor(Color.WHITE);
        minBtn.setTextSize(12);
        minBtn.setTypeface(null, Typeface.BOLD);
        minBtn.setBackground(UiKit.pill(Color.parseColor("#3F6789"), 14, this));
        minBtn.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 6), UiKit.dp(this, 10), UiKit.dp(this, 6));
        minBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setBrowserTabs(1);
                refreshState();
            }
        });
        bar.addView(minBtn);
        root.addView(bar);

        // Content
        LinearLayout body = new LinearLayout(this);
        body.setOrientation(LinearLayout.VERTICAL);
        body.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));

        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setBackgroundColor(Color.WHITE);
        card.setPadding(UiKit.dp(this, 16), UiKit.dp(this, 16), UiKit.dp(this, 16), UiKit.dp(this, 16));
        LinearLayout.LayoutParams clp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        clp.bottomMargin = UiKit.dp(this, 10);
        card.setLayoutParams(clp);

        TextView h1 = new TextView(this);
        h1.setText("Telegram Messenger");
        h1.setTextSize(17);
        h1.setTypeface(null, Typeface.BOLD);
        h1.setTextColor(Color.parseColor("#1A1A1A"));
        card.addView(h1);

        TextView h2 = new TextView(this);
        h2.setText("Fast. Secure. Powerful. Browse articles and mini apps without leaving your chats.");
        h2.setTextSize(13);
        h2.setTextColor(Color.parseColor("#555555"));
        h2.setPadding(0, UiKit.dp(this, 4), 0, UiKit.dp(this, 10));
        card.addView(h2);

        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        bookmarkBtn = new Button(this);
        bookmarkBtn.setContentDescription("tg-browser-bookmark-btn");
        bookmarkBtn.setAllCaps(false);
        bookmarkBtn.setTextColor(Color.WHITE);
        bookmarkBtn.setTextSize(12);
        bookmarkBtn.setBackground(UiKit.pill(Color.parseColor("#3390EC"), 14, this));
        bookmarkBtn.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 4), UiKit.dp(this, 12), UiKit.dp(this, 4));
        bookmarkBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setBrowserHistory(1);
                store.setBrowserBookmarks(1);
                refreshState();
            }
        });
        row.addView(bookmarkBtn);

        historyTv = new TextView(this);
        historyTv.setTextSize(12);
        historyTv.setTextColor(Color.parseColor("#6D757E"));
        historyTv.setPadding(UiKit.dp(this, 12), 0, 0, 0);
        row.addView(historyTv);
        card.addView(row);
        body.addView(card);

        storyVal = UiKit.valueRow(this, "Story Link & Weather", "Attach t.me/durov & 22°C widget to story", "Off",
                "tg-browser-story-widget", new View.OnClickListener() {
                    @Override public void onClick(View v) {
                        store.setStoryLinkOn(true);
                        refreshState();
                    }
                });
        body.addView((View) storyVal.getParent());
        body.addView(UiKit.divider(this, 16));

        permsVal = UiKit.valueRow(this, "Mini App Permissions", "Location & device sensors for bot1", "Ask",
                "tg-browser-bot-perms", new View.OnClickListener() {
                    @Override public void onClick(View v) {
                        store.setBotLocGranted(true);
                        refreshState();
                    }
                });
        body.addView((View) permsVal.getParent());
        root.addView(body);

        // Bottom Minimized Tab Bar
        tabBar = new LinearLayout(this);
        tabBar.setOrientation(LinearLayout.HORIZONTAL);
        tabBar.setBackgroundColor(Color.parseColor("#E7F2FA"));
        tabBar.setPadding(UiKit.dp(this, 16), UiKit.dp(this, 10), UiKit.dp(this, 16), UiKit.dp(this, 10));
        tabPillTv = new TextView(this);
        tabPillTv.setTextColor(Color.parseColor("#1C3D5A"));
        tabPillTv.setTextSize(13);
        tabPillTv.setTypeface(null, Typeface.BOLD);
        tabPillTv.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        tabBar.addView(tabPillTv);
        TextView dom = new TextView(this);
        dom.setText("telegram.org");
        dom.setTextColor(Color.parseColor("#517DA2"));
        dom.setTextSize(12);
        tabBar.addView(dom);
        root.addView(tabBar);

        setContentView(root);
        refreshState();
    }

    private void refreshState() {
        int bm = store.getBrowserBookmarks();
        bookmarkBtn.setText(bm > 0 ? bm + " bookmarked" : "Bookmark Page");
        historyTv.setText("History: " + store.getBrowserHistory());
        storyVal.setText(store.isStoryLinkOn() ? "t.me/durov · 22°C" : "Off");
        permsVal.setText(store.isBotLocGranted() ? "Granted" : "Ask");
        int tabs = store.getBrowserTabs();
        tabBar.setVisibility(tabs > 0 ? View.VISIBLE : View.GONE);
        tabPillTv.setText("🌐 " + tabs + " Minimized Tab · TG");
    }
}
