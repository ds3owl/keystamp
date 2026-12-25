"""사이트(docs/media)의 대표 그림 og.png 와 탭 아이콘 icon.png 를 만든다. 사용: site_assets.py"""
import os
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'docs', 'media')
F = 'C:/Windows/Fonts/'
S = 2                                   # 두 배로 그린 뒤 줄여서 모서리를 매끈하게 한다
BG, INK, MUTED, CARD, LINE, ACCENT, PRESS = '#fbfbfd', '#1d1d1f', '#6e6e73', '#ffffff', '#e5e5ea', '#0a66d6', '#e8f0fc'


def font(name, px): return ImageFont.truetype(F + name, px * S)


def center(d, cx, y, text, f, fill):
    l, t, r, b = d.textbbox((0, 0), text, font=f)
    d.text((cx * S - (r - l) / 2 - l, y * S), text, font=f, fill=fill)


def key(d, x, y, w, h, label, f, down=False):
    """키 하나. 눌린 키는 아래 두께가 줄고 바탕이 옅은 파랑이다."""
    lip = 2 if down else 6
    yy = y + (4 if down else 0)
    d.rounded_rectangle([x * S, yy * S, (x + w) * S, (yy + h + lip) * S], radius=16 * S, fill=LINE)
    d.rounded_rectangle([(x + 2) * S, (yy + 2) * S, (x + w - 2) * S, (yy + h) * S], radius=14 * S, fill=PRESS if down else CARD)
    l, t, r, b = d.textbbox((0, 0), label, font=f)
    d.text(((x + w / 2) * S - (r - l) / 2 - l, (yy + h / 2 + 1) * S - (b - t) / 2 - t), label, font=f, fill=INK)


def og():
    W, H = 1200, 630
    im = Image.new('RGB', (W * S, H * S), BG); d = ImageDraw.Draw(im)
    center(d, W / 2, 70, 'Keystamp', font('segoeuib.ttf', 124), INK)
    center(d, W / 2, 236, 'Type saved text with one key.', font('segoeui.ttf', 40), MUTED)
    # 글이 적힌 칸
    fw, fh, fx, fy = 520, 76, (W - 520) / 2, 348
    d.rounded_rectangle([fx * S, fy * S, (fx + fw) * S, (fy + fh) * S], radius=16 * S, fill=LINE)
    d.rounded_rectangle([(fx + 2) * S, (fy + 2) * S, (fx + fw - 2) * S, (fy + fh - 2) * S], radius=14 * S, fill=CARD)
    mono = font('consola.ttf', 36); text = 'P123456789012'
    l, t, r, b = d.textbbox((0, 0), text, font=mono)
    tx = (fx + 28) * S; ty = (fy + fh / 2) * S - (b - t) / 2 - t
    d.text((tx, ty), text, font=mono, fill=INK)
    d.rectangle([tx + r + 5 * S, (fy + 20) * S, tx + r + 8 * S, (fy + fh - 20) * S], fill=ACCENT)
    # 키 둘: Caps Lock 을 누른 채 P
    kf = font('seguisb.ttf', 30); kh = 84; w1, w2, gap = 216, 96, 56
    x0 = (W - (w1 + gap + w2)) / 2; ky = 466
    key(d, x0, ky, w1, kh, 'Caps Lock', kf, down=True)
    center(d, x0 + w1 + gap / 2, ky + 20, '+', font('segoeui.ttf', 36), MUTED)
    key(d, x0 + w1 + gap, ky, w2, kh, 'P', kf, down=True)
    im.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, 'og.png'), optimize=True)


def icon():
    ico = Image.open(os.path.join(ROOT, 'Keystamp.ico'))
    ico.size = max(ico.info['sizes'])                       # 가장 큰 그림(256)
    ico.load(); ico.convert('RGBA').resize((192, 192), Image.LANCZOS).save(os.path.join(OUT, 'icon.png'), optimize=True)


os.makedirs(OUT, exist_ok=True); og(); icon(); print('ok')
