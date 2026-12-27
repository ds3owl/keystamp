"""Microsoft Store 등록정보에 올릴 그림을 만든다: dist/store/1-hero.png, 2-keys.png, 3-settings.png (1920x1080) 와 logo-300.png.
설정 창 그림은 사이트의 것(docs/media, tools/site_shots.py 가 만든다)을 쓴다. 사용: store_shots.py"""
import os, shutil
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MEDIA = os.path.join(ROOT, 'docs', 'media'); OUT = os.path.join(ROOT, 'dist', 'store')
F = 'C:/Windows/Fonts/'
W, H, S = 1920, 1080, 2
BG, INK, MUTED, CARD, LINE, ACCENT, PRESS = '#fbfbfd', '#1d1d1f', '#6e6e73', '#ffffff', '#e5e5ea', '#0a66d6', '#e8f0fc'


def font(name, px): return ImageFont.truetype(F + name, px * S)


def canvas():
    im = Image.new('RGB', (W * S, H * S), BG); return im, ImageDraw.Draw(im)


def center(d, cx, y, text, f, fill):
    l, t, r, b = d.textbbox((0, 0), text, font=f)
    d.text((cx * S - (r - l) / 2 - l, y * S), text, font=f, fill=fill)


def box(d, x, y, w, h, rad, fill, edge=LINE, t=2):
    d.rounded_rectangle([x * S, y * S, (x + w) * S, (y + h) * S], radius=rad * S, fill=edge)
    d.rounded_rectangle([(x + t) * S, (y + t) * S, (x + w - t) * S, (y + h - t) * S], radius=(rad - t) * S, fill=fill)


def key(d, x, y, w, h, label, f):
    box(d, x, y + 5, w, h + 3, 22, PRESS, LINE, 3)          # 눌린 키
    l, t, r, b = d.textbbox((0, 0), label, font=f)
    d.text(((x + w / 2) * S - (r - l) / 2 - l, (y + 5 + (h + 3) / 2) * S - (b - t) / 2 - t), label, font=f, fill=INK)


def save(im, name): im.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)


def hero():
    im, d = canvas()
    center(d, W / 2, 150, 'Keystamp', font('segoeuib.ttf', 190), INK)
    center(d, W / 2, 410, 'Type saved text with one key.', font('segoeui.ttf', 62), MUTED)
    fw, fh, fx, fy = 820, 120, (W - 820) / 2, 590
    box(d, fx, fy, fw, fh, 24, CARD, LINE, 3)
    mono = font('consola.ttf', 58); text = 'P123456789012'
    l, t, r, b = d.textbbox((0, 0), text, font=mono)
    tx = (fx + 44) * S; ty = (fy + fh / 2) * S - (b - t) / 2 - t
    d.text((tx, ty), text, font=mono, fill=INK)
    d.rectangle([tx + r + 8 * S, (fy + 30) * S, tx + r + 13 * S, (fy + fh - 30) * S], fill=ACCENT)
    kf = font('seguisb.ttf', 46); kh = 128; w1, w2, gap = 330, 150, 90
    x0 = (W - (w1 + gap + w2)) / 2; ky = 780
    key(d, x0, ky, w1, kh, 'Caps Lock', kf)
    center(d, x0 + w1 + gap / 2, ky + 34, '+', font('segoeui.ttf', 56), MUTED)
    key(d, x0 + w1 + gap, ky, w2, kh, 'P', kf)
    save(im, '1-hero.png')


def wrap(d, text, f, width):
    lines, cur = [], ''
    for word in text.split():
        test = (cur + ' ' + word).strip()
        if d.textlength(test, font=f) <= width * S: cur = test
        else: lines.append(cur); cur = word
    return lines + [cur]


def side(name, shot, title, points):
    """왼쪽에 글, 오른쪽에 설정 창 그림."""
    im, d = canvas()
    win = Image.open(os.path.join(MEDIA, shot)).convert('RGB')
    hh = 900; ww = round(win.width * hh / win.height)
    x = W - 200 - ww; y = (H - hh) // 2
    box(d, x - 3, y - 3, ww + 6, hh + 6, 14, CARD, LINE, 3)
    win = win.resize((ww * S, hh * S), Image.LANCZOS)
    mask = Image.new('L', win.size, 0); ImageDraw.Draw(mask).rounded_rectangle([0, 0, win.width, win.height], radius=11 * S, fill=255)
    im.paste(win, (x * S, y * S), mask)
    tw = x - 200 - 110; tf = font('segoeuib.ttf', 84); pf = font('segoeui.ttf', 40)
    head = wrap(d, title, tf, tw); body = [wrap(d, p, pf, tw - 44) for p in points]
    total = len(head) * 104 + 40 + sum(len(b) * 58 + 26 for b in body) - 26
    ty = (H - total) / 2
    for line in head:
        d.text((200 * S, ty * S), line, font=tf, fill=INK); ty += 104
    ty += 40
    for b in body:
        d.ellipse([206 * S, (ty + 24) * S, 218 * S, (ty + 36) * S], fill=MUTED)
        for line in b:
            d.text((244 * S, ty * S), line, font=pf, fill=MUTED); ty += 58
        ty += 26
    save(im, name)


os.makedirs(OUT, exist_ok=True)
hero()
side('2-keys.png', 'app-keys.png', 'Put text on almost any key.',
     ['Click Choose key and press the key you want.', 'You choose the key to hold, too.', 'Saved text is encrypted and stays on your PC.'])
side('3-settings.png', 'app-settings.png', 'Long press that stays out of your way.',
     ['While you type, keys are not delayed.', 'Skipped in games and in programs you list.', 'Change the time, or turn long press off.'])
shutil.copyfile(os.path.join(ROOT, 'msix', 'Assets', 'StoreLogo-300.png'), os.path.join(OUT, 'logo-300.png'))
print(sorted(os.listdir(OUT)))
