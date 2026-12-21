package org.telegram.messenger.ltb;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public class BusinessSuiteActivity extends Activity {
    private TelegramStateStore store;
    private TextView hoursVal;
    private TextView linksVal;
    private TextView repliesVal;
    private TextView botVal;
    private TextView bdayVal;
    private TextView tagsVal;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new TelegramStateStore(this);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F0F2F5"));
        root.addView(UiKit.actionBar(this, "Telegram Business", "tg-business-back"));

        ScrollView scroll = new ScrollView(this);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);

        LinearLayout hero = new LinearLayout(this);
        hero.setOrientation(LinearLayout.VERTICAL);
        hero.setBackgroundColor(Color.WHITE);
        hero.setPadding(UiKit.dp(this, 16), UiKit.dp(this, 16), UiKit.dp(this, 16), UiKit.dp(this, 16));
        TextView ht1 = new TextView(this);
        ht1.setText("Manage your business presence");
        ht1.setTextSize(16);
        ht1.setTypeface(null, Typeface.BOLD);
        ht1.setTextColor(Color.parseColor("#1A1A1A"));
        TextView ht2 = new TextView(this);
        ht2.setText("Set opening hours, quick replies, chatbots, and global hashtag discovery.");
        ht2.setTextSize(13);
        ht2.setTextColor(Color.parseColor("#6D757E"));
        hero.addView(ht1);
        hero.addView(ht2);
        LinearLayout.LayoutParams hlp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        hlp.bottomMargin = UiKit.dp(this, 10);
        hero.setLayoutParams(hlp);
        col.addView(hero);

        hoursVal = UiKit.valueRow(this, "Opening Hours", "America/New_York schedule", "Not set",
                "tg-biz-hours", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setBiz24x7(true); refreshState(); }
                });
        col.addView((View) hoursVal.getParent());
        col.addView(UiKit.divider(this, 16));

        linksVal = UiKit.valueRow(this, "Chat Links", "Shareable direct links to start a chat", "None",
                "tg-biz-links", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setBizLink(true); refreshState(); }
                });
        col.addView((View) linksVal.getParent());
        col.addView(UiKit.divider(this, 16));

        repliesVal = UiKit.valueRow(this, "Quick Replies", "Shortcuts for common answers", "None",
                "tg-biz-replies", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setBizReply(true); refreshState(); }
                });
        col.addView((View) repliesVal.getParent());
        col.addView(UiKit.divider(this, 16));

        botVal = UiKit.valueRow(this, "Chatbots", "Automate replies with a connected bot", "None",
                "tg-biz-bot", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setBizBot("@biz_bot"); refreshState(); }
                });
        col.addView((View) botVal.getParent());

        col.addView(UiKit.sectionHeader(this, "Profile & Discovery"));

        bdayVal = UiKit.valueRow(this, "Birthday", "Shown on your Telegram profile", "Not set",
                "tg-biz-birthday", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setBizBday("1998-05-12"); refreshState(); }
                });
        col.addView((View) bdayVal.getParent());
        col.addView(UiKit.divider(this, 16));

        tagsVal = UiKit.valueRow(this, "Search #news", "Browse public posts across channels", "Tap to search",
                "tg-biz-hashtags", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setBizTagsCount(2); refreshState(); }
                });
        col.addView((View) tagsVal.getParent());

        scroll.addView(col);
        root.addView(scroll);
        setContentView(root);
        refreshState();
    }

    private void refreshState() {
        hoursVal.setText(store.isBiz24x7() ? "Open 24/7" : "Not set");
        linksVal.setText(store.hasBizLink() ? "t.me/m/support" : "None");
        repliesVal.setText(store.hasBizReply() ? "/hello" : "None");
        String bot = store.getBizBot();
        botVal.setText(bot.isEmpty() ? "None" : bot);
        String bd = store.getBizBday();
        bdayVal.setText(bd.isEmpty() ? "Not set" : bd);
        int tc = store.getBizTagsCount();
        tagsVal.setText(tc > 0 ? tc + " posts" : "Tap to search");
    }
}
