package org.telegram.messenger.ltb;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public class StarsAndGiftsActivity extends Activity {
    private TelegramStateStore store;
    private TextView balanceTv;
    private TextView reactVal;
    private TextView boostVal;
    private TextView colorVal;
    private TextView giftSub;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new TelegramStateStore(this);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F0F2F5"));
        root.addView(UiKit.actionBar(this, "My Stars & Boosts", "tg-stars-back"));

        ScrollView scroll = new ScrollView(this);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);

        // Warm Gold Balance Card
        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setGravity(Gravity.CENTER_HORIZONTAL);
        card.setBackgroundColor(Color.parseColor("#FFF7E0"));
        card.setPadding(UiKit.dp(this, 18), UiKit.dp(this, 18), UiKit.dp(this, 18), UiKit.dp(this, 18));
        LinearLayout.LayoutParams clp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        clp.bottomMargin = UiKit.dp(this, 10);
        card.setLayoutParams(clp);

        TextView lbl = new TextView(this);
        lbl.setText("Your Balance");
        lbl.setTextSize(13);
        lbl.setTextColor(Color.parseColor("#8A6116"));
        card.addView(lbl);

        balanceTv = new TextView(this);
        balanceTv.setTextSize(30);
        balanceTv.setTypeface(null, Typeface.BOLD);
        balanceTv.setTextColor(Color.parseColor("#B87B00"));
        balanceTv.setPadding(0, UiKit.dp(this, 4), 0, UiKit.dp(this, 8));
        card.addView(balanceTv);

        Button topupBtn = new Button(this);
        topupBtn.setText("Top Up 200 Stars");
        topupBtn.setContentDescription("tg-stars-topup-btn");
        topupBtn.setAllCaps(false);
        topupBtn.setTextColor(Color.WHITE);
        topupBtn.setTextSize(13);
        topupBtn.setBackground(UiKit.pill(Color.parseColor("#E59E1A"), 16, this));
        topupBtn.setPadding(UiKit.dp(this, 16), UiKit.dp(this, 6), UiKit.dp(this, 16), UiKit.dp(this, 6));
        topupBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setStarsBalance(200);
                refreshState();
            }
        });
        card.addView(topupBtn);
        col.addView(card);

        reactVal = UiKit.valueRow(this, "Send Star Reaction", "Support Telegram News post with 50 Stars", "0 ★",
                "tg-stars-react-cell", new View.OnClickListener() {
                    @Override public void onClick(View v) {
                        if (store.getStarsBalance() >= 50) {
                            store.setStarsBalance(store.getStarsBalance() - 50);
                            store.setPostStars(store.getPostStars() + 50);
                            refreshState();
                        }
                    }
                });
        col.addView((View) reactVal.getParent());
        col.addView(UiKit.divider(this, 16));

        boostVal = UiKit.valueRow(this, "Boost Channel", "Unlock custom appearance for Telegram News", "Level 0",
                "tg-stars-boost-cell", new View.OnClickListener() {
                    @Override public void onClick(View v) {
                        store.setBoostLevel(1);
                        refreshState();
                    }
                });
        col.addView((View) boostVal.getParent());
        col.addView(UiKit.divider(this, 16));

        colorVal = UiKit.valueRow(this, "Channel Accent Color", "Customize channel header & reply tint", "Default",
                "tg-stars-color-cell", new View.OnClickListener() {
                    @Override public void onClick(View v) {
                        store.setChannelColor(3);
                        refreshState();
                    }
                });
        col.addView((View) colorVal.getParent());

        // Gift Card
        LinearLayout giftRow = new LinearLayout(this);
        giftRow.setOrientation(LinearLayout.HORIZONTAL);
        giftRow.setGravity(Gravity.CENTER_VERTICAL);
        giftRow.setBackgroundColor(Color.WHITE);
        giftRow.setPadding(UiKit.dp(this, 16), UiKit.dp(this, 14), UiKit.dp(this, 16), UiKit.dp(this, 14));
        LinearLayout.LayoutParams glp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        glp.topMargin = UiKit.dp(this, 10);
        giftRow.setLayoutParams(glp);

        TextView icon = new TextView(this);
        icon.setText("🎁");
        icon.setTextSize(26);
        giftRow.addView(icon);

        LinearLayout gCol = new LinearLayout(this);
        gCol.setOrientation(LinearLayout.VERTICAL);
        LinearLayout.LayoutParams gclp = new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f);
        gclp.leftMargin = UiKit.dp(this, 12);
        gCol.setLayoutParams(gclp);
        TextView gt = new TextView(this);
        gt.setText("Golden Star Gift");
        gt.setTextSize(15);
        gt.setTypeface(null, Typeface.BOLD);
        gt.setTextColor(Color.parseColor("#1A1A1A"));
        giftSub = new TextView(this);
        giftSub.setTextSize(12);
        giftSub.setTextColor(Color.parseColor("#6D757E"));
        gCol.addView(gt);
        gCol.addView(giftSub);
        giftRow.addView(gCol);

        Button giftBtn = new Button(this);
        giftBtn.setText("Send Gift");
        giftBtn.setContentDescription("tg-stars-gift-btn");
        giftBtn.setAllCaps(false);
        giftBtn.setTextColor(Color.WHITE);
        giftBtn.setTextSize(12);
        giftBtn.setBackground(UiKit.pill(Color.parseColor("#3390EC"), 14, this));
        giftBtn.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 4), UiKit.dp(this, 12), UiKit.dp(this, 4));
        giftBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setGiftsCount(1);
                refreshState();
            }
        });
        giftRow.addView(giftBtn);
        col.addView(giftRow);

        scroll.addView(col);
        root.addView(scroll);
        setContentView(root);
        refreshState();
    }

    private void refreshState() {
        balanceTv.setText("★ " + store.getStarsBalance());
        reactVal.setText(store.getPostStars() + " ★");
        boostVal.setText("Level " + store.getBoostLevel());
        int c = store.getChannelColor();
        colorVal.setText(c > 0 ? "Accent #" + c : "Default");
        int g = store.getGiftsCount();
        giftSub.setText(g > 0 ? g + " sent · 50 ★" : "Limited edition · 50 ★");
    }
}
