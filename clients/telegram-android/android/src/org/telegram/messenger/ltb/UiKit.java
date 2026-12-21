package org.telegram.messenger.ltb;

import android.app.Activity;
import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

public final class UiKit {
    private UiKit() {}

    public static int dp(Context ctx, int dp) {
        return Math.round(dp * ctx.getResources().getDisplayMetrics().density);
    }

    public static GradientDrawable pill(int color, int radiusDp, Context ctx) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(ctx, radiusDp));
        return d;
    }

    public static TextView circleAvatar(Context ctx, String initials, int bgColor, int sizeDp) {
        TextView tv = new TextView(ctx);
        tv.setText(initials);
        tv.setTextColor(Color.WHITE);
        tv.setTextSize(15);
        tv.setTypeface(null, Typeface.BOLD);
        tv.setGravity(Gravity.CENTER);
        tv.setBackground(pill(bgColor, sizeDp / 2, ctx));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(dp(ctx, sizeDp), dp(ctx, sizeDp));
        tv.setLayoutParams(lp);
        return tv;
    }

    public static LinearLayout actionBar(final Activity act, String title, String backDesc) {
        LinearLayout bar = new LinearLayout(act);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(Color.parseColor("#517DA2"));
        bar.setPadding(dp(act, 10), dp(act, 10), dp(act, 14), dp(act, 10));
        bar.setLayoutParams(new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(act, 56)));

        TextView back = new TextView(act);
        back.setText("←");
        back.setContentDescription(backDesc);
        back.setTextColor(Color.WHITE);
        back.setTextSize(22);
        back.setGravity(Gravity.CENTER);
        back.setLayoutParams(new LinearLayout.LayoutParams(dp(act, 36), dp(act, 36)));
        back.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { act.finish(); }
        });
        bar.addView(back);

        TextView tv = new TextView(act);
        tv.setText(title);
        tv.setTextColor(Color.WHITE);
        tv.setTextSize(20);
        tv.setTypeface(null, Typeface.BOLD);
        LinearLayout.LayoutParams tlp = new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f);
        tlp.leftMargin = dp(act, 10);
        tv.setLayoutParams(tlp);
        bar.addView(tv);
        return bar;
    }

    public static View divider(Context ctx, int leftMarginDp) {
        View v = new View(ctx);
        v.setBackgroundColor(Color.parseColor("#F0F2F5"));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, Math.max(1, dp(ctx, 1)));
        lp.leftMargin = dp(ctx, leftMarginDp);
        v.setLayoutParams(lp);
        return v;
    }

    public static TextView sectionHeader(Context ctx, String title) {
        TextView tv = new TextView(ctx);
        tv.setText(title);
        tv.setTextColor(Color.parseColor("#517DA2"));
        tv.setTextSize(13);
        tv.setTypeface(null, Typeface.BOLD);
        tv.setPadding(dp(ctx, 16), dp(ctx, 14), dp(ctx, 16), dp(ctx, 6));
        return tv;
    }

    public static TextView valueRow(Context ctx, String title, String subtitle, String rightValue, String contentDesc, View.OnClickListener listener) {
        LinearLayout row = new LinearLayout(ctx);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setBackgroundColor(Color.WHITE);
        row.setContentDescription(contentDesc);
        row.setPadding(dp(ctx, 16), dp(ctx, 12), dp(ctx, 16), dp(ctx, 12));
        row.setOnClickListener(listener);

        LinearLayout left = new LinearLayout(ctx);
        left.setOrientation(LinearLayout.VERTICAL);
        left.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));

        TextView t1 = new TextView(ctx);
        t1.setText(title);
        t1.setTextColor(Color.parseColor("#1A1A1A"));
        t1.setTextSize(15);
        left.addView(t1);

        TextView t2 = new TextView(ctx);
        t2.setText(subtitle);
        t2.setTextColor(Color.parseColor("#7A828A"));
        t2.setTextSize(12);
        left.addView(t2);

        TextView val = new TextView(ctx);
        val.setText(rightValue);
        val.setTextColor(Color.parseColor("#3390EC"));
        val.setTextSize(13);
        val.setTypeface(null, Typeface.BOLD);

        row.addView(left);
        row.addView(val);
        // Tag container by returning right TextView for live updates; attach row via val.getParent()
        val.setTag(row);
        return val;
    }
}
