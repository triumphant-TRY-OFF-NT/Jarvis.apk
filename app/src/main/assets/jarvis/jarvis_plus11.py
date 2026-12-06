import json, math, struct, zlib
_CACHE = {}
def icon(n):
    if n in _CACHE: return _CACHE[n]
    c = n / 2.0; R = n * 0.34; rows = bytearray()
    for y in range(n):
        rows.append(0)
        for x in range(n):
            dx = x - c; dy = y - c; d = math.sqrt(dx * dx + dy * dy)
            glow = max(0.0, 1 - d / (R * 1.7))
            r = 11 + 30 * glow; g = 18 + 90 * glow; b = 32 + 190 * glow
            if d <= R:
                v = min(1.0, max(0.0, (dy + R) / (2 * R)))
                r = 59 + (124 - 59) * v; g = 130 + (58 - 130) * v; b = 246 + (237 - 246) * v
                hx = x - (c - R * 0.3); hy = y - (c - R * 0.35)
                h = max(0.0, 1 - math.sqrt(hx * hx + hy * hy) / (R * 0.9)); h = h * h
                r += (255 - r) * h; g += (255 - g) * h; b += (255 - b) * h
            rows += bytes((min(255, int(r)), min(255, int(g)), min(255, int(b))))
    def chunk(t, data):
        return struct.pack(">I", len(data)) + t + data + struct.pack(">I", zlib.crc32(t + data) & 0xffffffff)
    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(bytes(rows), 6)) + chunk(b"IEND", b""))
    _CACHE[n] = png
    return png
MANIFEST = json.dumps({
    "name": "Jarvis", "short_name": "Jarvis", "description": "My personal AI assistant by TRY-OFF-NT",
    "start_url": "/", "scope": "/", "display": "standalone", "orientation": "portrait",
    "background_color": "#0b1220", "theme_color": "#0b1220",
    "icons": [
        {"src": "/icon-192.png", "sizes": "192x192", "type": "image/png", "purpose": "any maskable"},
        {"src": "/icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any maskable"}]})
SW = ("self.addEventListener('install',function(e){self.skipWaiting()});"
      "self.addEventListener('activate',function(e){e.waitUntil(self.clients.claim())});"
      "self.addEventListener('fetch',function(e){});")
HEAD = '<link rel="manifest" href="/manifest.webmanifest"><meta name="theme-color" content="#0b1220"><meta name="mobile-web-app-capable" content="yes">'
REG = "<script>if('serviceWorker' in navigator){navigator.serviceWorker.register('/sw.js').catch(function(){})}</script>"
def install(g):
    lp = g["load_page"]
    def lp2(*a, **k):
        r = lp(*a, **k)
        try:
            b = isinstance(r, bytes); s = r.decode("utf-8") if b else r
            s = s.replace("</head>", HEAD + "</head>", 1) if "</head>" in s else HEAD + s
            s = s.replace("</body>", REG + "</body>", 1) if "</body>" in s else s + REG
            return s.encode("utf-8") if b else s
        except Exception:
            return r
    g["load_page"] = lp2
    H = g["H"]; og = H.do_GET
    def do_GET(self):
        p = self.path.split("?")[0]
        body = None; ct = None
        if p == "/manifest.webmanifest": body = MANIFEST.encode(); ct = "application/manifest+json"
        elif p == "/sw.js": body = SW.encode(); ct = "application/javascript"
        elif p == "/icon-192.png": body = icon(192); ct = "image/png"
        elif p == "/icon-512.png": body = icon(512); ct = "image/png"
        if body is None: return og(self)
        self.send_response(200); self.send_header("Content-Type", ct)
        self.send_header("Content-Length", str(len(body))); self.send_header("Cache-Control", "no-cache")
        self.end_headers(); self.wfile.write(body)
    H.do_GET = do_GET
