package org.wikipedia.benchbrowser;

import android.app.Activity;
import android.net.Uri;
import android.os.Bundle;
import android.webkit.WebResourceRequest;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/** A system intent target for the isolated Android donation endpoint. */
public final class LoopbackBrowserActivity extends Activity {
    private WebView browser;

    private static boolean isDonationFixture(Uri uri) {
        return uri != null
                && "http".equals(uri.getScheme())
                && "localhost".equals(uri.getEncodedAuthority())
                && "/yir-donation".equals(uri.getEncodedPath());
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Uri destination = getIntent().getData();
        if (!isDonationFixture(destination)) {
            finish();
            return;
        }
        browser = new WebView(this);
        browser.getSettings().setAllowFileAccess(false);
        browser.getSettings().setAllowContentAccess(false);
        browser.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                return !isDonationFixture(request.getUrl());
            }
        });
        setContentView(browser);
        browser.loadUrl(destination.toString());
    }

    @Override
    protected void onDestroy() {
        if (browser != null) {
            browser.stopLoading();
            browser.destroy();
        }
        super.onDestroy();
    }
}
