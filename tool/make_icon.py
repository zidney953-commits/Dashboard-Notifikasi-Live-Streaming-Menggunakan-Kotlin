"""Generator ikon & logo MyStreaming (tanpa library tambahan).

Logo (putih di atas gradien biru -> indigo -> ungu):
  - tanda "<" dengan sudut tumpul + segitiga play di dalamnya
  - batang tegak
  - kotak miring besar + 4 ubin kecil; ubin bel & rumah berlubang
    (ikonnya transparan sehingga gradien latar terlihat)

Semua bentuk didefinisikan SEKALI di sini, lalu diekspor ke:
  assets/branding/mystreaming_icon_1024.png   (TikTok Developer, dll.)
  assets/branding/mystreaming_logo_white.svg  (logo vektor putih)
  backend/public/icon.png                     (halaman Terms/Privacy)
  android/.../drawable/ic_launcher_foreground.xml (ikon adaptif Android 8+)
  android/.../mipmap-*/ic_launcher.png        (Android lama)
  web/favicon.png, web/icons/*.png            (web / PWA)
  windows/runner/resources/app_icon.ico       (aplikasi Windows)
  lib/widgets/logo_data.dart                  (logo di dalam aplikasi Flutter)
  web/device_preview.html                     (logo di halaman preview)

Jalankan dari folder project:  python tool/make_icon.py
"""
import math
import os
import re
import struct
import zlib

# ===========================================================================
# 1. GEOMETRI LOGO (koordinat gambar asli, kira-kira kotak 0..900)
# ===========================================================================


def offset_convex(poly, dist):
    """Geser semua sisi poligon cembung ke dalam sejauh `dist`."""
    n = len(poly)
    cx = sum(p[0] for p in poly) / n
    cy = sum(p[1] for p in poly) / n
    lines = []
    for i in range(n):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
        ex, ey = x1 - x0, y1 - y0
        ln = math.hypot(ex, ey)
        nx, ny = -ey / ln, ex / ln
        if (cx - x0) * nx + (cy - y0) * ny < 0:  # pastikan normal ke dalam
            nx, ny = -nx, -ny
        lines.append(((x0 + nx * dist, y0 + ny * dist), (ex, ey), (nx, ny)))
    out = []
    for i in range(n):
        (p1, d1, _), (p2, d2, _) = lines[i - 1], lines[i]
        den = d1[0] * d2[1] - d1[1] * d2[0]
        t = ((p2[0] - p1[0]) * d2[1] - (p2[1] - p1[1]) * d2[0]) / den
        out.append((p1[0] + d1[0] * t, p1[1] + d1[1] * t))
    return out, [l[2] for l in lines]


def rounded(poly, r, seg=8):
    """Poligon cembung dengan sudut membulat berjari-jari r."""
    if r <= 0:
        return list(poly)
    inner, normals = offset_convex(poly, r)
    pts = []
    for k in range(len(inner)):
        n1 = normals[k - 1]
        n2 = normals[k]
        a1 = math.atan2(-n1[1], -n1[0])  # normal ke luar
        a2 = math.atan2(-n2[1], -n2[0])
        da = (a2 - a1 + math.pi) % (2 * math.pi) - math.pi
        for s in range(seg + 1):
            a = a1 + da * s / seg
            pts.append((inner[k][0] + r * math.cos(a), inner[k][1] + r * math.sin(a)))
    return pts


def diamond(cx, cy, side, r):
    d = side / math.sqrt(2)
    return rounded([(cx, cy - d), (cx + d, cy), (cx, cy + d), (cx - d, cy)], r, 6)


def circle(cx, cy, rad, seg=16):
    return [(cx + rad * math.cos(2 * math.pi * i / seg),
             cy + rad * math.sin(2 * math.pi * i / seg)) for i in range(seg)]


def moved(poly, dx, dy, scale=1.0):
    return [(dx + x * scale, dy + y * scale) for x, y in poly]


# --- tanda "<" (dua lengan, sudut tumpul) ---
ARM_UP = rounded([(80, 540), (358, 340), (430, 440), (152, 640)], 34)
ARM_DOWN = rounded([(80, 598), (360, 795), (432, 692), (152, 495)], 34)
# --- segitiga play di dalam "<" ---
TRIANGLE = rounded([(292, 568), (448, 462), (448, 668)], 22)
# --- batang tegak ---
BAR = [(467, 90), (590, 90), (590, 808), (467, 808)]
# --- kotak miring besar kanan atas ---
BLOCK = rounded([(712, 275), (800, 190), (898, 292), (812, 378)], 4)
# --- ubin kecil (belah ketupat membulat) ---
TILE_TOP = diamond(700, 122, 41, 8)
TILE_BELL = diamond(655, 172, 58, 10)
TILE_HOME = diamond(738, 178, 58, 10)
TILE_BOTTOM = diamond(691, 222, 41, 8)

# --- ikon berlubang (relatif terhadap pusat ubin) ---
BELL_BODY = [(0, -17), (6, -16), (10, -12), (12, -5), (12, 4), (17, 10),
             (17, 12), (-17, 12), (-17, 10), (-12, 4), (-12, -5), (-10, -12),
             (-6, -16)]
BELL_CLAPPER = circle(0, 17, 4.2, 12)
HOME_OUTER = [(0, -16), (15, -2), (15, 14), (-15, 14), (-15, -2)]
HOME_INNER = offset_convex(HOME_OUTER, 4.2)[0]

BELL_GLYPH = [moved(BELL_BODY, 655, 170, 1.2), moved(BELL_CLAPPER, 655, 170, 1.2)]
HOME_GLYPH = [moved(HOME_OUTER, 738, 179, 1.2), moved(HOME_INNER, 738, 179, 1.2)]

# Bagian putih (diisi) dan lubang (even-odd: lubang dalam lubang = terisi lagi).
FILLS = [ARM_UP, ARM_DOWN, TRIANGLE, BAR, BLOCK, TILE_TOP, TILE_BELL,
         TILE_HOME, TILE_BOTTOM]
CUTS = [BELL_GLYPH, HOME_GLYPH]
# Untuk SVG/Android: ubin mana yang dilubangi oleh glyph mana.
TILE_CUTS = {id(TILE_BELL): BELL_GLYPH, id(TILE_HOME): HOME_GLYPH}

ALL = [p for s in FILLS for p in s]
MIN_X, MAX_X = min(p[0] for p in ALL), max(p[0] for p in ALL)
MIN_Y, MAX_Y = min(p[1] for p in ALL), max(p[1] for p in ALL)
LOGO_W, LOGO_H = MAX_X - MIN_X, MAX_Y - MIN_Y
LOGO_CX, LOGO_CY = (MIN_X + MAX_X) / 2, (MIN_Y + MAX_Y) / 2

BLUE = (0x25, 0x63, 0xEB)
INDIGO = (0x4F, 0x46, 0xE5)
PURPLE = (0x7C, 0x3A, 0xED)

# ===========================================================================
# 2. RASTER (PNG / ICO)
# ===========================================================================


def sd_polygon(px, py, v):
    d = (px - v[0][0]) ** 2 + (py - v[0][1]) ** 2
    s = 1.0
    j = len(v) - 1
    for i in range(len(v)):
        ex, ey = v[j][0] - v[i][0], v[j][1] - v[i][1]
        wx, wy = px - v[i][0], py - v[i][1]
        t = max(0.0, min(1.0, (wx * ex + wy * ey) / (ex * ex + ey * ey)))
        bx, by = wx - ex * t, wy - ey * t
        d = min(d, bx * bx + by * by)
        c1 = py >= v[i][1]
        c2 = py < v[j][1]
        c3 = ex * wy > ey * wx
        if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
            s = -s
        j = i
    return s * math.sqrt(d)


class Shape:
    def __init__(self, pts):
        self.pts = pts
        self.x0 = min(p[0] for p in pts)
        self.x1 = max(p[0] for p in pts)
        self.y0 = min(p[1] for p in pts)
        self.y1 = max(p[1] for p in pts)

    def cov(self, px, py, pad=1.0):
        if px < self.x0 - pad or px > self.x1 + pad or py < self.y0 - pad or py > self.y1 + pad:
            return 0.0
        return max(0.0, min(1.0, 0.5 - sd_polygon(px, py, self.pts)))


def background(x, y, size):
    t = (x + y) / (2 * size)
    if t < 0.5:
        k = t / 0.5
        col = [BLUE[i] + (INDIGO[i] - BLUE[i]) * k for i in range(3)]
    else:
        k = (t - 0.5) / 0.5
        col = [INDIGO[i] + (PURPLE[i] - INDIGO[i]) * k for i in range(3)]
    d = math.hypot(x - size * 0.22, y - size * 0.18) / (size * 0.75)
    glow = max(0.0, 1 - d) ** 2 * 0.22
    return [c + (255 - c) * glow for c in col]


def render(size, logo_frac=0.6, corner=0.0):
    scale = size * logo_frac / max(LOGO_W, LOGO_H)
    ox = size / 2 - LOGO_CX * scale
    oy = size / 2 - LOGO_CY * scale
    tf = lambda poly: Shape(moved(poly, ox, oy, scale))
    fills = [tf(p) for p in FILLS]
    cuts = [[tf(p) for p in group] for group in CUTS]
    shadow = max(1.0, size * 0.010)
    bx0, bx1 = ox + MIN_X * scale - 2, ox + MAX_X * scale + 2
    by0, by1 = oy + MIN_Y * scale - 2, oy + MAX_Y * scale + 2 + shadow
    rad = corner * size

    rows = []
    for y in range(size):
        row = bytearray([0])
        py = y + 0.5
        for x in range(size):
            px = x + 0.5
            r, g, b = background(px, py, size)
            a = 0.0
            if bx0 <= px <= bx1 and by0 <= py <= by1:
                for f in fills:
                    c = f.cov(px, py)
                    if c > a:
                        a = c
                        if a >= 1:
                            break
                if a > 0:
                    for group in cuts:
                        cc = 0.0
                        for s in group:  # even-odd
                            ci = s.cov(px, py)
                            cc = cc + ci - 2 * cc * ci
                        a *= 1 - cc
                if a < 1:
                    sh = 0.0
                    for f in fills:
                        sh = max(sh, f.cov(px, py - shadow, pad=1.0))
                    sh *= 0.16 * (1 - a)
                    r, g, b = r * (1 - sh), g * (1 - sh), b * (1 - sh)
            r += (255 - r) * a
            g += (255 - g) * a
            b += (255 - b) * a
            alpha = 1.0
            if rad > 0:
                qx = max(abs(px - size / 2) - (size / 2 - rad), 0)
                qy = max(abs(py - size / 2) - (size / 2 - rad), 0)
                alpha = max(0.0, min(1.0, 0.5 - (math.hypot(qx, qy) - rad)))
            row += bytes((int(r + 0.5), int(g + 0.5), int(b + 0.5),
                          int(alpha * 255 + 0.5)))
        rows.append(bytes(row))
    return b"".join(rows)


def png_bytes(size, raw):
    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


# ===========================================================================
# 3. VEKTOR (SVG, Android, Dart)
# ===========================================================================


def path_d(poly, tf):
    pts = [tf(p) for p in poly]
    return ("M" + " L".join(f"{x:.2f},{y:.2f}" for x, y in pts) + " Z")


def vector_paths(tf):
    """[(d, even_odd)] — ubin berlubang digabung dengan glyph-nya."""
    out = []
    for poly in FILLS:
        cut = TILE_CUTS.get(id(poly))
        d = path_d(poly, tf)
        if cut:
            d += " " + " ".join(path_d(c, tf) for c in cut)
        out.append((d, bool(cut)))
    return out


def save_svg(path):
    tf = lambda p: (p[0], p[1])
    eo_attr = ' fill-rule="evenodd"'
    body = "".join(
        '<path d="' + d + '"' + (eo_attr if eo else "") + "/>"
        for d, eo in vector_paths(tf))
    pad = 20
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{MIN_X - pad:.0f} '
           f'{MIN_Y - pad:.0f} {LOGO_W + 2 * pad:.0f} {LOGO_H + 2 * pad:.0f}" '
           f'fill="#fff">{body}</svg>\n')
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)
    print("  ", os.path.relpath(path, ROOT))
    return svg


def save_android_vector(path):
    # Logo diskalakan ke area aman ikon adaptif (66dp dari 108dp).
    s = 52 / max(LOGO_W, LOGO_H)
    tf = lambda p: (54 + (p[0] - LOGO_CX) * s, 54 + (p[1] - LOGO_CY) * s)
    items = "".join(
        f'\n    <path\n        android:fillColor="#FFFFFF"'
        + ('\n        android:fillType="evenOdd"' if eo else "")
        + f'\n        android:pathData="{d}" />'
        for d, eo in vector_paths(tf))
    xml = ('<?xml version="1.0" encoding="utf-8"?>\n'
           '<!-- Logo MyStreaming (putih). DIBUAT OTOMATIS oleh tool/make_icon.py -->\n'
           '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
           '    android:width="108dp"\n    android:height="108dp"\n'
           '    android:viewportWidth="108"\n    android:viewportHeight="108">'
           + items + "\n</vector>\n")
    with open(path, "w", encoding="utf-8") as f:
        f.write(xml)
    print("  ", os.path.relpath(path, ROOT))


def save_dart(path):
    def lst(poly):
        return "[" + ", ".join(f"Offset({x:.1f}, {y:.1f})" for x, y in poly) + "]"

    fills = ",\n  ".join(lst(p) for p in FILLS)
    cuts = ",\n  ".join("[" + ", ".join(lst(p) for p in g) + "]" for g in CUTS)
    dart = f"""// DIBUAT OTOMATIS oleh tool/make_icon.py — jangan diedit manual.
import 'dart:ui';

/// Kotak pembatas logo (koordinat asli).
const Rect logoBounds = Rect.fromLTRB({MIN_X:.1f}, {MIN_Y:.1f}, {MAX_X:.1f}, {MAX_Y:.1f});

/// Bagian logo yang diisi warna.
const List<List<Offset>> logoFills = [
  {fills},
];

/// Lubang (aturan even-odd per grup): ikon bel & rumah.
const List<List<List<Offset>>> logoCuts = [
  {cuts},
];
"""
    with open(path, "w", encoding="utf-8") as f:
        f.write(dart)
    print("  ", os.path.relpath(path, ROOT))


def update_preview_logo(path, svg):
    if not os.path.exists(path):
        return
    html = open(path, encoding="utf-8").read()
    inline = svg.strip().replace('xmlns="http://www.w3.org/2000/svg" ', "")
    new = re.sub(r'(<div class="logo">).*?(</div>)',
                 lambda m: m.group(1) + inline + m.group(2), html, count=1,
                 flags=re.S)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("  ", os.path.relpath(path, ROOT), "(logo diperbarui)")


# ===========================================================================
# 4. OUTPUT
# ===========================================================================
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def save_png(path, size, **kw):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png_bytes(size, render(size, **kw)))
    print("  ", os.path.relpath(path, ROOT), f"({size}x{size})")


def save_ico(path, sizes, **kw):
    images = [(s, png_bytes(s, render(s, **kw))) for s in sizes]
    header = struct.pack("<HHH", 0, 1, len(images))
    offset = 6 + 16 * len(images)
    entries, blobs = b"", b""
    for s, data in images:
        entries += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32,
                               len(data), offset)
        blobs += data
        offset += len(data)
    with open(path, "wb") as f:
        f.write(header + entries + blobs)
    print("  ", os.path.relpath(path, ROOT), f"(ICO {sizes})")


if __name__ == "__main__":
    j = lambda *p: os.path.join(ROOT, *p)
    print("Membuat logo & ikon MyStreaming:")
    svg = save_svg(j("assets", "branding", "mystreaming_logo_white.svg"))
    save_dart(j("lib", "widgets", "logo_data.dart"))
    res = j("android", "app", "src", "main", "res")
    save_android_vector(os.path.join(res, "drawable", "ic_launcher_foreground.xml"))
    update_preview_logo(j("web", "device_preview.html"), svg)

    save_png(j("assets", "branding", "mystreaming_icon_1024.png"), 1024)
    save_png(j("backend", "public", "icon.png"), 256)
    for folder, s in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                      ("xxhdpi", 144), ("xxxhdpi", 192)]:
        save_png(os.path.join(res, f"mipmap-{folder}", "ic_launcher.png"),
                 s, corner=0.22)
    save_png(j("web", "favicon.png"), 64, corner=0.22, logo_frac=0.7)
    save_png(j("web", "icons", "Icon-192.png"), 192, corner=0.22)
    save_png(j("web", "icons", "Icon-512.png"), 512, corner=0.22)
    save_png(j("web", "icons", "Icon-maskable-192.png"), 192, logo_frac=0.5)
    save_png(j("web", "icons", "Icon-maskable-512.png"), 512, logo_frac=0.5)
    ico = j("windows", "runner", "resources", "app_icon.ico")
    if os.path.isdir(os.path.dirname(ico)):
        save_ico(ico, [16, 32, 48, 256], corner=0.22, logo_frac=0.7)
    print("Selesai.")
