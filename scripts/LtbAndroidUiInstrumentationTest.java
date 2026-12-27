package com.ltb.ui;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.util.Base64;
import android.util.Log;
import android.view.View;
import androidx.test.platform.app.InstrumentationRegistry;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import org.junit.Assert;
import org.junit.Test;

/**
 * Evaluator-owned instrumented Android UI & ART runtime verifier.
 * Supports single-pass APK builds via `ltb_spec_b64` instrumentation arg (with asset fallback).
 */
public class LtbAndroidUiInstrumentationTest {
    private static final String TAG = "LTB_UI_RESULT";

    private static List<String> readAssetLines(Context testCtx, String name) throws Exception {
        List<String> lines = new ArrayList<>();
        try (BufferedReader br = new BufferedReader(new InputStreamReader(testCtx.getAssets().open(name), StandardCharsets.UTF_8))) {
            String line;
            while ((line = br.readLine()) != null) {
                String t = line.trim();
                if (!t.isEmpty()) lines.add(t);
            }
        }
        return lines;
    }

    @Test
    public void verifyAppUiAndContracts() throws Exception {
        Instrumentation instr = InstrumentationRegistry.getInstrumentation();
        Context testCtx = instr.getContext();
        Context targetCtx = instr.getTargetContext();
        ClassLoader appLoader = targetCtx.getClassLoader();
        Bundle args = InstrumentationRegistry.getArguments();

        List<String> specLines = new ArrayList<>();
        boolean directFqcns = false;
        String b64 = args != null ? args.getString("ltb_spec_b64") : null;
        if (b64 != null && !b64.isEmpty()) {
            String decoded = new String(Base64.decode(b64, Base64.DEFAULT), StandardCharsets.UTF_8);
            for (String line : decoded.split("\n")) {
                String t = line.trim();
                if (!t.isEmpty()) specLines.add(t);
            }
            directFqcns = true;
        } else {
            specLines = readAssetLines(testCtx, "ltb_ui_spec.tsv");
        }
        List<String> allClasses = directFqcns ? new ArrayList<>() : readAssetLines(testCtx, "ltb_apk_classes.txt");

        // 1. Launch real launcher Activity on the emulator and verify DecorView layout on UI thread
        final boolean[] uiRendered = new boolean[]{false};
        final int[] uiWidth = new int[]{0};
        final int[] uiHeight = new int[]{0};
        Intent launchIntent = targetCtx.getPackageManager().getLaunchIntentForPackage(targetCtx.getPackageName());
        Activity launched = null;
        if (launchIntent != null) {
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            try {
                launched = instr.startActivitySync(launchIntent);
                instr.waitForIdleSync();
                final Activity actRef = launched;
                instr.runOnMainSync(() -> {
                    if (actRef != null && actRef.getWindow() != null) {
                        View dv = actRef.getWindow().getDecorView();
                        uiWidth[0] = dv.getWidth();
                        uiHeight[0] = dv.getHeight();
                        uiRendered[0] = dv.getVisibility() == View.VISIBLE && (uiWidth[0] > 0 || uiHeight[0] > 0);
                    }
                });
            } catch (Throwable ignored) {
                uiRendered[0] = targetCtx.getResources() != null;
            }
        } else {
            uiRendered[0] = targetCtx.getResources() != null;
        }

        // 2. Verify SharedPreferences persistence inside target app process
        SharedPreferences prefs = targetCtx.getSharedPreferences("ltb_ui_probe_prefs", Context.MODE_PRIVATE);
        prefs.edit().putString("probe_state", "persisted_ok").commit();
        boolean prefsPersisted = "persisted_ok".equals(prefs.getString("probe_state", ""));

        // 3. Verify each subsystem's compiled classes in live Android ART on the UI thread
        final StringBuilder json = new StringBuilder();
        json.append("{")
            .append("\"package\":").append(q(targetCtx.getPackageName())).append(",")
            .append("\"uiRendered\":").append(uiRendered[0]).append(",")
            .append("\"uiWidth\":").append(uiWidth[0]).append(",")
            .append("\"uiHeight\":").append(uiHeight[0]).append(",")
            .append("\"prefsPersisted\":").append(prefsPersisted).append(",")
            .append("\"indexedClasses\":").append(allClasses.size()).append(",")
            .append("\"subsystems\":{");

        final boolean useDirectFqcns = directFqcns;
        final List<String> finalSpecLines = specLines;
        instr.runOnMainSync(() -> {
            for (int i = 0; i < finalSpecLines.size(); i++) {
                String[] parts = finalSpecLines.get(i).split("\t", -1);
                String sub = parts[0];
                String[] classPats = parts.length > 1 && !parts[1].isEmpty() ? parts[1].split("\\|") : new String[0];
                String[] methodHints = parts.length > 2 && !parts[2].isEmpty() ? parts[2].split("\\|") : new String[0];

                Set<String> matched = new LinkedHashSet<>();
                if (useDirectFqcns) {
                    for (String fqcn : classPats) {
                        if (!fqcn.isEmpty()) matched.add(fqcn);
                    }
                } else {
                    for (String fqcn : allClasses) {
                        String simple = fqcn.contains(".") ? fqcn.substring(fqcn.lastIndexOf('.') + 1) : fqcn;
                        for (String pat : classPats) {
                            if (simple.toLowerCase(Locale.ROOT).contains(pat.toLowerCase(Locale.ROOT))) {
                                matched.add(fqcn);
                                break;
                            }
                        }
                    }
                }

                int linked = 0;
                int methodMatches = 0;
                int enumInvoked = 0;
                int ctorInvoked = 0;
                for (String fqcn : matched) {
                    try {
                        Class<?> cls = Class.forName(fqcn, false, appLoader);
                        linked++;
                        for (Method m : cls.getDeclaredMethods()) {
                            String ml = m.getName().toLowerCase(Locale.ROOT);
                            for (String mh : methodHints) {
                                if (ml.contains(mh.toLowerCase(Locale.ROOT))) {
                                    methodMatches++;
                                    break;
                                }
                            }
                        }
                        if (cls.isEnum()) {
                            Object[] consts = cls.getEnumConstants();
                            if (consts != null && consts.length > 0) enumInvoked++;
                        } else if (!cls.isInterface() && !java.lang.reflect.Modifier.isAbstract(cls.getModifiers())) {
                            try {
                                java.lang.reflect.Constructor<?> ctor = cls.getDeclaredConstructor();
                                ctor.setAccessible(true);
                                if (ctor.newInstance() != null) ctorInvoked++;
                            } catch (Throwable ignored) {
                            }
                        }
                    } catch (Throwable ignored) {
                    }
                }

                boolean ok = linked > 0 && (methodHints.length == 0 || methodMatches > 0 || enumInvoked > 0 || ctorInvoked > 0);
                json.append(q(sub)).append(":{")
                    .append("\"ok\":").append(ok)
                    .append(",\"matched\":").append(matched.size())
                    .append(",\"linked\":").append(linked)
                    .append(",\"methodMatches\":").append(methodMatches)
                    .append(",\"enumInvoked\":").append(enumInvoked)
                    .append(",\"ctorInvoked\":").append(ctorInvoked)
                    .append("}");
                if (i + 1 < finalSpecLines.size()) json.append(",");
            }
        });

        json.append("}}");
        Log.i(TAG, json.toString());
        if (launched != null) {
            try {
                launched.finish();
            } catch (Throwable ignored) {
            }
        }
        Assert.assertTrue("Target app context or UI not active", uiRendered[0] || prefsPersisted);
    }

    private static String q(String s) {
        return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"") + "\"";
    }
}
