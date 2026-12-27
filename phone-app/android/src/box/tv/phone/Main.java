package box.tv.phone;

import android.app.Activity;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.net.Uri;
import android.net.nsd.NsdManager;
import android.net.nsd.NsdServiceInfo;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.HapticFeedbackConstants;
import android.view.KeyEvent;
import android.view.View;
import android.view.inputmethod.InputMethodManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import java.net.HttpURLConnection;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.URL;

/** The TV box's own page in an app: finds the box on the home network, keeps this phone's key, and
 *  gives the page the back button and the volume buttons. */
public class Main extends Activity {
    private static final String HOME = "@BOX@";
    private final Handler ui = new Handler(Looper.getMainLooper());
    private SharedPreferences prefs;
    private WebView web;
    private LinearLayout lost;
    private TextView lostText;
    private NsdManager nsd;
    private NsdManager.DiscoveryListener looking;
    private volatile String host = "";
    private volatile boolean open;
    private int search;

    /** Only the box's own page runs in this view, so only it can call this. */
    private class Bridge {
        @JavascriptInterface public String getKey() { return prefs.getString("key", ""); }
        @JavascriptInterface public void setKey(String k) { prefs.edit().putString("key", k == null ? "" : k).apply(); }
        /** The page has put the cursor in a field: the keyboard for it (twice: the field may be a moment late). */
        @JavascriptInterface public void keyboard() { ui.postDelayed(Main.this::keys, 80); ui.postDelayed(Main.this::keys, 450); ui.postDelayed(Main.this::keys, 900); }
        @JavascriptInterface public void tick() { ui.post(() -> web.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)); }
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        prefs = getSharedPreferences("tv", MODE_PRIVATE);
        FrameLayout root = new FrameLayout(this);
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(11, 11, 15));
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.addJavascriptInterface(new Bridge(), "TVApp");
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return !ours(r.getUrl()); }
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                Uri u = r.getUrl();
                boolean art = "https".equals(u.getScheme()) && "image.tmdb.org".equals(u.getHost());
                return ours(u) || art || "data".equals(u.getScheme()) ? null : new WebResourceResponse("text/plain", "utf-8", 403, "Not here", null, null);
            }
            @Override public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) { if (r.isForMainFrame()) { open = false; find(); } }
        });
        root.addView(web, new FrameLayout.LayoutParams(-1, -1));

        lost = new LinearLayout(this);
        lost.setOrientation(LinearLayout.VERTICAL);
        lost.setGravity(Gravity.CENTER);
        lost.setBackgroundColor(Color.rgb(11, 11, 15));
        int p = dp(32);
        lost.setPadding(p, p, p, p);
        lostText = new TextView(this);
        lostText.setTextColor(Color.WHITE);
        lostText.setTextSize(19);
        lostText.setGravity(Gravity.CENTER);
        lostText.setLineSpacing(0, 1.2f);
        Button again = new Button(this);
        again.setText("Try again");
        again.setAllCaps(false);
        again.setOnClickListener(v -> find());
        LinearLayout.LayoutParams l = new LinearLayout.LayoutParams(-2, -2);
        l.topMargin = dp(24);
        lost.addView(lostText);
        lost.addView(again, l);
        root.addView(lost, new FrameLayout.LayoutParams(-1, -1));
        setContentView(root);
        find();
    }

    private void keys() {
        InputMethodManager m = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        if (m != null && open && hasWindowFocus() && (web.isFocused() || web.requestFocus())) m.showSoftInput(web, InputMethodManager.SHOW_IMPLICIT);
    }

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }

    private boolean ours(Uri u) { return "http".equals(u.getScheme()) && !host.isEmpty() && host.equals(u.getHost()) && (u.getPort() == -1 || u.getPort() == 80); }

    /** The last address, the usual one, then whoever says they're the TV box. */
    private void find() {
        final int n = ++search;
        open = false;
        lost.setVisibility(View.VISIBLE);
        lostText.setText("Looking for the TV box…");
        final String last = prefs.getString("host", "");
        for (String h : new String[] { last, HOME, "tvbox.local" }) if (!h.isEmpty()) check(h, n);
        discover(n);
        ui.postDelayed(() -> { if (!open && n == search) { stopLooking(); lostText.setText("Can't find the TV box.\nIs the laptop on, and is this phone on the home Wi-Fi?"); } }, 9000);
    }

    private void check(final String h, final int n) {
        new Thread(() -> {
            try {
                String v4 = null;   // the box may answer with an IPv6 address first: its page is on the IPv4 one
                for (InetAddress a : InetAddress.getAllByName(h)) if (v4 == null && a instanceof Inet4Address) v4 = a.getHostAddress();
                if (v4 == null) return;
                final String ip = v4;
                HttpURLConnection c = (HttpURLConnection) new URL("http://" + ip + "/manifest.webmanifest").openConnection();
                c.setConnectTimeout(3000);
                c.setReadTimeout(3000);
                byte[] buf = new byte[600];
                int got = c.getInputStream().read(buf);
                final String who = got > 0 ? new String(buf, 0, got, "UTF-8") : "";
                final boolean us = c.getResponseCode() == 200 && (who.contains("\"Thalia\"") || who.contains("\"TV Box\""));
                c.disconnect();
                if (us) ui.post(() -> show(ip, n));
            } catch (Exception ignored) { }
        }).start();
    }

    private void show(String ip, int n) {
        if (open || n != search || isFinishing()) return;
        open = true;
        stopLooking();
        // the key goes only to the address it was made for, or to a box the user connects again
        String before = prefs.getString("host", "");
        host = ip;
        prefs.edit().putString("host", ip).apply();
        if (!before.isEmpty() && !before.equals(ip)) prefs.edit().remove("key").apply();
        web.loadUrl("http://" + ip + "/");
        lost.setVisibility(View.GONE);
        web.requestFocus();
    }

    private void discover(final int n) {
        stopLooking();
        nsd = (NsdManager) getSystemService(NSD_SERVICE);
        if (nsd == null) return;
        looking = new NsdManager.DiscoveryListener() {
            public void onStartDiscoveryFailed(String t, int e) { looking = null; }
            public void onStopDiscoveryFailed(String t, int e) { }
            public void onDiscoveryStarted(String t) { }
            public void onDiscoveryStopped(String t) { }
            public void onServiceLost(NsdServiceInfo i) { }
            public void onServiceFound(NsdServiceInfo i) {
                try {
                    nsd.resolveService(i, new NsdManager.ResolveListener() {
                        public void onResolveFailed(NsdServiceInfo x, int e) { }
                        public void onServiceResolved(NsdServiceInfo x) {
                            if (Build.VERSION.SDK_INT >= 34) for (InetAddress a : x.getHostAddresses()) check(a.getHostAddress(), n);
                            else if (x.getHost() != null) check(x.getHost().getHostAddress(), n);
                        }
                    });
                } catch (IllegalArgumentException ignored) { }
            }
        };
        try { nsd.discoverServices("_tvbox._tcp", NsdManager.PROTOCOL_DNS_SD, looking); } catch (RuntimeException e) { looking = null; }
    }

    private void stopLooking() {
        if (nsd != null && looking != null) try { nsd.stopServiceDiscovery(looking); } catch (IllegalArgumentException ignored) { }
        looking = null;
    }

    @Override public void onBackPressed() {
        if (open) web.evaluateJavascript("window.tvBack?tvBack():false", r -> { if (!"true".equals(r)) moveTaskToBack(true); });
        else super.onBackPressed();
    }

    /** While something plays on the TV, these are the TV's volume. */
    private boolean playing;
    @Override public boolean dispatchKeyEvent(KeyEvent e) {
        int k = e.getKeyCode();
        if (open && playing && (k == KeyEvent.KEYCODE_VOLUME_UP || k == KeyEvent.KEYCODE_VOLUME_DOWN)) {
            if (e.getAction() == KeyEvent.ACTION_DOWN) web.evaluateJavascript("window.tvVolume&&tvVolume(" + (k == KeyEvent.KEYCODE_VOLUME_UP ? 1 : -1) + ")", null);
            return true;
        }
        return super.dispatchKeyEvent(e);
    }

    private final Runnable ask = new Runnable() {
        public void run() {
            if (open) web.evaluateJavascript("!!(window.tvPlaying&&tvPlaying())", r -> playing = "true".equals(r));
            ui.postDelayed(this, 1500);
        }
    };

    @Override protected void onResume() { super.onResume(); web.onResume(); ui.removeCallbacks(ask); ui.post(ask); if (!open && !lostText.getText().toString().startsWith("Looking")) find(); }
    @Override protected void onPause() { ui.removeCallbacks(ask); web.onPause(); super.onPause(); }
    @Override protected void onDestroy() { stopLooking(); web.destroy(); super.onDestroy(); }
}
