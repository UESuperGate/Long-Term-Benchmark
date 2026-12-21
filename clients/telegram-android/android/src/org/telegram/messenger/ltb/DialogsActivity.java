package org.telegram.messenger.ltb;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public class DialogsActivity extends Activity {
    private TelegramStateStore store;
    private LinearLayout mainCol;
    private FrameLayout drawerOverlay;
    private TextView joinWorkBtn;
    private TextView workTab;
    private LinearLayout authBanner;
    private TextView archSub;
    private TextView archBadge;
    private TextView forumSub;
    private TextView forumBadge;
    private TextView savedSub;
    private TextView savedBadge;
    private TextView newsSub;
    private TextView newsBadge;
    private TextView browserSub;
    private TextView browserBadge;
    private TextView drawerPhone;
    private TextView drawerStarsTrail;
    private TextView drawerSavedTrail;
    private TextView drawerBrowserTrail;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new TelegramStateStore(this);

        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.parseColor("#F0F2F5"));

        mainCol = new LinearLayout(this);
        mainCol.setOrientation(LinearLayout.VERTICAL);
        mainCol.setLayoutParams(new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT));

        // Top ActionBar
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(Color.parseColor("#517DA2"));
        bar.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 10), UiKit.dp(this, 12), UiKit.dp(this, 10));
        bar.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, UiKit.dp(this, 56)));

        TextView menuBtn = new TextView(this);
        menuBtn.setText("☰");
        menuBtn.setContentDescription("tg-drawer-btn");
        menuBtn.setTextColor(Color.WHITE);
        menuBtn.setTextSize(22);
        menuBtn.setGravity(Gravity.CENTER);
        menuBtn.setLayoutParams(new LinearLayout.LayoutParams(UiKit.dp(this, 36), UiKit.dp(this, 36)));
        menuBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { drawerOverlay.setVisibility(View.VISIBLE); }
        });
        bar.addView(menuBtn);

        TextView title = new TextView(this);
        title.setText("Telegram");
        title.setTextColor(Color.WHITE);
        title.setTextSize(20);
        title.setTypeface(null, Typeface.BOLD);
        LinearLayout.LayoutParams tlp = new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f);
        tlp.leftMargin = UiKit.dp(this, 12);
        title.setLayoutParams(tlp);
        bar.addView(title);

        joinWorkBtn = new TextView(this);
        joinWorkBtn.setText("Join Work");
        joinWorkBtn.setContentDescription("tg-join-work-btn");
        joinWorkBtn.setTextColor(Color.WHITE);
        joinWorkBtn.setTextSize(13);
        joinWorkBtn.setTypeface(null, Typeface.BOLD);
        joinWorkBtn.setBackground(UiKit.pill(Color.parseColor("#3F6789"), 14, this));
        joinWorkBtn.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 5), UiKit.dp(this, 10), UiKit.dp(this, 5));
        joinWorkBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setWorkFolderJoined(true);
                refreshState();
            }
        });
        bar.addView(joinWorkBtn);
        mainCol.addView(bar);

        // Folder Tabs Strip
        LinearLayout tabs = new LinearLayout(this);
        tabs.setOrientation(LinearLayout.HORIZONTAL);
        tabs.setBackgroundColor(Color.parseColor("#517DA2"));
        tabs.setPadding(UiKit.dp(this, 18), UiKit.dp(this, 4), UiKit.dp(this, 18), UiKit.dp(this, 8));

        TextView allTab = new TextView(this);
        allTab.setText("All Chats");
        allTab.setTextColor(Color.WHITE);
        allTab.setTextSize(14);
        allTab.setTypeface(null, Typeface.BOLD);
        tabs.addView(allTab);

        workTab = new TextView(this);
        workTab.setText("Work");
        workTab.setContentDescription("tg-tab-work");
        workTab.setTextColor(Color.parseColor("#CBE0F2"));
        workTab.setTextSize(14);
        workTab.setTypeface(null, Typeface.BOLD);
        LinearLayout.LayoutParams wlp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        wlp.leftMargin = UiKit.dp(this, 18);
        workTab.setLayoutParams(wlp);
        tabs.addView(workTab);
        mainCol.addView(tabs);

        // Unconfirmed Login Alert Banner
        authBanner = new LinearLayout(this);
        authBanner.setOrientation(LinearLayout.HORIZONTAL);
        authBanner.setGravity(Gravity.CENTER_VERTICAL);
        authBanner.setBackgroundColor(Color.parseColor("#E7F2FA"));
        authBanner.setPadding(UiKit.dp(this, 14), UiKit.dp(this, 10), UiKit.dp(this, 14), UiKit.dp(this, 10));

        LinearLayout authTextCol = new LinearLayout(this);
        authTextCol.setOrientation(LinearLayout.VERTICAL);
        authTextCol.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        TextView at1 = new TextView(this);
        at1.setText("New login · Pixel 8, Berlin");
        at1.setTextColor(Color.parseColor("#1C3D5A"));
        at1.setTextSize(13);
        at1.setTypeface(null, Typeface.BOLD);
        TextView at2 = new TextView(this);
        at2.setText("Confirm if this was your device");
        at2.setTextColor(Color.parseColor("#4D6B84"));
        at2.setTextSize(12);
        authTextCol.addView(at1);
        authTextCol.addView(at2);
        authBanner.addView(authTextCol);

        Button confirmAuthBtn = new Button(this);
        confirmAuthBtn.setText("Yes, it's me");
        confirmAuthBtn.setContentDescription("tg-confirm-auth-btn");
        confirmAuthBtn.setAllCaps(false);
        confirmAuthBtn.setTextColor(Color.WHITE);
        confirmAuthBtn.setTextSize(12);
        confirmAuthBtn.setBackground(UiKit.pill(Color.parseColor("#3390EC"), 14, this));
        confirmAuthBtn.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 4), UiKit.dp(this, 12), UiKit.dp(this, 4));
        confirmAuthBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setAuthConfirmed(true);
                refreshState();
            }
        });
        authBanner.addView(confirmAuthBtn);
        mainCol.addView(authBanner);

        // Stories Strip
        LinearLayout stories = new LinearLayout(this);
        stories.setOrientation(LinearLayout.HORIZONTAL);
        stories.setBackgroundColor(Color.WHITE);
        stories.setPadding(UiKit.dp(this, 14), UiKit.dp(this, 10), UiKit.dp(this, 14), UiKit.dp(this, 10));
        stories.addView(storyItem("+", "My Story", "#5CA8E6"));
        stories.addView(storyItem("TG", "Telegram", "#3390EC"));
        stories.addView(storyItem("DS", "Design", "#7B68EE"));
        mainCol.addView(stories);
        mainCol.addView(UiKit.divider(this, 0));

        // Dialogs List
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(Color.WHITE);
        scroll.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));
        LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);

        TextView[] archOut = new TextView[2];
        list.addView(dialogRow("AR", "#8E99A4", "Archived Chats", "", archOut, new View.OnClickListener() {
            @Override public void onClick(View v) { startActivity(new Intent(DialogsActivity.this, SettingsActivity.class)); }
        }));
        archSub = archOut[0];
        archBadge = archOut[1];
        list.addView(UiKit.divider(this, 74));

        TextView[] forumOut = new TextView[2];
        list.addView(dialogRow("TD", "#4D96FF", "Telegram Dev Forum", "10:04", forumOut, new View.OnClickListener() {
            @Override public void onClick(View v) { startActivity(new Intent(DialogsActivity.this, ChatActivity.class)); }
        }));
        forumSub = forumOut[0];
        forumBadge = forumOut[1];
        list.addView(UiKit.divider(this, 74));

        TextView[] savedOut = new TextView[2];
        list.addView(dialogRow("SM", "#3390EC", "Saved Messages", "09:42", savedOut, new View.OnClickListener() {
            @Override public void onClick(View v) { startActivity(new Intent(DialogsActivity.this, ChatActivity.class)); }
        }));
        savedSub = savedOut[0];
        savedBadge = savedOut[1];
        list.addView(UiKit.divider(this, 74));

        TextView[] newsOut = new TextView[2];
        list.addView(dialogRow("TN", "#E67E22", "Telegram News", "09:15", newsOut, new View.OnClickListener() {
            @Override public void onClick(View v) { startActivity(new Intent(DialogsActivity.this, StarsAndGiftsActivity.class)); }
        }));
        newsSub = newsOut[0];
        newsBadge = newsOut[1];
        list.addView(UiKit.divider(this, 74));

        TextView[] browserOut = new TextView[2];
        list.addView(dialogRow("TB", "#27AE60", "Telegram Browser & Bots", "Yesterday", browserOut, new View.OnClickListener() {
            @Override public void onClick(View v) { startActivity(new Intent(DialogsActivity.this, InAppBrowserActivity.class)); }
        }));
        browserSub = browserOut[0];
        browserBadge = browserOut[1];

        scroll.addView(list);
        mainCol.addView(scroll);
        root.addView(mainCol);

        // FAB
        TextView fab = new TextView(this);
        fab.setText("✎");
        fab.setTextColor(Color.WHITE);
        fab.setTextSize(22);
        fab.setGravity(Gravity.CENTER);
        fab.setBackground(UiKit.pill(Color.parseColor("#3390EC"), 27, this));
        FrameLayout.LayoutParams flp = new FrameLayout.LayoutParams(UiKit.dp(this, 54), UiKit.dp(this, 54), Gravity.BOTTOM | Gravity.END);
        flp.setMargins(0, 0, UiKit.dp(this, 16), UiKit.dp(this, 20));
        fab.setLayoutParams(flp);
        fab.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { startActivity(new Intent(DialogsActivity.this, ChatActivity.class)); }
        });
        root.addView(fab);

        // Navigation Drawer Overlay
        drawerOverlay = new FrameLayout(this);
        drawerOverlay.setVisibility(View.GONE);
        LinearLayout drawerRow = new LinearLayout(this);
        drawerRow.setOrientation(LinearLayout.HORIZONTAL);
        drawerRow.setLayoutParams(new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT));

        LinearLayout drawerPanel = new LinearLayout(this);
        drawerPanel.setOrientation(LinearLayout.VERTICAL);
        drawerPanel.setBackgroundColor(Color.WHITE);
        drawerPanel.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.MATCH_PARENT, 0.78f));

        LinearLayout drawerHeader = new LinearLayout(this);
        drawerHeader.setOrientation(LinearLayout.VERTICAL);
        drawerHeader.setBackgroundColor(Color.parseColor("#5A8FBB"));
        drawerHeader.setPadding(UiKit.dp(this, 18), UiKit.dp(this, 28), UiKit.dp(this, 18), UiKit.dp(this, 18));
        drawerHeader.addView(UiKit.circleAvatar(this, "AL", Color.parseColor("#3B6D96"), 56));
        TextView dn = new TextView(this);
        dn.setText("Alexey");
        dn.setTextColor(Color.WHITE);
        dn.setTextSize(16);
        dn.setTypeface(null, Typeface.BOLD);
        dn.setPadding(0, UiKit.dp(this, 8), 0, UiKit.dp(this, 2));
        drawerHeader.addView(dn);
        drawerPhone = new TextView(this);
        drawerPhone.setTextColor(Color.parseColor("#D4E7F7"));
        drawerPhone.setTextSize(12);
        drawerHeader.addView(drawerPhone);
        drawerPanel.addView(drawerHeader);

        drawerSavedTrail = drawerItem(drawerPanel, "🔖", "Saved Messages", "tg-drawer-saved", new View.OnClickListener() {
            @Override public void onClick(View v) { openFromDrawer(ChatActivity.class); }
        });
        drawerStarsTrail = drawerItem(drawerPanel, "★", "My Stars", "tg-drawer-stars", new View.OnClickListener() {
            @Override public void onClick(View v) { openFromDrawer(StarsAndGiftsActivity.class); }
        });
        drawerItem(drawerPanel, "💼", "Telegram Business", "tg-drawer-business", new View.OnClickListener() {
            @Override public void onClick(View v) { openFromDrawer(BusinessSuiteActivity.class); }
        });
        drawerBrowserTrail = drawerItem(drawerPanel, "🌐", "In-App Browser", "tg-drawer-browser", new View.OnClickListener() {
            @Override public void onClick(View v) { openFromDrawer(InAppBrowserActivity.class); }
        });
        drawerPanel.addView(UiKit.divider(this, 0));
        drawerItem(drawerPanel, "⚙", "Settings", "tg-drawer-settings", new View.OnClickListener() {
            @Override public void onClick(View v) { openFromDrawer(SettingsActivity.class); }
        });

        TextView spacer = new TextView(this);
        spacer.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));
        drawerPanel.addView(spacer);

        TextView footer = new TextView(this);
        footer.setText("Telegram for Android v11.4.2");
        footer.setTextColor(Color.parseColor("#7A828A"));
        footer.setTextSize(11);
        footer.setPadding(UiKit.dp(this, 18), UiKit.dp(this, 10), UiKit.dp(this, 14), UiKit.dp(this, 14));
        drawerPanel.addView(footer);

        View scrim = new View(this);
        scrim.setContentDescription("tg-drawer-scrim");
        scrim.setBackgroundColor(Color.parseColor("#66000000"));
        scrim.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.MATCH_PARENT, 0.22f));
        scrim.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { drawerOverlay.setVisibility(View.GONE); }
        });

        drawerRow.addView(drawerPanel);
        drawerRow.addView(scrim);
        drawerOverlay.addView(drawerRow);
        root.addView(drawerOverlay);

        setContentView(root);
        refreshState();
    }

    private void openFromDrawer(Class<?> cls) {
        drawerOverlay.setVisibility(View.GONE);
        startActivity(new Intent(this, cls));
    }

    @Override
    protected void onResume() {
        super.onResume();
        refreshState();
    }

    @Override
    public void onBackPressed() {
        if (drawerOverlay.getVisibility() == View.VISIBLE) {
            drawerOverlay.setVisibility(View.GONE);
            return;
        }
        super.onBackPressed();
    }

    private LinearLayout storyItem(String initials, String label, String colorHex) {
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        col.setGravity(Gravity.CENTER_HORIZONTAL);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(UiKit.dp(this, 64), LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.rightMargin = UiKit.dp(this, 8);
        col.setLayoutParams(lp);
        col.addView(UiKit.circleAvatar(this, initials, Color.parseColor(colorHex), 44));
        TextView tv = new TextView(this);
        tv.setText(label);
        tv.setTextSize(11);
        tv.setTextColor(Color.parseColor("#333333"));
        tv.setPadding(0, UiKit.dp(this, 4), 0, 0);
        col.addView(tv);
        return col;
    }

    private LinearLayout dialogRow(String initials, String colorHex, String title, String timeStr, TextView[] out, View.OnClickListener onClick) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(UiKit.dp(this, 14), UiKit.dp(this, 10), UiKit.dp(this, 14), UiKit.dp(this, 10));
        row.setOnClickListener(onClick);
        row.addView(UiKit.circleAvatar(this, initials, Color.parseColor(colorHex), 48));

        LinearLayout mid = new LinearLayout(this);
        mid.setOrientation(LinearLayout.VERTICAL);
        LinearLayout.LayoutParams mlp = new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f);
        mlp.leftMargin = UiKit.dp(this, 12);
        mid.setLayoutParams(mlp);

        LinearLayout top = new LinearLayout(this);
        top.setOrientation(LinearLayout.HORIZONTAL);
        TextView t = new TextView(this);
        t.setText(title);
        t.setTextColor(Color.parseColor("#1A1A1A"));
        t.setTextSize(16);
        t.setTypeface(null, Typeface.BOLD);
        t.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        TextView tm = new TextView(this);
        tm.setText(timeStr);
        tm.setTextColor(Color.parseColor("#8E959E"));
        tm.setTextSize(12);
        top.addView(t);
        top.addView(tm);
        mid.addView(top);

        LinearLayout bot = new LinearLayout(this);
        bot.setOrientation(LinearLayout.HORIZONTAL);
        bot.setPadding(0, UiKit.dp(this, 3), 0, 0);
        TextView sub = new TextView(this);
        sub.setTextColor(Color.parseColor("#6D757E"));
        sub.setTextSize(14);
        sub.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        TextView badge = new TextView(this);
        badge.setTextColor(Color.WHITE);
        badge.setTextSize(11);
        badge.setBackground(UiKit.pill(Color.parseColor("#517DA2"), 10, this));
        badge.setPadding(UiKit.dp(this, 7), UiKit.dp(this, 2), UiKit.dp(this, 7), UiKit.dp(this, 2));
        bot.addView(sub);
        bot.addView(badge);
        mid.addView(bot);

        row.addView(mid);
        out[0] = sub;
        out[1] = badge;
        return row;
    }

    private TextView drawerItem(LinearLayout parent, String icon, String label, String desc, View.OnClickListener onClick) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setContentDescription(desc);
        row.setPadding(UiKit.dp(this, 18), UiKit.dp(this, 12), UiKit.dp(this, 16), UiKit.dp(this, 12));
        row.setOnClickListener(onClick);

        TextView ic = new TextView(this);
        ic.setText(icon);
        ic.setTextSize(16);
        ic.setTextColor(Color.parseColor("#6D757E"));
        ic.setLayoutParams(new LinearLayout.LayoutParams(UiKit.dp(this, 28), LinearLayout.LayoutParams.WRAP_CONTENT));
        row.addView(ic);

        TextView lb = new TextView(this);
        lb.setText(label);
        lb.setTextSize(15);
        lb.setTypeface(null, Typeface.BOLD);
        lb.setTextColor(Color.parseColor("#222222"));
        lb.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(lb);

        TextView trail = new TextView(this);
        trail.setTextSize(12);
        trail.setTextColor(Color.parseColor("#517DA2"));
        trail.setTypeface(null, Typeface.BOLD);
        row.addView(trail);

        parent.addView(row);
        return trail;
    }

    private void refreshState() {
        boolean joined = store.isWorkFolderJoined();
        joinWorkBtn.setVisibility(joined ? View.GONE : View.VISIBLE);
        workTab.setVisibility(joined ? View.VISIBLE : View.GONE);
        authBanner.setVisibility(store.isAuthConfirmed() ? View.GONE : View.VISIBLE);

        boolean autoArch = store.isAutoArchive();
        archSub.setText(autoArch ? "Auto-archive non-contacts enabled" : "Tap Settings to manage archive rules");
        archBadge.setVisibility(autoArch ? View.VISIBLE : View.GONE);
        archBadge.setText("Auto");

        int topics = store.getTopicsCount();
        forumSub.setText(topics > 0 ? "Release Notes · " + topics + " topic(s)" : "General · Hola equipo");
        forumBadge.setText(topics > 0 ? String.valueOf(topics) : "2");

        int saved = store.getSavedWorkCount();
        savedSub.setText(saved > 0 ? "#work (" + saved + ") · Cloud notes" : "Forward messages here to save");
        savedBadge.setVisibility(saved > 0 ? View.VISIBLE : View.GONE);
        savedBadge.setText("#work");

        int boost = store.getBoostLevel();
        int pStars = store.getPostStars();
        newsSub.setText("Boost Level " + boost + " · " + pStars + " ★ reactions");
        newsBadge.setVisibility(boost > 0 ? View.VISIBLE : View.GONE);
        newsBadge.setText("Lv." + boost);

        int tabs = store.getBrowserTabs();
        browserSub.setText(tabs > 0 ? tabs + " minimized tab(s)" : "Open in-app links & mini apps");
        browserBadge.setVisibility(tabs > 0 ? View.VISIBLE : View.GONE);
        browserBadge.setText(String.valueOf(tabs));

        String bday = store.getBizBday();
        drawerPhone.setText(bday.isEmpty() ? "+1 555-014-8920" : "+1 555-014-8920 · " + bday);
        drawerSavedTrail.setText(saved > 0 ? String.valueOf(saved) : "");
        drawerStarsTrail.setText(String.valueOf(store.getStarsBalance()));
        drawerBrowserTrail.setText(tabs > 0 ? String.valueOf(tabs) : "");
    }
}
