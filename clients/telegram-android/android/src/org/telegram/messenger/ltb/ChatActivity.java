package org.telegram.messenger.ltb;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public class ChatActivity extends Activity {
    private TelegramStateStore store;
    private TextView subtitleView;
    private TextView releaseNotesChip;
    private TextView translateHint;
    private TextView translateBtn;
    private TextView stealthBtn;
    private TextView reportBtn;
    private TextView elenaMsg;
    private TextView saveWorkBtn;
    private TextView videoQualityBtn;
    private ScrollView chatScroll;
    private LinearLayout bubbleCol;
    private EditText composerInput;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new TelegramStateStore(this);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);

        // ActionBar
        LinearLayout bar = UiKit.actionBar(this, "Telegram Dev Forum", "tg-chat-back");
        TextView addTopicBtn = new TextView(this);
        addTopicBtn.setText("+ Topic");
        addTopicBtn.setContentDescription("tg-create-topic-btn");
        addTopicBtn.setTextColor(Color.WHITE);
        addTopicBtn.setTextSize(12);
        addTopicBtn.setTypeface(null, Typeface.BOLD);
        addTopicBtn.setBackground(UiKit.pill(Color.parseColor("#3F6789"), 14, this));
        addTopicBtn.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 6), UiKit.dp(this, 10), UiKit.dp(this, 6));
        addTopicBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.createReleaseNotesTopic();
                refreshState();
            }
        });
        bar.addView(addTopicBtn);
        root.addView(bar);

        // Topic Chip Strip
        LinearLayout chips = new LinearLayout(this);
        chips.setOrientation(LinearLayout.HORIZONTAL);
        chips.setBackgroundColor(Color.WHITE);
        chips.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 6), UiKit.dp(this, 12), UiKit.dp(this, 6));

        TextView genChip = new TextView(this);
        genChip.setText("# General");
        genChip.setTextColor(Color.WHITE);
        genChip.setTextSize(12);
        genChip.setBackground(UiKit.pill(Color.parseColor("#517DA2"), 12, this));
        genChip.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 4), UiKit.dp(this, 10), UiKit.dp(this, 4));
        chips.addView(genChip);

        releaseNotesChip = new TextView(this);
        releaseNotesChip.setText("# Release Notes");
        releaseNotesChip.setContentDescription("tg-topic-release-notes");
        releaseNotesChip.setTextColor(Color.parseColor("#1C3D5A"));
        releaseNotesChip.setTextSize(12);
        releaseNotesChip.setBackground(UiKit.pill(Color.parseColor("#DDF0FF"), 12, this));
        releaseNotesChip.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 4), UiKit.dp(this, 10), UiKit.dp(this, 4));
        LinearLayout.LayoutParams rlp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        rlp.leftMargin = UiKit.dp(this, 8);
        releaseNotesChip.setLayoutParams(rlp);
        chips.addView(releaseNotesChip);
        root.addView(chips);

        // Translate Bar
        LinearLayout transBar = new LinearLayout(this);
        transBar.setOrientation(LinearLayout.HORIZONTAL);
        transBar.setBackgroundColor(Color.parseColor("#F7FAFC"));
        transBar.setPadding(UiKit.dp(this, 14), UiKit.dp(this, 7), UiKit.dp(this, 14), UiKit.dp(this, 7));

        translateHint = new TextView(this);
        translateHint.setTextSize(12);
        translateHint.setTextColor(Color.parseColor("#3B6D96"));
        translateHint.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        transBar.addView(translateHint);

        translateBtn = new TextView(this);
        translateBtn.setContentDescription("tg-translate-btn");
        translateBtn.setTextSize(12);
        translateBtn.setTypeface(null, Typeface.BOLD);
        translateBtn.setTextColor(Color.parseColor("#3390EC"));
        translateBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setChatTranslated(true);
                refreshState();
            }
        });
        transBar.addView(translateBtn);
        root.addView(transBar);

        // Chat Wallpaper & Bubbles
        chatScroll = new ScrollView(this);
        chatScroll.setLayoutParams(new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));
        bubbleCol = new LinearLayout(this);
        bubbleCol.setOrientation(LinearLayout.VERTICAL);
        bubbleCol.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 12), UiKit.dp(this, 12), UiKit.dp(this, 12));

        // Stealth & Report row
        LinearLayout modRow = new LinearLayout(this);
        modRow.setOrientation(LinearLayout.HORIZONTAL);
        stealthBtn = new TextView(this);
        stealthBtn.setContentDescription("tg-stealth-btn");
        stealthBtn.setTextSize(11);
        stealthBtn.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 5), UiKit.dp(this, 10), UiKit.dp(this, 5));
        stealthBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setStealthOn(true);
                refreshState();
            }
        });
        modRow.addView(stealthBtn);

        reportBtn = new TextView(this);
        reportBtn.setContentDescription("tg-report-btn");
        reportBtn.setTextSize(11);
        reportBtn.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 5), UiKit.dp(this, 10), UiKit.dp(this, 5));
        LinearLayout.LayoutParams repLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        repLp.leftMargin = UiKit.dp(this, 8);
        reportBtn.setLayoutParams(repLp);
        reportBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.addReport();
                refreshState();
            }
        });
        modRow.addView(reportBtn);
        bubbleCol.addView(modRow);

        // Incoming Bubble (Elena)
        LinearLayout inBubble = new LinearLayout(this);
        inBubble.setOrientation(LinearLayout.VERTICAL);
        inBubble.setBackground(UiKit.pill(Color.WHITE, 12, this));
        inBubble.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 10), UiKit.dp(this, 12), UiKit.dp(this, 10));
        LinearLayout.LayoutParams inLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        inLp.topMargin = UiKit.dp(this, 10);
        inBubble.setLayoutParams(inLp);

        TextView sender = new TextView(this);
        sender.setText("Elena");
        sender.setTextSize(12);
        sender.setTypeface(null, Typeface.BOLD);
        sender.setTextColor(Color.parseColor("#3390EC"));
        inBubble.addView(sender);

        elenaMsg = new TextView(this);
        elenaMsg.setTextSize(15);
        elenaMsg.setTextColor(Color.parseColor("#1A1A1A"));
        elenaMsg.setPadding(0, UiKit.dp(this, 4), 0, UiKit.dp(this, 4));
        inBubble.addView(elenaMsg);

        LinearLayout meta = new LinearLayout(this);
        meta.setOrientation(LinearLayout.HORIZONTAL);
        TextView ts1 = new TextView(this);
        ts1.setText("10:02  ");
        ts1.setTextSize(11);
        ts1.setTextColor(Color.parseColor("#8E959E"));
        meta.addView(ts1);
        saveWorkBtn = new TextView(this);
        saveWorkBtn.setContentDescription("tg-save-work-btn");
        saveWorkBtn.setTextSize(11);
        saveWorkBtn.setTypeface(null, Typeface.BOLD);
        saveWorkBtn.setTextColor(Color.parseColor("#3390EC"));
        saveWorkBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.addSavedWork();
                refreshState();
            }
        });
        meta.addView(saveWorkBtn);
        inBubble.addView(meta);
        bubbleCol.addView(inBubble);

        // Outgoing Code Highlight Bubble
        LinearLayout codeBubble = new LinearLayout(this);
        codeBubble.setOrientation(LinearLayout.VERTICAL);
        codeBubble.setBackground(UiKit.pill(Color.parseColor("#EFFDDE"), 12, this));
        codeBubble.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 10), UiKit.dp(this, 10), UiKit.dp(this, 10));
        LinearLayout.LayoutParams codeLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        codeLp.gravity = Gravity.END;
        codeLp.topMargin = UiKit.dp(this, 10);
        codeBubble.setLayoutParams(codeLp);

        TextView codeTv = new TextView(this);
        codeTv.setText("[ts]const ok = true;");
        codeTv.setTextSize(13);
        codeTv.setTextColor(Color.parseColor("#1C3D5A"));
        codeTv.setBackground(UiKit.pill(Color.parseColor("#DCEFD0"), 8, this));
        codeTv.setPadding(UiKit.dp(this, 8), UiKit.dp(this, 8), UiKit.dp(this, 8), UiKit.dp(this, 8));
        codeBubble.addView(codeTv);

        TextView ts2 = new TextView(this);
        ts2.setText("10:03 ✓✓");
        ts2.setTextSize(11);
        ts2.setTextColor(Color.parseColor("#5B8A55"));
        ts2.setGravity(Gravity.END);
        codeBubble.addView(ts2);
        bubbleCol.addView(codeBubble);

        // Video Bubble
        LinearLayout vidBubble = new LinearLayout(this);
        vidBubble.setOrientation(LinearLayout.VERTICAL);
        vidBubble.setBackground(UiKit.pill(Color.WHITE, 12, this));
        vidBubble.setPadding(UiKit.dp(this, 12), UiKit.dp(this, 10), UiKit.dp(this, 12), UiKit.dp(this, 10));
        LinearLayout.LayoutParams vidLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        vidLp.topMargin = UiKit.dp(this, 10);
        vidBubble.setLayoutParams(vidLp);

        TextView vidTitle = new TextView(this);
        vidTitle.setText("Release Demo.mp4");
        vidTitle.setTextSize(14);
        vidTitle.setTypeface(null, Typeface.BOLD);
        vidTitle.setTextColor(Color.parseColor("#1A1A1A"));
        vidBubble.addView(vidTitle);

        LinearLayout vidRow = new LinearLayout(this);
        vidRow.setOrientation(LinearLayout.HORIZONTAL);
        vidRow.setPadding(0, UiKit.dp(this, 6), 0, 0);
        TextView play = new TextView(this);
        play.setText("▶ 0:24");
        play.setTextSize(12);
        play.setTextColor(Color.WHITE);
        play.setBackground(UiKit.pill(Color.parseColor("#3390EC"), 10, this));
        play.setPadding(UiKit.dp(this, 8), UiKit.dp(this, 3), UiKit.dp(this, 8), UiKit.dp(this, 3));
        vidRow.addView(play);

        videoQualityBtn = new TextView(this);
        videoQualityBtn.setContentDescription("tg-video-quality-btn");
        videoQualityBtn.setTextSize(12);
        videoQualityBtn.setTypeface(null, Typeface.BOLD);
        videoQualityBtn.setTextColor(Color.parseColor("#3B6D96"));
        videoQualityBtn.setBackground(UiKit.pill(Color.parseColor("#E7F2FA"), 10, this));
        videoQualityBtn.setPadding(UiKit.dp(this, 8), UiKit.dp(this, 3), UiKit.dp(this, 8), UiKit.dp(this, 3));
        LinearLayout.LayoutParams qLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        qLp.leftMargin = UiKit.dp(this, 8);
        videoQualityBtn.setLayoutParams(qLp);
        videoQualityBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                store.setVideoQuality("720p");
                refreshState();
            }
        });
        vidRow.addView(videoQualityBtn);
        vidBubble.addView(vidRow);
        bubbleCol.addView(vidBubble);

        chatScroll.addView(bubbleCol);
        root.addView(chatScroll);

        // Composer Bar
        LinearLayout composer = new LinearLayout(this);
        composer.setOrientation(LinearLayout.HORIZONTAL);
        composer.setGravity(Gravity.CENTER_VERTICAL);
        composer.setBackgroundColor(Color.WHITE);
        composer.setPadding(UiKit.dp(this, 10), UiKit.dp(this, 8), UiKit.dp(this, 10), UiKit.dp(this, 8));

        composerInput = new EditText(this);
        composerInput.setHint("Message");
        composerInput.setBackground(UiKit.pill(Color.parseColor("#F4F6F8"), 20, this));
        composerInput.setPadding(UiKit.dp(this, 14), UiKit.dp(this, 8), UiKit.dp(this, 14), UiKit.dp(this, 8));
        composerInput.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        composer.addView(composerInput);

        Button sendBtn = new Button(this);
        sendBtn.setText("Send");
        sendBtn.setAllCaps(false);
        sendBtn.setTextColor(Color.WHITE);
        sendBtn.setBackground(UiKit.pill(Color.parseColor("#3390EC"), 18, this));
        LinearLayout.LayoutParams sLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, UiKit.dp(this, 36));
        sLp.leftMargin = UiKit.dp(this, 8);
        sendBtn.setLayoutParams(sLp);
        sendBtn.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                String txt = composerInput.getText().toString().trim();
                if (!txt.isEmpty()) {
                    TextView msg = new TextView(ChatActivity.this);
                    msg.setText(txt);
                    msg.setTextColor(Color.parseColor("#1A1A1A"));
                    msg.setBackground(UiKit.pill(Color.parseColor("#EFFDDE"), 12, ChatActivity.this));
                    msg.setPadding(UiKit.dp(ChatActivity.this, 10), UiKit.dp(ChatActivity.this, 8),
                            UiKit.dp(ChatActivity.this, 10), UiKit.dp(ChatActivity.this, 8));
                    LinearLayout.LayoutParams ml = new LinearLayout.LayoutParams(
                            LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
                    ml.gravity = Gravity.END;
                    ml.topMargin = UiKit.dp(ChatActivity.this, 8);
                    msg.setLayoutParams(ml);
                    bubbleCol.addView(msg);
                    composerInput.setText("");
                }
            }
        });
        composer.addView(sendBtn);
        root.addView(composer);

        setContentView(root);
        refreshState();
    }

    private void refreshState() {
        int topics = store.getTopicsCount();
        releaseNotesChip.setVisibility(topics > 0 ? View.VISIBLE : View.GONE);

        boolean trans = store.isChatTranslated();
        translateHint.setText(trans ? "Translated to English" : "Spanish detected in chat");
        translateBtn.setText(trans ? "Translated ✓" : "Translate to English");
        elenaMsg.setText(trans ? "[en] Hola equipo (Hola equipo)" : "Hola equipo");

        int saved = store.getSavedWorkCount();
        saveWorkBtn.setText(saved > 0 ? "Saved #work (" + saved + ")" : "Save #work");

        String q = store.getVideoQuality();
        videoQualityBtn.setText("720p".equals(q) ? "720p · 1.5x" : "Quality: Auto");

        boolean stealth = store.isStealthOn();
        stealthBtn.setText(stealth ? "Stealth Active" : "Stealth 15m");
        stealthBtn.setTextColor(stealth ? Color.WHITE : Color.parseColor("#3B6D96"));
        stealthBtn.setBackground(UiKit.pill(Color.parseColor(stealth ? "#2E8540" : "#FFFFFF"), 12, this));

        int reps = store.getReportsCount();
        reportBtn.setText(reps > 0 ? "Reported (" + reps + ")" : "Report Spam");
        reportBtn.setTextColor(reps > 0 ? Color.WHITE : Color.parseColor("#B83B2B"));
        reportBtn.setBackground(UiKit.pill(Color.parseColor(reps > 0 ? "#C0392B" : "#FFFFFF"), 12, this));

        chatScroll.setBackgroundColor(Color.parseColor("wp_sunset".equals(store.getChatWallpaper()) ? "#F3D5C0" : "#D8E4EC"));
    }
}
