import math, struct, zlib
_C = {}
def icon2(n):
    if n in _C: return _C[n]
    c = n / 2.0; R = n * 0.36
    ta = 0.42; ca, sa = math.cos(ta), math.sin(ta)
    sp = 0.55; cs, ss = math.cos(sp), math.sin(sp)
    step = math.pi / 6; rows = bytearray()
    for y in range(n):
        rows.append(0)
        for x in range(n):
            dx = (x - c) / R; dy = (y - c) / R
            d2 = dx * dx + dy * dy; d = math.sqrt(d2)
            gl = max(0.0, 1 - d / 1.6) ** 2
            r = 7 + 8 * gl; g = 14 + 85 * gl; b = 26 + 165 * gl
            if d <= 1.0:
                z = math.sqrt(max(0.0, 1 - d2))
                yy = dy * ca - z * sa; zz = dy * sa + z * ca
                x2 = dx * cs + zz * ss; z2 = -dx * ss + zz * cs
                lat = math.asin(max(-1.0, min(1.0, yy))); lon = math.atan2(x2, z2)
                dlat = abs(lat - round(lat / step) * step)
                dlon = abs(lon - round(lon / step) * step) * math.cos(lat)
                line = max(0.0, 1 - min(dlat, dlon) / 0.045) * (0.35 + 0.65 * z)
                dot = max(0.0, 1 - math.sqrt(dlat * dlat + dlon * dlon) / 0.065)
                val = min(1.0, line + dot)
                r, g, b = 8 + 6 * (1 - d), 28 + 40 * (1 - d), 55 + 70 * (1 - d)
                r += (90 - r) * val; g += (215 - g) * val; b += (255 - b) * val
                core = max(0.0, 1 - d / 0.45) ** 2
                r += (255 - r) * core * 0.85; g += (255 - g) * core * 0.85; b += (255 - b) * core * 0.85
            rim = max(0.0, 1 - abs(d - 1.0) / 0.035)
            r += (90 - r) * rim * 0.8; g += (215 - g) * rim * 0.8; b += (255 - b) * rim * 0.8
            rows += bytes((max(0, min(255, int(r))), max(0, min(255, int(g))), max(0, min(255, int(b)))))
    def chunk(t, data):
        return struct.pack(">I", len(data)) + t + data + struct.pack(">I", zlib.crc32(t + data) & 0xffffffff)
    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(bytes(rows), 6)) + chunk(b"IEND", b""))
    _C[n] = png
    return png
def install(g):
    import jarvis_plus11 as P
    P.icon = icon2
    P._CACHE.clear()
