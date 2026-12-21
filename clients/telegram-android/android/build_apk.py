#!/usr/bin/env python3
"""Compile Telegram Android APK (base or final) using Android SDK 34 build-tools."""

from __future__ import annotations

import argparse
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

SDK = Path(r"D:\Envs\Android\Sdk")
ANDROID_JAR = SDK / "platforms" / "android-34" / "android.jar"
BT = SDK / "build-tools" / "36.0.0"
AAPT2 = BT / "aapt2.exe"
D8 = BT / "d8.bat"
ZIPALIGN = BT / "zipalign.exe"
APKSIGNER = BT / "apksigner.bat"
CLIENT_DIR = Path(__file__).resolve().parent


def _run(cmd: list[str], cwd: Path | None = None) -> None:
    res = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if res.returncode != 0:
        raise RuntimeError(f"Command failed ({res.returncode}): {' '.join(cmd)}\n{res.stdout}\n{res.stderr}")


def build_apk(role: str, output_apk: Path) -> Path:
    output_apk = output_apk.resolve()
    output_apk.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=f"tg_android_{role}_") as tmp:
        work = Path(tmp)
        res_dir = work / "res"
        (res_dir / "values").mkdir(parents=True)
        (res_dir / "values" / "strings.xml").write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n<resources><string name="app_name">Telegram</string></resources>\n',
            encoding="utf-8",
        )
        src_dir = work / "src" / "org" / "telegram" / "messenger" / "ltb"
        src_dir.mkdir(parents=True)

        if role == "base":
            manifest = work / "AndroidManifest.xml"
            manifest.write_text(
                """<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="org.telegram.messenger.ltb"
    android:versionCode="1"
    android:versionName="8.6.0-base">
    <uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34" />
    <application android:allowBackup="false" android:label="Telegram" android:theme="@android:style/Theme.Material.Light.NoActionBar">
        <activity android:name=".DialogsActivity" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
""",
                encoding="utf-8",
            )
            (src_dir / "DialogsActivity.java").write_text(
                """package org.telegram.messenger.ltb;
import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.TextView;

public class DialogsActivity extends Activity {
    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.WHITE);
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(Color.parseColor("#517DA2"));
        bar.setPadding(24, 24, 24, 24);
        TextView title = new TextView(this);
        title.setText("Telegram");
        title.setTextColor(Color.WHITE);
        title.setTextSize(20);
        title.setTypeface(null, Typeface.BOLD);
        bar.addView(title);
        root.addView(bar);
        TextView info = new TextView(this);
        info.setText("All Chats (v8.6.0-base)\\nTelegram Support · Welcome to Telegram");
        info.setTextColor(Color.parseColor("#1A1A1A"));
        info.setTextSize(15);
        info.setPadding(32, 32, 32, 32);
        root.addView(info);
        setContentView(root);
    }
}
""",
                encoding="utf-8",
            )
        else:
            manifest = CLIENT_DIR / "AndroidManifest.xml"
            shutil.copytree(CLIENT_DIR / "src", work / "src", dirs_exist_ok=True)

        compiled_res = work / "res.zip"
        _run([str(AAPT2), "compile", "--dir", str(res_dir), "-o", str(compiled_res)])

        gen_dir = work / "gen"
        gen_dir.mkdir()
        unaligned_apk = work / "unaligned.apk"
        _run([
            str(AAPT2), "link",
            "-o", str(unaligned_apk),
            "-I", str(ANDROID_JAR),
            "--manifest", str(manifest),
            "--java", str(gen_dir),
            str(compiled_res),
        ])

        classes_dir = work / "classes"
        classes_dir.mkdir()
        java_files = [str(p) for p in (work / "src").rglob("*.java")] + [str(p) for p in gen_dir.rglob("*.java")]
        _run([
            "javac", "--release", "11",
            "-classpath", str(ANDROID_JAR),
            "-d", str(classes_dir),
            *java_files,
        ])

        dex_dir = work / "dex"
        dex_dir.mkdir()
        class_files = [str(p) for p in classes_dir.rglob("*.class")]
        _run([
            str(D8),
            "--lib", str(ANDROID_JAR),
            "--min-api", "26",
            "--output", str(dex_dir),
            *class_files,
        ])

        # Add classes.dex into unaligned.apk
        with zipfile.ZipFile(unaligned_apk, "a", compression=zipfile.ZIP_DEFLATED) as zf:
            zf.write(dex_dir / "classes.dex", "classes.dex")

        aligned_apk = work / "aligned.apk"
        _run([str(ZIPALIGN), "-f", "4", str(unaligned_apk), str(aligned_apk)])

        keystore = work / "debug.keystore"
        _run([
            "keytool", "-genkeypair", "-v",
            "-keystore", str(keystore),
            "-storepass", "android",
            "-alias", "androiddebugkey",
            "-keypass", "android",
            "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000",
            "-dname", "CN=Android Debug,O=Android,C=US",
        ])

        _run([
            str(APKSIGNER), "sign",
            "--ks", str(keystore),
            "--ks-pass", "pass:android",
            "--key-pass", "pass:android",
            "--out", str(output_apk),
            str(aligned_apk),
        ])
    return output_apk


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--role", choices=["base", "final"], required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    apk = build_apk(args.role, args.output)
    print(str(apk))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
