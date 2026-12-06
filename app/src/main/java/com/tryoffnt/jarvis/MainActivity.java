package com.tryoffnt.jarvis;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.ContentValues;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.MediaStore;
import android.text.InputType;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.PermissionRequest;
import android.webkit.URLUtil;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.TextView;
import android.widget.Toast;

import com.chaquo.python.Python;

import java.io.File;
import java.io.FileOutputStream;
import java.io.FileWriter;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import java.util.Scanner;

public class MainActivity extends Activity {
    static boolean started = false;
    static final int REQ_FILE = 11;
    static final int REQ_PERM = 12;
    WebView web;
    TextView status;
    ValueCallback<Uri[]> chooser;
    PermissionRequest pendingPerm;
    File base;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().setStatusBarColor(0xFF0B1220);
        getWindow().setNavigationBarColor(0xFF0B1220);
        base = new File(getFilesDir(), "jarvis");
        base.mkdirs();
        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(0xFF0B1220);
        web = new WebView(this);
        web.setBackgroundColor(0xFF0B1220);
        status = new TextView(this);
        status.setTextColor(0xFFF1F5F9);
        status.setBackgroundColor(0xFF0B1220);
        status.setPadding(48, 160, 48, 48);
        status.setTextSize(16);
        status.setText("Starting Jarvis...");
        root.addView(web, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        root.addView(status, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        setContentView(root);
        setupWeb();
        startJarvis();
        handleIntent(getIntent());
    }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        setIntent(i);
        handleIntent(i);
    }

    void handleIntent(Intent i) {
        boolean force = i != null && "com.tryoffnt.jarvis.SETKEY".equals(i.getAction());
        askKey(force);
    }

    void askKey(boolean force) {
        final File kf = new File(base, ".gemini_key");
        if (kf.exists() && !force) return;
        final EditText et = new EditText(this);
        et.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        et.setHint("Paste your Gemini key");
        new AlertDialog.Builder(this)
            .setTitle("Gemini key")
            .setMessage("Jarvis needs a free Gemini key. Get one at aistudio.google.com, then paste it here.")
            .setView(et)
            .setPositiveButton("Save", (d, which) -> {
                String k = et.getText().toString().trim();
                if (!k.isEmpty()) {
                    try {
                        base.mkdirs();
                        FileOutputStream o = new FileOutputStream(kf);
                        o.write(k.getBytes("UTF-8"));
                        o.close();
                        Toast.makeText(this, "Key saved", Toast.LENGTH_SHORT).show();
                    } catch (Exception e) {
                        Toast.makeText(this, "Could not save the key", Toast.LENGTH_SHORT).show();
                    }
                }
            })
            .setNeutralButton("Get a key", (d, which) -> startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://aistudio.google.com/apikey"))))
            .setNegativeButton("Later", null)
            .show();
    }

    void setupWeb() {
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setDatabaseEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        web.setWebViewClient(new WebViewClient());
        web.setWebChromeClient(new WebChromeClient() {
            @Override
            public void onPermissionRequest(final PermissionRequest r) {
                runOnUiThread(() -> askPerms(r));
            }

            @Override
            public boolean onShowFileChooser(WebView w, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (chooser != null) chooser.onReceiveValue(null);
                chooser = cb;
                Intent i = new Intent(Intent.ACTION_GET_CONTENT);
                i.addCategory(Intent.CATEGORY_OPENABLE);
                i.setType("image/*");
                try {
                    startActivityForResult(Intent.createChooser(i, "Choose a picture"), REQ_FILE);
                } catch (Exception e) {
                    chooser = null;
                    return false;
                }
                return true;
            }
        });
        web.setDownloadListener((url, ua, cd, mime, len) -> saveToDownloads(url, URLUtil.guessFileName(url, cd, mime), mime));
    }

    void askPerms(PermissionRequest r) {
        ArrayList<String> missing = new ArrayList<>();
        for (String res : r.getResources()) {
            String p = null;
            if (PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(res)) p = Manifest.permission.CAMERA;
            if (PermissionRequest.RESOURCE_AUDIO_CAPTURE.equals(res)) p = Manifest.permission.RECORD_AUDIO;
            if (p != null && checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) missing.add(p);
        }
        if (missing.isEmpty()) {
            r.grant(r.getResources());
            return;
        }
        pendingPerm = r;
        requestPermissions(missing.toArray(new String[0]), REQ_PERM);
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] perms, int[] res) {
        super.onRequestPermissionsResult(code, perms, res);
        if (code == REQ_PERM && pendingPerm != null) {
            boolean ok = true;
            for (int g : res) if (g != PackageManager.PERMISSION_GRANTED) ok = false;
            if (ok) pendingPerm.grant(pendingPerm.getResources()); else pendingPerm.deny();
            pendingPerm = null;
        }
    }

    @Override
    protected void onActivityResult(int req, int res, Intent data) {
        if (req == REQ_FILE && chooser != null) {
            Uri[] r = null;
            if (res == RESULT_OK && data != null && data.getData() != null) r = new Uri[]{data.getData()};
            chooser.onReceiveValue(r);
            chooser = null;
        } else {
            super.onActivityResult(req, res, data);
        }
    }

    void saveToDownloads(final String url, final String name, final String mime) {
        new Thread(() -> {
            try {
                HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
                InputStream in = c.getInputStream();
                OutputStream out;
                if (Build.VERSION.SDK_INT >= 29) {
                    ContentValues v = new ContentValues();
                    v.put(MediaStore.Downloads.DISPLAY_NAME, name);
                    v.put(MediaStore.Downloads.MIME_TYPE, (mime == null || mime.isEmpty()) ? "application/octet-stream" : mime);
                    v.put(MediaStore.Downloads.RELATIVE_PATH, "Download/Jarvis");
                    Uri u = getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
                    out = getContentResolver().openOutputStream(u);
                } else {
                    File dir = new File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Jarvis");
                    dir.mkdirs();
                    out = new FileOutputStream(new File(dir, name));
                }
                byte[] buf = new byte[8192];
                int n;
                while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
                out.close();
                in.close();
                runOnUiThread(() -> Toast.makeText(this, "Saved in Downloads/Jarvis", Toast.LENGTH_SHORT).show());
            } catch (Exception e) {
                runOnUiThread(() -> Toast.makeText(this, "Could not save the file", Toast.LENGTH_SHORT).show());
            }
        }).start();
    }

    void copyAssets(String path, File dest) throws Exception {
        String[] list = getAssets().list(path);
        if (list == null || list.length == 0) {
            dest.getParentFile().mkdirs();
            InputStream in = getAssets().open(path);
            OutputStream out = new FileOutputStream(dest);
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            out.close();
            in.close();
        } else {
            dest.mkdirs();
            for (String s : list) copyAssets(path + "/" + s, new File(dest, s));
        }
    }

    void appendLog(String text) {
        try {
            FileWriter fw = new FileWriter(new File(base, "jarvis_error.log"), true);
            fw.write(text + "\n");
            fw.close();
        } catch (Exception e) {
        }
    }

    void startJarvis() {
        new Thread(() -> {
            try {
                copyAssets("jarvis", base);
                if (!started) {
                    started = true;
                    final String path = base.getAbsolutePath();
                    new Thread(() -> {
                        try {
                            Python.getInstance().getModule("launcher").callAttr("start", path);
                        } catch (Throwable t) {
                            appendLog("Python stopped: " + t);
                        }
                    }, "jarvis-python").start();
                }
                waitUp();
            } catch (Throwable t) {
                final String m = "Could not prepare Jarvis: " + t;
                runOnUiThread(() -> status.setText(m));
            }
        }).start();
    }

    void waitUp() {
        for (int i = 0; i < 60; i++) {
            try {
                HttpURLConnection c = (HttpURLConnection) new URL("http://127.0.0.1:8765/").openConnection();
                c.setConnectTimeout(800);
                c.setReadTimeout(2000);
                int code = c.getResponseCode();
                c.disconnect();
                if (code == 200) {
                    runOnUiThread(() -> {
                        status.setVisibility(View.GONE);
                        web.loadUrl("http://localhost:8765/");
                    });
                    return;
                }
            } catch (Exception e) {
            }
            try {
                Thread.sleep(1000);
            } catch (InterruptedException e) {
            }
        }
        showError();
    }

    void showError() {
        String log = "";
        try {
            File f = new File(base, "jarvis_error.log");
            if (f.exists()) {
                Scanner sc = new Scanner(f).useDelimiter("\\A");
                log = sc.hasNext() ? sc.next() : "";
                sc.close();
            }
        } catch (Exception e) {
            log = String.valueOf(e);
        }
        if (log.length() > 1500) log = log.substring(log.length() - 1500);
        final String msg = "Jarvis did not start.\n\n" + (log.isEmpty() ? "(no error log)" : log);
        runOnUiThread(() -> {
            status.setVisibility(View.VISIBLE);
            status.setText(msg);
        });
    }

    @Override
    public void onBackPressed() {
        if (web != null && web.canGoBack()) web.goBack(); else super.onBackPressed();
    }
}
