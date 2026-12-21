#!/usr/bin/env bash
# Membuat project Android lengkap dari index.html + icon.png, lalu build APK-nya.
set -euo pipefail

P=android
M=$P/app/src/main
J=$M/java/com/cielsfrown/reader
R=$M/res

rm -rf "$P" out
mkdir -p "$M/assets" "$J" "$R/values" "$R/drawable" "$R/mipmap-anydpi-v26" "$R/mipmap-xxxhdpi" "$R/drawable-nodpi" "$R/values-v31" out

# 1. pdf.js disimpan di dalam aplikasi (jadi jalan tanpa internet)
CDN=https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174
curl -fsSL "$CDN/pdf.min.js" -o "$M/assets/pdf.min.js"
curl -fsSL "$CDN/pdf.worker.min.js" -o "$M/assets/pdf.worker.min.js"
sed "s#$CDN/##g" index.html > "$M/assets/index.html"

# 2. Ikon: gambar penuh tanpa gap, termasuk ikon adaptive Android
python3 - << 'EOF'
from PIL import Image, ImageFilter, ImageDraw
M = 'android/app/src/main/'
src = Image.open('icon.png').convert('RGB')
s = min(src.size)
src = src.crop(((src.width - s) // 2, (src.height - s) // 2, (src.width + s) // 2, (src.height + s) // 2))
src.resize((192, 192), Image.LANCZOS).save(M + 'assets/icon-192.png')
src.resize((192, 192), Image.LANCZOS).save(M + 'res/mipmap-xxxhdpi/ic_launcher.png')
src.resize((432, 432), Image.LANCZOS).filter(ImageFilter.GaussianBlur(24)).save(M + 'res/drawable/ic_bg.png')
fg = Image.new('RGBA', (432, 432), (0, 0, 0, 0))
fg.paste(src.resize((340, 340), Image.LANCZOS), (46, 46))
fg.save(M + 'res/drawable/ic_fg.png')
si = src.resize((192, 192), Image.LANCZOS).convert('RGBA')
mask = Image.new('L', (192, 192), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, 191, 191], radius=44, fill=255)
si.putalpha(mask)
si.save(M + 'res/drawable-nodpi/splash_icon.png')
EOF

cat > "$R/mipmap-anydpi-v26/ic_launcher.xml" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_bg"/>
    <foreground android:drawable="@drawable/ic_fg"/>
</adaptive-icon>
EOF

cat > "$R/values/strings.xml" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">Ciel\'s Frown</string>
</resources>
EOF

cat > "$R/drawable/splash_bg.xml" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item>
        <shape android:shape="rectangle">
            <solid android:color="#000000"/>
        </shape>
    </item>
    <item android:gravity="center" android:width="96dp" android:height="96dp">
        <bitmap android:src="@drawable/splash_icon" android:gravity="fill"/>
    </item>
</layer-list>
EOF

cat > "$R/values/styles.xml" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="AppTheme" parent="@android:style/Theme.Material.NoActionBar">
        <item name="android:windowBackground">@drawable/splash_bg</item>
        <item name="android:windowFullscreen">true</item>
        <item name="android:windowContentOverlay">@null</item>
    </style>
</resources>
EOF

cat > "$R/values-v31/styles.xml" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="AppTheme" parent="@android:style/Theme.Material.NoActionBar">
        <item name="android:windowBackground">@drawable/splash_bg</item>
        <item name="android:windowFullscreen">true</item>
        <item name="android:windowContentOverlay">@null</item>
        <item name="android:windowSplashScreenBackground">#000000</item>
    </style>
</resources>
EOF

# 3. File Gradle
cat > "$P/settings.gradle" << 'EOF'
pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories { google(); mavenCentral() }
}
rootProject.name = "CielsFrown"
include ':app'
EOF

cat > "$P/build.gradle" << 'EOF'
plugins {
    id 'com.android.application' version '8.5.2' apply false
}
EOF

cat > "$P/gradle.properties" << 'EOF'
org.gradle.jvmargs=-Xmx2048m
android.nonTransitiveRClass=true
EOF

mkdir -p "$P/app"
cat > "$P/app/build.gradle" << 'EOF'
plugins {
    id 'com.android.application'
}

android {
    namespace 'com.cielsfrown.reader'
    compileSdk 34

    defaultConfig {
        applicationId 'com.cielsfrown.reader'
        minSdk 24
        targetSdk 34
        versionCode 1
        versionName '1.0'
    }

    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
}
EOF

# 4. Manifest: terdaftar sebagai pembuka PDF
cat > "$M/AndroidManifest.xml" << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET"/>

    <application
        android:allowBackup="false"
        android:icon="@mipmap/ic_launcher"
        android:label="@string/app_name"
        android:theme="@style/AppTheme">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTask"
            android:configChanges="orientation|screenSize|screenLayout|keyboardHidden|smallestScreenSize|uiMode">

            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>

            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="content"/>
                <data android:scheme="file"/>
                <data android:mimeType="application/pdf"/>
            </intent-filter>

            <intent-filter>
                <action android:name="android.intent.action.SEND"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="application/pdf"/>
            </intent-filter>
        </activity>
    </application>
</manifest>
EOF

# 5. Kode aplikasi
cat > "$J/MainActivity.java" << 'EOF'
package com.cielsfrown.reader;

import android.app.Activity;
import android.content.Intent;
import android.database.Cursor;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.view.View;
import android.view.WindowManager;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.util.HashMap;
import java.util.Map;

public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final int REQ_PICK = 42;

    private WebView web;
    private Uri pdfUri = null;
    private String pdfName = "komik.pdf";
    private ValueCallback<Uri[]> chooserCb = null;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 28) {
            getWindow().getAttributes().layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
        }
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);

        web = new WebView(this);
        web.setBackgroundColor(Color.BLACK);
        web.setAlpha(0f);
        setContentView(web);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);

        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest req) {
                return serve(req.getUrl());
            }

            @Override
            public void onPageFinished(WebView v, String url) {
                reveal();
            }
        });

        web.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onShowFileChooser(WebView w, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (chooserCb != null) chooserCb.onReceiveValue(null);
                chooserCb = cb;
                Intent i = new Intent(Intent.ACTION_GET_CONTENT);
                i.addCategory(Intent.CATEGORY_OPENABLE);
                i.setType("application/pdf");
                try {
                    startActivityForResult(i, REQ_PICK);
                } catch (Exception e) {
                    chooserCb = null;
                    return false;
                }
                return true;
            }
        });

        boolean has = handleIntent(getIntent());
        web.loadUrl("https://" + HOST + "/assets/index.html" + (has ? "?open=1" : ""));
        web.postDelayed(new Runnable() {
            @Override
            public void run() {
                web.setAlpha(1f);
            }
        }, 3000);
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        if (handleIntent(intent)) {
            web.evaluateJavascript("window.openIntentPdf && window.openIntentPdf()", null);
        }
    }

    @Override
    protected void onActivityResult(int rc, int res, Intent data) {
        super.onActivityResult(rc, res, data);
        if (rc == REQ_PICK && chooserCb != null) {
            Uri[] r = null;
            if (res == RESULT_OK && data != null && data.getData() != null) {
                r = new Uri[]{data.getData()};
            }
            chooserCb.onReceiveValue(r);
            chooserCb = null;
        }
    }

    // Tombol Back: aplikasi disembunyikan (bukan ditutup), jadi dibuka lagi langsung cepat
    @Override
    public void onBackPressed() {
        moveTaskToBack(true);
    }

    private void reveal() {
        web.postDelayed(new Runnable() {
            @Override
            public void run() {
                web.setAlpha(1f);
            }
        }, 80);
    }

    @Override
    public void onWindowFocusChanged(boolean focus) {
        super.onWindowFocusChanged(focus);
        if (focus) {
            getWindow().getDecorView().setSystemUiVisibility(
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE
              | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
              | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
              | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
              | View.SYSTEM_UI_FLAG_FULLSCREEN
              | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
        }
    }

    // Ambil PDF dari intent "Buka dengan" (VIEW) atau Share (SEND)
    private boolean handleIntent(Intent i) {
        if (i == null) return false;
        Uri u = null;
        if (Intent.ACTION_VIEW.equals(i.getAction())) {
            u = i.getData();
        } else if (Intent.ACTION_SEND.equals(i.getAction())) {
            u = (Uri) i.getParcelableExtra(Intent.EXTRA_STREAM);
        }
        if (u == null) return false;
        pdfUri = u;
        pdfName = queryName(u);
        return true;
    }

    private String queryName(Uri u) {
        try (Cursor c = getContentResolver().query(u, null, null, null, null)) {
            if (c != null && c.moveToFirst()) {
                int idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                if (idx >= 0 && c.getString(idx) != null) return c.getString(idx);
            }
        } catch (Exception ignored) {
        }
        String seg = u.getLastPathSegment();
        return seg != null ? seg : "komik.pdf";
    }

    // Semua isi aplikasi dilayani dari dalam aplikasi, tidak ada yang keluar ke internet
    private WebResourceResponse serve(Uri u) {
        if (!HOST.equals(u.getHost())) return status(403, "Blocked");
        String path = u.getPath() == null ? "" : u.getPath();
        try {
            if (path.equals("/pdf/current")) {
                if (pdfUri == null) return status(404, "Not Found");
                InputStream in = getContentResolver().openInputStream(pdfUri);
                Map<String, String> h = new HashMap<String, String>();
                h.put("X-Name", Uri.encode(pdfName));
                h.put("Cache-Control", "no-store");
                return new WebResourceResponse("application/pdf", null, 200, "OK", h, in);
            }
            if (path.startsWith("/assets/")) {
                String name = path.substring("/assets/".length());
                InputStream in = getAssets().open(name);
                String enc = (name.endsWith(".png")) ? null : "utf-8";
                return new WebResourceResponse(mime(name), enc, in);
            }
        } catch (Exception e) {
            return status(404, "Not Found");
        }
        return status(404, "Not Found");
    }

    private String mime(String n) {
        if (n.endsWith(".html")) return "text/html";
        if (n.endsWith(".js")) return "text/javascript";
        if (n.endsWith(".png")) return "image/png";
        return "application/octet-stream";
    }

    private WebResourceResponse status(int code, String msg) {
        return new WebResourceResponse("text/plain", "utf-8", code, msg,
            new HashMap<String, String>(), new ByteArrayInputStream(new byte[0]));
    }
}
EOF

# 6. Build
gradle -p "$P" assembleDebug --no-daemon --stacktrace
cp "$P/app/build/outputs/apk/debug/app-debug.apk" out/Ciels-Frown.apk
echo "APK siap: out/Ciels-Frown.apk"
