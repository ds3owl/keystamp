# 빠른입력 아이콘 후보를 그린다. 사용: python make_icons.py <out dir>
# 모든 치수를 크기마다 정수 픽셀로 잡아서 작은 크기에서도 선이 번지지 않게 한다.
import sys, os
from PIL import Image, ImageDraw

OUT = sys.argv[1]
SS = 8
SIZES = [16, 20, 24, 32, 40, 48, 64, 128, 256]

COLORS = {
    "dark":  dict(tile="#1d1d1f", edge="#55555a", face="#3a3a3c", side="#1d1d1f", ink="#ffffff"),
    "light": dict(tile="#ffffff", edge="#b9b9bf", face="#ffffff", side="#dcdce1", ink="#1d1d1f"),
    "blue":  dict(tile="#0a66d6", edge=None,      face="#3d8ae6", side="#0a66d6", ink="#ffffff"),
}


def r(v, lo=1):
    return max(lo, int(v + 0.5))


class Pen:
    def __init__(self, n):
        self.n = n
        self.im = Image.new("RGBA", (n * SS, n * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def box(self, x, y, w, h, rad, fill):          # 정수 픽셀 상자
        self.d.rounded_rectangle([x * SS, y * SS, (x + w) * SS - 1, (y + h) * SS - 1],
                                 radius=min(rad * SS, w * SS / 2, h * SS / 2), fill=fill)

    def dot(self, x, y, d, fill):
        if d <= 2:
            self.box(x, y, d, d, 0.45, fill)
        else:
            self.d.ellipse([x * SS, y * SS, (x + d) * SS - 1, (y + d) * SS - 1], fill=fill)

    def done(self):
        return self.im.resize((self.n, self.n), Image.LANCZOS)


def tile(p, c, fill=None):
    n = p.n
    m = r(n / 16)
    rad = r(n * 0.2)
    fill = fill or c["tile"]
    if c["edge"]:
        t = r(n / 32)
        p.box(m, m, n - 2 * m, n - 2 * m, rad, c["edge"])
        p.box(m + t, m + t, n - 2 * m - 2 * t, n - 2 * m - 2 * t, rad - t, fill)
    else:
        p.box(m, m, n - 2 * m, n - 2 * m, rad, fill)
    return m


def same_parity(v, ref):
    return v if (v - ref) % 2 == 0 else v + 1


def shape_dots(p, c):                    # A: 가려진 글 + 커서
    n = p.n
    m = tile(p, c)
    d = r(n * 0.125, 2); g = r(n * 0.055); w = r(n * 0.085); cg = r(n * 0.07)
    total = 3 * d + 2 * g + cg + w
    x = m + (n - 2 * m - total) // 2
    y = (n - d) // 2
    for i in range(3):
        p.dot(x + i * (d + g), y, d, c["ink"])
    h = same_parity(r(n * 0.5), d)
    p.box(x + 3 * d + 2 * g + cg, (n - h) // 2, w, h, w * 0.45 if w > 1 else 0, c["ink"])


def keycap(p, c):
    n = p.n
    m = tile(p, c, c["side"])
    fx = m + r(n * 0.125, 2); fw = n - 2 * fx
    fy = m + r(n * 0.08); fh = n - m - r(n * 0.2, 3) - fy
    rad = r(n * 0.12)
    if c["edge"] and c["face"] == c["tile"] == "#ffffff":
        t = r(n / 32)
        p.box(fx, fy, fw, fh, rad, c["edge"])
        p.box(fx + t, fy + t, fw - 2 * t, fh - 2 * t, rad - t, c["face"])
    else:
        p.box(fx, fy, fw, fh, rad, c["face"])
    return fx, fy, fw, fh


def shape_key_caret(p, c):               # B: 키 위에 커서
    n = p.n
    fx, fy, fw, fh = keycap(p, c)
    w = same_parity(r(n * 0.085, 2), fw)
    h = same_parity(r(n * 0.34), fh)
    p.box(fx + (fw - w) // 2, fy + (fh - h) // 2, w, h, w * 0.45, c["ink"])


def shape_key_dots(p, c):                # C: 키 위에 점 세 개
    n = p.n
    fx, fy, fw, fh = keycap(p, c)
    d = same_parity(r(n * 0.1, 2), fh); g = r(n * 0.06)
    total = 3 * d + 2 * g
    if (fw - total) % 2:
        g += 0
    x = fx + (fw - total) // 2
    for i in range(3):
        p.dot(x + i * (d + g), fy + (fh - d) // 2, d, c["ink"])


def shape_lines(p, c):                   # D: 글 두 줄 + 커서
    n = p.n
    m = tile(p, c)
    t = r(n * 0.11, 2)
    pad = r(n * 0.14, 2)
    x0 = m + pad; full = n - 2 * x0
    gapy = r(n * 0.16, 3)
    y1 = n // 2 - gapy // 2 - t - r(n * 0.02, 0) if False else (n - (2 * t + gapy)) // 2 - r(n * 0.03, 0)
    y2 = y1 + t + gapy
    p.box(x0, y1, full, t, t * 0.5, c["ink"])
    short = r(full * 0.5)
    p.box(x0, y2, short, t, t * 0.5, c["ink"])
    w = r(n * 0.085); cg = r(n * 0.1)
    h = same_parity(r(n * 0.36), t)
    cy = y2 + t // 2
    p.box(x0 + short + cg, cy - h // 2, w, h, w * 0.45 if w > 1 else 0, c["ink"])


SHAPES = {"A": shape_dots, "B": shape_key_caret, "C": shape_key_dots, "D": shape_lines}


def render(shape, color, size):
    p = Pen(size)
    SHAPES[shape](p, COLORS[color])
    return p.done()


def main():
    os.makedirs(OUT, exist_ok=True)
    for s in SHAPES:
        for col in COLORS:
            ims = {n: render(s, col, n) for n in SIZES}
            for n in (16, 20, 24, 32, 48, 64, 256):
                ims[n].save(os.path.join(OUT, f"{s}_{col}_{n}.png"))
            ims[256].save(os.path.join(OUT, f"{s}_{col}.ico"), sizes=[(n, n) for n in SIZES],
                          append_images=[ims[n] for n in SIZES if n != 256])
    names = [(s, col) for s in SHAPES for col in COLORS]
    W = 20 + 140 + 110 + 62 + 78 + 94 + 150
    sheet = Image.new("RGB", (W * 2, 20 + len(names) * 140), "#f3f3f3")
    for half, bg in ((0, "#f3f3f3"), (1, "#202020")):
        ImageDraw.Draw(sheet).rectangle([half * W, 0, half * W + W, sheet.height], fill=bg)
        for i, (s, col) in enumerate(names):
            y = 20 + i * 140
            x = half * W + 20
            big = render(s, col, 16).resize((128, 128), Image.NEAREST)
            sheet.paste(big, (x, y), big); x += 140
            big = render(s, col, 24).resize((96, 96), Image.NEAREST)
            sheet.paste(big, (x, y + 16), big); x += 110
            for n in (32, 48, 64):
                im = render(s, col, n)
                sheet.paste(im, (x, y + (128 - n) // 2), im); x += n + 30
            im = render(s, col, 128)
            sheet.paste(im, (x, y), im)
    sheet.save(os.path.join(OUT, "sheet.png"))
    print("ok", len(names))


main()
