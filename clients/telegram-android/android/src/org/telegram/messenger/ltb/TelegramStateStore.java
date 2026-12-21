package org.telegram.messenger.ltb;

import android.content.ContentValues;
import android.content.Context;
import android.content.SharedPreferences;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;

public class TelegramStateStore extends SQLiteOpenHelper {
    private static final String PREFS = "tg_ltb_prefs";
    private final SharedPreferences prefs;

    public TelegramStateStore(Context ctx) {
        super(ctx.getApplicationContext(), "tg_ltb.db", null, 1);
        this.prefs = ctx.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    @Override
    public void onCreate(SQLiteDatabase db) {
        db.execSQL("CREATE TABLE IF NOT EXISTS tg_events(key TEXT PRIMARY KEY, val TEXT)");
    }

    @Override
    public void onUpgrade(SQLiteDatabase db, int oldVersion, int newVersion) {}

    private void putBool(String key, boolean val) {
        prefs.edit().putBoolean(key, val).apply();
        writeSql(key, String.valueOf(val));
    }

    private void putInt(String key, int val) {
        prefs.edit().putInt(key, val).apply();
        writeSql(key, String.valueOf(val));
    }

    private void putStr(String key, String val) {
        prefs.edit().putString(key, val).apply();
        writeSql(key, val);
    }

    private void writeSql(String key, String val) {
        SQLiteDatabase db = getWritableDatabase();
        ContentValues cv = new ContentValues();
        cv.put("key", key);
        cv.put("val", val);
        db.insertWithOnConflict("tg_events", null, cv, SQLiteDatabase.CONFLICT_REPLACE);
    }

    public boolean isWorkFolderJoined() { return prefs.getBoolean("workFolderJoined", false); }
    public void setWorkFolderJoined(boolean v) { putBool("workFolderJoined", v); }

    public boolean isAuthConfirmed() { return prefs.getBoolean("authConfirmed", false); }
    public void setAuthConfirmed(boolean v) { putBool("authConfirmed", v); }

    public int getTopicsCount() { return prefs.getInt("topicsCount", 0); }
    public void createReleaseNotesTopic() { putInt("topicsCount", 1); }

    public boolean isChatTranslated() { return prefs.getBoolean("chatTranslated", false); }
    public void setChatTranslated(boolean v) { putBool("chatTranslated", v); }

    public int getSavedWorkCount() { return prefs.getInt("savedWorkCount", 0); }
    public void addSavedWork() { putInt("savedWorkCount", getSavedWorkCount() + 1); }

    public String getVideoQuality() { return prefs.getString("videoQuality", "auto"); }
    public void setVideoQuality(String v) { putStr("videoQuality", v); }

    public boolean isStealthOn() { return prefs.getBoolean("stealthOn", false); }
    public void setStealthOn(boolean v) { putBool("stealthOn", v); }

    public int getReportsCount() { return prefs.getInt("reportsCount", 0); }
    public void addReport() { putInt("reportsCount", getReportsCount() + 1); }

    public int getCacheExcDays() { return prefs.getInt("cacheExcDays", -1); }
    public void setCacheExcDays(int d) { putInt("cacheExcDays", d); }

    public int getAutoDeleteDays() { return prefs.getInt("autoDeleteDays", 0); }
    public void setAutoDeleteDays(int d) { putInt("autoDeleteDays", d); }

    public boolean isLiteMode() { return prefs.getBoolean("liteMode", false); }
    public void setLiteMode(boolean v) { putBool("liteMode", v); }

    public boolean isGalleryExc() { return prefs.getBoolean("galleryExc", false); }
    public void setGalleryExc(boolean v) { putBool("galleryExc", v); }

    public boolean isAutoArchive() { return prefs.getBoolean("autoArchive", false); }
    public void setAutoArchive(boolean v) { putBool("autoArchive", v); }

    public String getChatWallpaper() { return prefs.getString("chatWallpaper", "default"); }
    public void setChatWallpaper(String v) { putStr("chatWallpaper", v); }

    public boolean isBiz24x7() { return prefs.getBoolean("biz24x7", false); }
    public void setBiz24x7(boolean v) { putBool("biz24x7", v); }

    public boolean hasBizLink() { return prefs.getBoolean("bizLink", false); }
    public void setBizLink(boolean v) { putBool("bizLink", v); }

    public boolean hasBizReply() { return prefs.getBoolean("bizReply", false); }
    public void setBizReply(boolean v) { putBool("bizReply", v); }

    public String getBizBot() { return prefs.getString("bizBot", ""); }
    public void setBizBot(String v) { putStr("bizBot", v); }

    public String getBizBday() { return prefs.getString("bizBday", ""); }
    public void setBizBday(String v) { putStr("bizBday", v); }

    public int getBizTagsCount() { return prefs.getInt("bizTagsCount", 0); }
    public void setBizTagsCount(int c) { putInt("bizTagsCount", c); }

    public int getStarsBalance() { return prefs.getInt("starsBalance", 0); }
    public void setStarsBalance(int b) { putInt("starsBalance", b); }

    public int getPostStars() { return prefs.getInt("postStars", 0); }
    public void setPostStars(int s) { putInt("postStars", s); }

    public int getBoostLevel() { return prefs.getInt("boostLevel", 0); }
    public void setBoostLevel(int l) { putInt("boostLevel", l); }

    public int getChannelColor() { return prefs.getInt("channelColor", 0); }
    public void setChannelColor(int c) { putInt("channelColor", c); }

    public int getGiftsCount() { return prefs.getInt("giftsCount", 0); }
    public void setGiftsCount(int g) { putInt("giftsCount", g); }

    public int getBrowserBookmarks() { return prefs.getInt("browserBookmarks", 0); }
    public void setBrowserBookmarks(int b) { putInt("browserBookmarks", b); }

    public int getBrowserHistory() { return prefs.getInt("browserHistory", 0); }
    public void setBrowserHistory(int h) { putInt("browserHistory", h); }

    public int getBrowserTabs() { return prefs.getInt("browserTabs", 0); }
    public void setBrowserTabs(int t) { putInt("browserTabs", t); }

    public boolean isStoryLinkOn() { return prefs.getBoolean("storyLinkOn", false); }
    public void setStoryLinkOn(boolean v) { putBool("storyLinkOn", v); }

    public boolean isBotLocGranted() { return prefs.getBoolean("botLocGranted", false); }
    public void setBotLocGranted(boolean v) { putBool("botLocGranted", v); }
}
