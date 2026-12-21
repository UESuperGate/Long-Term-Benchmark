package org.telegram.messenger.ltb;

import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.CompoundButton;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Switch;
import android.widget.TextView;

public class SettingsActivity extends Activity {
    private TelegramStateStore store;
    private TextView cacheVal;
    private TextView galSub;
    private Switch galSwitch;
    private TextView autoDelVal;
    private TextView archSub;
    private Switch archSwitch;
    private TextView liteSub;
    private Switch liteSwitch;
    private TextView wpVal;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new TelegramStateStore(this);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F0F2F5"));
        root.addView(UiKit.actionBar(this, "Settings", "tg-settings-back"));

        ScrollView scroll = new ScrollView(this);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);

        col.addView(UiKit.sectionHeader(this, "Data and Storage"));
        cacheVal = UiKit.valueRow(this, "Cache Exception", "Keep media for chat c1 before cleanup", "Default",
                "tg-set-cache-exc", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setCacheExcDays(30); refreshState(); }
                });
        col.addView((View) cacheVal.getParent());
        col.addView(UiKit.divider(this, 16));

        Switch[] galOut = new Switch[1];
        galSub = switchRow(col, "Save to Gallery", "tg-set-gallery-exc", galOut, new Runnable() {
            @Override public void run() { store.setGalleryExc(!store.isGalleryExc()); refreshState(); }
        });
        galSwitch = galOut[0];

        col.addView(UiKit.sectionHeader(this, "Privacy and Security"));
        autoDelVal = UiKit.valueRow(this, "Auto-Delete Messages", "Automatically delete new messages globally", "Off",
                "tg-set-autodel", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setAutoDeleteDays(7); refreshState(); }
                });
        col.addView((View) autoDelVal.getParent());
        col.addView(UiKit.divider(this, 16));

        Switch[] archOut = new Switch[1];
        archSub = switchRow(col, "Archive Non-Contacts", "tg-set-auto-archive", archOut, new Runnable() {
            @Override public void run() { store.setAutoArchive(!store.isAutoArchive()); refreshState(); }
        });
        archSwitch = archOut[0];

        col.addView(UiKit.sectionHeader(this, "Power Saving & Appearance"));
        Switch[] liteOut = new Switch[1];
        liteSub = switchRow(col, "Lite Mode", "tg-set-lite-mode", liteOut, new Runnable() {
            @Override public void run() { store.setLiteMode(!store.isLiteMode()); refreshState(); }
        });
        liteSwitch = liteOut[0];
        col.addView(UiKit.divider(this, 16));

        wpVal = UiKit.valueRow(this, "Chat Wallpaper", "Custom background theme for chats", "Classic",
                "tg-set-wallpaper", new View.OnClickListener() {
                    @Override public void onClick(View v) { store.setChatWallpaper("wp_sunset"); refreshState(); }
                });
        col.addView((View) wpVal.getParent());

        scroll.addView(col);
        root.addView(scroll);
        setContentView(root);
        refreshState();
    }

    private TextView switchRow(LinearLayout parent, String title, String desc, Switch[] outSw, final Runnable onToggle) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setBackgroundColor(Color.WHITE);
        row.setContentDescription(desc);
        row.setPadding(UiKit.dp(this, 16), UiKit.dp(this, 10), UiKit.dp(this, 16), UiKit.dp(this, 10));
        row.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { onToggle.run(); }
        });

        LinearLayout left = new LinearLayout(this);
        left.setOrientation(LinearLayout.VERTICAL);
        left.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        TextView t1 = new TextView(this);
        t1.setText(title);
        t1.setTextColor(Color.parseColor("#1A1A1A"));
        t1.setTextSize(15);
        left.addView(t1);
        TextView sub = new TextView(this);
        sub.setTextColor(Color.parseColor("#7A828A"));
        sub.setTextSize(12);
        left.addView(sub);
        row.addView(left);

        Switch sw = new Switch(this);
        sw.setFocusable(false);
        sw.setClickable(false);
        row.addView(sw);
        parent.addView(row);
        outSw[0] = sw;
        return sub;
    }

    private void refreshState() {
        int ce = store.getCacheExcDays();
        cacheVal.setText(ce > 0 ? ce + " days" : "Default");

        boolean ge = store.isGalleryExc();
        galSub.setText(ge ? "Exceptions: On (group g1)" : "Exceptions: Off");
        galSwitch.setChecked(ge);

        int ad = store.getAutoDeleteDays();
        autoDelVal.setText(ad > 0 ? ad + " days" : "Off");

        boolean aa = store.isAutoArchive();
        archSub.setText(aa ? "Auto-archive: On" : "Auto-archive: Off");
        archSwitch.setChecked(aa);

        boolean lm = store.isLiteMode();
        liteSub.setText(lm ? "Power saving: On" : "Power saving: Off");
        liteSwitch.setChecked(lm);

        wpVal.setText("wp_sunset".equals(store.getChatWallpaper()) ? "Sunset" : "Classic");
    }
}
