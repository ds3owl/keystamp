"""'키 고르기'의 판단을 키보드 없이 시험한다. desk.py 가 보이지 않는 데스크톱에서 돌린다.
pick_inc.ahk 가 키보드를 지켜보는 부분을 가짜로 바꾸므로, 키를 보내지도 받지도 않는다. 쓰는 사람이 타자를 치는 중에도 돌릴 수 있다.
'이 키를 눌렀다', '뗐다'는 창 메시지로 알려 준다. 진짜 키 신호로 하는 시험은 capture_test.py 이다.
사용: pick_test.py <exe> <ahk> <결과 파일>"""
import ctypes as C, ctypes.wintypes as W, os, shutil, subprocess, sys, time, traceback
exe, script, outp = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3]
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'td_pick'); LOG = os.path.join(HERE, 'pick_log.txt'); INC = os.path.join(HERE, 'pick_inc.ahk')
INI = os.path.join(D, 'settings.ini')
FN = 'Fn 키는 고를 수 없습니다. Fn은 키보드 안에서만 처리되어 윈도우에 신호가 오지 않습니다.'
NONE, PICK, BUSY = '아직 고르지 않음', '키 고르기', '키를 누르세요'
ONE = '키를 하나만 눌렀다 떼 주세요. 고르기를 그만두었습니다.'
NOSIG = '키 신호를 받지 못했습니다. ' + FN
TEXTKEY = '글자, 숫자, 기호 키와 스페이스는 누르고 있을 키로 고를 수 없습니다. 다른 키를 골라 주세요.'
# 키 번호와 위치 번호 (실제 자판의 값. 키를 보내는 것이 아니라 알려 주기만 한다)
CAPS, ESC, ENTER, BACK, LSHIFT, LCTRL, RALT = (0x14, 0x3A), (0x1B, 0x01), (0x0D, 0x1C), (0x08, 0x0E), (0xA0, 0x2A), (0xA2, 0x1D), (0xA5, 0x138)
LOST, LONG = 'A의 원래 단축키 대신 내용이 써집니다.', ' G의 원래 기능은 못 바꾸니 길게 눌러 주세요.'
LWIN, KS, KG, KJ = (0x5B, 0x15B), (0x53, 0x1F), (0x47, 0x22), (0x4A, 0x24)
STAYS = '왼쪽 Windows 키 + %s의 원래 기능(%s)은 바꾸지 못합니다. %s에 넣은 내용은 길게 눌러서 써 주세요.'
KA, KL, K1, SEMI, SPACE, NUM1, F9, F12, MUTE = (0x41, 0x1E), (0x4C, 0x26), (0x31, 0x02), (0xBA, 0x27), (0x20, 0x39), (0x61, 0x4F), (0x78, 0x43), (0x7B, 0x58), (0xAD, 0)
out = open(outp, 'w', encoding='utf-8')
u = C.WinDLL('user32', use_last_error=True)
u.FindWindowW.restype = W.HWND
u.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]; u.SendMessageW.restype = C.c_ssize_t
u.PostMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]
CB = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
res = []


def say(*a):
    out.write(' '.join(str(x) for x in a) + '\n'); out.flush()


def ck(n, ok, got=''):
    res.append(bool(ok)); say('통과' if ok else '실패', n, '' if ok else repr(got))


def wtext(h):
    b = C.create_unicode_buffer(600); u.SendMessageW(W.HWND(h), 0x0D, 600, C.cast(b, C.c_void_p)); return b.value


def settext(h, x):
    u.SendMessageW(W.HWND(h), 0x0C, 0, C.cast(C.create_unicode_buffer(x), C.c_void_p))


def cls(h):
    b = C.create_unicode_buffer(80); u.GetClassNameW(W.HWND(h), b, 80); return b.value


def title(h):
    b = C.create_unicode_buffer(400); u.GetWindowTextW(W.HWND(h), b, 400); return b.value


def entry():
    h = u.FindWindowW('AutoHotkeyGUI', 'Keystamp'); return h if h and u.IsWindowVisible(W.HWND(h)) else 0


def errors():
    L = []
    def en(h, l): L.append(h); return True
    u.EnumWindows(CB(en), 0)
    return [title(h) for h in L if cls(h) == '#32770' and u.IsWindowVisible(W.HWND(h)) and 'Keystamp.ahk' in title(h)]


def read(path):
    try: return open(path, encoding='utf-8-sig').read().splitlines()
    except OSError: return []


def ini(k):
    try: raw = open(INI, 'rb').read()
    except OSError: return None
    txt = raw.decode('utf-16') if raw[:2] in (b'\xff\xfe', b'\xfe\xff') else raw.decode('utf-8', 'replace')
    for line in txt.splitlines():
        if line.strip().lower().startswith(k.lower() + '='): return line.split('=', 1)[1].strip()
    return None


APP = 'Keystamp'


def answer(yes):
    d = 0; lim = time.time() + 3
    while not d and time.time() < lim:
        time.sleep(.1); d = u.FindWindowW('#32770', APP)
    if d: u.PostMessageW(W.HWND(d), 0x111, 6 if yes else 7, None); time.sleep(.6)
    return bool(d)


class Win:
    def __init__(s, w):
        s.w = w; k = []
        def en(h, l): k.append((cls(h), h, wtext(h))); return True
        u.EnumChildWindows(W.HWND(w), CB(en), 0)
        s.st = [h for c, h, t in k if c == 'Static']; s.ed = [h for c, h, t in k if c == 'Edit']
        s.bt = {t: h for c, h, t in k if c == 'Button'}
        s.pickh, s.picki = [h for c, h, t in k if c == 'Button' and t == PICK][:2]
    key = property(lambda s: wtext(s.st[1])); note = property(lambda s: wtext(s.st[2])); cur = property(lambda s: wtext(s.st[6]))
    status = property(lambda s: wtext(s.st[-1]))
    warns = property(lambda s: tuple(bool(u.IsWindowVisible(W.HWND(s.st[i]))) for i in (-3, -2)))     # 주의 그림: 누르고 있을 키의 안내 앞, 상태 줄 앞

    def click(s, h, wait=.4):
        u.PostMessageW(W.HWND(h), 0xF5, 0, None); time.sleep(wait)

    def down(s, k): u.PostMessageW(W.HWND(s.w), 0x8001, k[0] | 0x10000, C.c_void_p(k[1])); time.sleep(.08)
    def up(s, k): u.PostMessageW(W.HWND(s.w), 0x8001, k[0], C.c_void_p(k[1])); time.sleep(.08)
    def cmd(s, n, k=(0, 0)): u.PostMessageW(W.HWND(s.w), 0x8002, n, C.c_void_p(k[1])); time.sleep(.25)

    def pick(s, h, *steps):
        """키 고르기를 누르고, 기다리는 상태인 것을 확인한 뒤 키를 알려 준다. steps: ('d' 또는 'u', 키) 들. 끝나서 단추가 돌아왔는지를 돌려준다."""
        s.click(h)
        if wtext(h) != BUSY:
            return False
        for how, k in steps:
            (s.down if how == 'd' else s.up)(k)
        time.sleep(.3)
        return wtext(h) == PICK and bool(u.IsWindowEnabled(W.HWND(h)))

    def state(s):
        n = len(read(LOG)); s.cmd(2)
        got = [x for x in read(LOG)[n:] if x.startswith('State|')]
        return got[-1].split('|')[1:] if got else None

    def combo(s, k):
        """누르고 있을 키를 누른 채 k 를 눌렀을 때 써 넣으려 한 것들."""
        n = len(read(LOG)); s.cmd(3, k); time.sleep(.3)
        return [x for x in read(LOG)[n:] if x.startswith('SendText|')]


press = lambda k: (('d', k), ('u', k))
pr = None
try:
    if os.path.exists(LOG): os.remove(LOG)
    shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
    open(INI, 'w', encoding='utf-16').write('[General]\nAutoStart=0\nLang=ko\n')
    pr = subprocess.Popen([exe, '/include', INC, script, D], env=dict(os.environ, QI_TEST_OUT=LOG))
    lim = time.time() + 15
    while not entry() and time.time() < lim: time.sleep(.3)
    w = entry()
    ck('설정 창이 열림', w and not errors(), (w, errors()))
    g = Win(w)

    # --- 누르고 있을 키 고르기
    g.click(g.pickh)
    ck('키 고르기를 누르면 기다리는 상태가 되고 안내가 나옴', wtext(g.pickh) == BUSY and not u.IsWindowEnabled(W.HWND(g.pickh))
       and g.note == '누르고 있을 키를 한 번 눌렀다 떼 주세요. Esc 키를 누르면 취소합니다.', (wtext(g.pickh), g.note))
    ck('기다리는 동안에는 단축키를 꺼 둠 (지금 쓰는 키도 다시 고를 수 있게)', (g.state() or [''])[0] == '1', g.state())
    g.click(g.picki)
    ck('기다리는 동안 다른 키 고르기 단추는 듣지 않음', wtext(g.picki) == PICK and wtext(g.pickh) == BUSY, (wtext(g.picki), wtext(g.pickh)))
    g.down(CAPS); g.down(CAPS); time.sleep(.2)
    ck('누르고만 있을 때는 아직 정하지 않음 (반복 신호가 와도)', wtext(g.pickh) == BUSY and ini('Key') is None, (wtext(g.pickh), ini('Key')))
    g.up(CAPS); time.sleep(.3)
    ck('떼면 그 키로 정하고 설정에 적음', wtext(g.pickh) == PICK and u.IsWindowEnabled(W.HWND(g.pickh)) and ini('Key') == 'vk14sc03A'
       and g.key == 'Caps Lock' and g.note == FN, (wtext(g.pickh), ini('Key'), g.key, g.note))
    ck('고르기가 끝나면 단축키를 다시 켬', (g.state() or [''])[0] == '0', g.state())
    ok = g.pick(g.pickh, ('d', LCTRL), ('d', KA), ('u', KA), ('u', LCTRL))
    ck('두 키를 함께 누르면 그만두고 알림 (고른 키는 그대로)', ok and g.note == ONE and ini('Key') == 'vk14sc03A' and g.key == 'Caps Lock', (ok, g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(ESC))
    ck('Esc 를 누르면 그만둠 (고른 키는 그대로)', ok and g.note == FN and ini('Key') == 'vk14sc03A', (ok, g.note, ini('Key')))
    g.click(g.pickh); busy = wtext(g.pickh) == BUSY; g.cmd(7); time.sleep(.3)
    ck('고르는 중에 이 프로그램의 메뉴가 열리면 그만둠 (메뉴에서 키가 듣게)', busy and wtext(g.pickh) == PICK and u.IsWindowEnabled(W.HWND(g.pickh))
       and g.note == FN and ini('Key') == 'vk14sc03A' and (g.state() or [''])[0] == '0', (busy, wtext(g.pickh), g.note, ini('Key'), g.state()))
    g.cmd(8, F12)
    ok = g.pick(g.pickh, ('d', F12), ('d', CAPS), ('u', CAPS))
    kept = (g.state() or ['', '', '', ''])[3]
    ck('함께 눌러 내용을 쓴 키를 아직 누르고 있으면, 그 반복 신호는 세지 않음', ok and g.note == FN and ini('Key') == 'vk14sc03A' and kept == '1', (ok, g.note, ini('Key'), kept))
    ok = g.pick(g.pickh, ('u', F12), ('d', CAPS), ('u', CAPS))
    left = (g.state() or ['', '', '', ''])[3]
    g.cmd(10, F12)
    ck('그 키를 고르는 중에 떼면 누르고 있는 키 표시가 풀림 (다음에 누를 때 삼켜지지 않게)', ok and left == '0', (ok, left))
    g.cmd(9, F12)
    ok = g.pick(g.pickh, ('d', F12), ('d', CAPS), ('u', CAPS))
    ck('길게 눌러 내용을 쓴 키를 아직 누르고 있으면, 그 반복 신호는 세지 않음', ok and g.note == FN and ini('Key') == 'vk14sc03A', (ok, g.note, ini('Key')))
    for name, k in (('글자', KA), ('숫자', K1), ('기호', SEMI), ('스페이스', SPACE), ('숫자판', NUM1)):
        ok = g.pick(g.pickh, *press(k))
        ck(name + ' 키는 누르고 있을 키로 고를 수 없다고 알림', ok and g.note == TEXTKEY and ini('Key') == 'vk14sc03A' and g.key == 'Caps Lock', (ok, g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(ENTER))
    ck('Enter 처럼 길게 눌러 쓰는 키는 고르되 안내만 함', ok and ini('Key') == 'vk0Dsc01C' and g.key == 'Enter'
       and g.note == 'Enter 키를 누르고 있을 키로 쓰면, 길게 눌러 반복하는 원래 기능은 쓸 수 없습니다.', (ok, ini('Key'), g.key, g.note))
    g.cmd(4, F12)
    ok = g.pick(g.pickh, ('d', F12), ('d', CAPS), ('u', CAPS))
    ck('고르기를 시작할 때 이미 눌려 있던 키는 세지 않음', ok and ini('Key') == 'vk14sc03A' and g.note == FN, (ok, ini('Key'), g.note))
    g.cmd(4, F12)
    ok = g.pick(g.pickh, ('u', F12), ('d', F12), ('u', F12))
    ck('눌려 있던 키를 뗀 뒤 다시 누르면 그 키로 정함', ok and ini('Key') == 'vk7Bsc058' and g.key == 'F12', (ok, ini('Key'), g.key))
    # AltGr 을 누르면 윈도우가 왼쪽 Ctrl 누름을 먼저 끼워 넣는다. 그 신호는 진짜 왼쪽 Ctrl 과 번호가 같아서(vkA2 sc01D) 자판으로 가린다.
    g.cmd(6, (0, 1))
    ok = g.pick(g.pickh, ('d', LCTRL), ('d', RALT), ('d', LCTRL), ('d', RALT), ('u', LCTRL), ('u', RALT))
    ck('AltGr 이 있는 자판: 끼어드는 왼쪽 Ctrl 은 세지 않고 AltGr 로 정함 (누르고 있어 반복 신호가 와도)', ok and ini('Key') == 'vkA5sc138', (ok, ini('Key'), g.note))
    ok = g.pick(g.pickh, *press(CAPS))
    g.cmd(6, (0, 0))
    ok = ok and g.pick(g.pickh, ('d', LCTRL), ('d', RALT), ('u', RALT), ('u', LCTRL))
    ck('AltGr 이 없는 자판: 왼쪽 Ctrl 과 오른쪽 Alt 를 함께 누르면 두 키로 보고 그만둠', ok and g.note == ONE and ini('Key') == 'vk14sc03A', (ok, g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(RALT))
    ck('오른쪽 Alt 만 누르면 그 키로 정함', ok and ini('Key') == 'vkA5sc138', (ok, ini('Key'), g.note))
    g.click(g.pickh); g.cmd(1); time.sleep(.3)
    ck('10초 동안 신호가 없으면 Fn 안내와 함께 그만둠', wtext(g.pickh) == PICK and g.note == NOSIG and ini('Key') == 'vkA5sc138', (wtext(g.pickh), g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(CAPS))
    ck('다시 Caps Lock 으로 고름', ok and ini('Key') == 'vk14sc03A' and g.key == 'Caps Lock', (ok, ini('Key'), g.key))

    # --- 내용을 넣을 키 고르기
    g.click(g.picki)
    ck('넣을 키 고르기를 누르면 안내가 나옴', wtext(g.picki) == BUSY and g.status == '내용을 넣을 키를 한 번 눌렀다 떼 주세요. Esc 키를 누르면 취소합니다.', (wtext(g.picki), g.status))
    g.down(KA); g.up(KA); time.sleep(.3)
    ck('떼면 그 키가 넣을 키가 됨', wtext(g.picki) == PICK and g.cur == 'A' and g.status == '', (wtext(g.picki), g.cur, g.status))
    u.SendMessageW(W.HWND(g.ed[0]), 0x0C, 0, C.cast(C.c_wchar_p('시험'), C.c_void_p)); u.SendMessageW(W.HWND(g.ed[1]), 0x0C, 0, C.cast(C.c_wchar_p('fake-PICKED-1'), C.c_void_p))
    g.click(g.bt['저장'])
    ck('저장됨', g.status == 'A에 저장했습니다.' and os.path.exists(os.path.join(D, 'vk41sc01E.dat')), (g.status, os.listdir(D)))
    got = g.combo(KA)
    ck('방금 넣은 키를 고른 키와 함께 누르면 바로 써짐', got == ['SendText|fake-PICKED-1'], got)
    ok = g.pick(g.picki, *press(LSHIFT))
    ck('Shift 같은 키에는 넣을 수 없다고 알림', ok and g.status == 'Ctrl, Shift, Alt, Windows 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.', (ok, g.status))
    ok = g.pick(g.picki, *press(CAPS))
    ck('누르고 있을 키에는 넣을 수 없다고 알림', ok and g.status == '누르고 있을 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.', (ok, g.status))
    ok = g.pick(g.picki, *press(MUTE))
    ck('위치 번호가 없는 키에는 넣을 수 없다고 알림', ok and g.status == '이 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.', (ok, g.status))
    ok = g.pick(g.picki, *press(BACK))
    ck('Backspace 처럼 길게 눌러 쓰는 키는 고르되 안내만 함', ok and g.cur == 'Backspace'
       and g.status == 'Backspace 키는 원래 길게 누르면 반복되는 키입니다. 내용을 넣으면 길게 누를 때 반복 대신 내용이 써집니다.', (ok, g.cur, g.status))
    ok = g.pick(g.picki, *press(KA))
    ck('이미 넣어 둔 키를 고르면 저장하면 바뀐다고 알림', ok and g.cur == 'A' and g.status == 'A에는 이미 넣어 둔 내용이 있습니다. 저장하면 바뀝니다.'
       and wtext(g.ed[0]) == '시험' and wtext(g.ed[1]) == '', (ok, g.cur, g.status, wtext(g.ed[0]), len(wtext(g.ed[1]))))
    ok = g.pick(g.picki, *press(ESC))
    ck('Esc 를 누르면 그만둠 (골라 둔 키는 그대로)', ok and g.status == '' and g.cur == 'A', (ok, g.status, g.cur))
    ok = g.pick(g.picki, ('d', LSHIFT), ('d', K1), ('u', K1), ('u', LSHIFT))
    ck('넣을 키도 두 키를 함께 누르면 그만둠', ok and g.status == ONE and g.cur == 'A', (ok, g.status, g.cur))
    g.click(g.picki); g.cmd(1); time.sleep(.3)
    ck('넣을 키도 10초 동안 신호가 없으면 Fn 안내와 함께 그만둠', wtext(g.picki) == PICK and g.status == NOSIG, (wtext(g.picki), g.status))
    ok = g.pick(g.picki, *press(F9))
    u.SendMessageW(W.HWND(g.ed[1]), 0x0C, 0, C.cast(C.c_wchar_p('fake-PICKED-2'), C.c_void_p))
    g.click(g.bt['저장'])
    ck('글자가 아닌 키(F9)에도 넣음', ok and g.status == 'F9에 저장했습니다.' and os.path.exists(os.path.join(D, 'vk78sc043.dat')), (ok, g.status, os.listdir(D)))
    ok = g.pick(g.pickh, *press(F9))
    ck('내용을 넣어 둔 키는 누르고 있을 키로 고를 수 없다고 알림', ok and g.note == '내용을 넣어 둔 키는 누르고 있을 키로 고를 수 없습니다. 다른 키를 골라 주세요.'
       and ini('Key') == 'vk14sc03A', (ok, g.note, ini('Key')))
    got = g.combo(KA) + g.combo(F9)
    ck('고르기를 여러 번 한 뒤에도 써짐', got == ['SendText|fake-PICKED-1', 'SendText|fake-PICKED-2'], got)

    # --- 같은 자리가 메뉴 키로 오기 시작한 뒤 (다른 프로그램이 그 키를 메뉴 키로 바꿔 보낼 때) 다시 고르고 저장하면 메뉴 키로 다룬다
    APPS9 = (0x5D, 0x43)                       # F9 자리로 온 메뉴 키
    def menu(k):
        n = len(read(LOG)); g.cmd(14, k)
        got = [x for x in read(LOG)[n:] if x.startswith('Menu|')]
        return got[-1].split('|')[1:] if got else None
    was = menu(F9)
    ok = g.pick(g.picki, *press(APPS9))
    asked = g.status
    g.click(g.bt['저장'])
    ck('넣어 둔 키가 메뉴 키로 오기 시작한 뒤 다시 고르고 저장하면 메뉴 키로 다루고, 내용은 그대로',
       was == ['0', 'vk78sc043'] and ok and asked == 'F9에는 이미 넣어 둔 내용이 있습니다. 저장하면 바뀝니다.' and menu(F9) == ['1', 'vk5Dsc043']
       and os.path.exists(os.path.join(D, 'vk5Dsc043.dat')) and not os.path.exists(os.path.join(D, 'vk78sc043.dat'))
       and g.combo(F9) == ['SendText|fake-PICKED-2'], (was, ok, asked, menu(F9), sorted(os.listdir(D))))
    ok = g.pick(g.picki, *press(F9))
    g.click(g.bt['저장'])
    ck('다시 보통 키로 오면 고르고 저장할 때 보통 키로 되돌림', ok and menu(F9) == ['0', 'vk78sc043']
       and os.path.exists(os.path.join(D, 'vk78sc043.dat')) and not os.path.exists(os.path.join(D, 'vk5Dsc043.dat'))
       and g.combo(F9) == ['SendText|fake-PICKED-2'], (ok, menu(F9), sorted(os.listdir(D))))
    twins = lambda: sorted(f for f in os.listdir(D) if 'sc043' in f.lower())
    with open(os.path.join(D, 'vk78sc043.dat'), 'rb'):        # 옛 파일을 다른 프로그램이 잡고 있어서 지워지지 않는 동안
        ok = g.pick(g.picki, *press(APPS9))
        g.click(g.bt['저장'])
        held = (ok, menu(F9), twins())
    ck('옛 파일을 지우지 못해도 저장은 되고 새 번호로 다룸', held == (True, ['1', 'vk5Dsc043'], ['vk5Dsc043.dat', 'vk78sc043.dat'])
       and g.combo(F9) == ['SendText|fake-PICKED-2'], held)
    ok = g.pick(g.picki, *press(APPS9))
    g.click(g.bt['저장'])
    ck('그 키를 다시 저장하면 남아 있던 옛 파일을 치움', ok and menu(F9) == ['1', 'vk5Dsc043'] and twins() == ['vk5Dsc043.dat']
       and g.combo(F9) == ['SendText|fake-PICKED-2'], (ok, menu(F9), twins()))
    ok = g.pick(g.picki, *press(F9))
    g.click(g.bt['저장'])
    ck('보통 키로 되돌려 둠', ok and menu(F9) == ['0', 'vk78sc043'] and twins() == ['vk78sc043.dat'], (ok, menu(F9), twins()))

    # --- 잠시 꺼 둔 동안
    g.cmd(5)
    ok = g.pick(g.picki, *press(KL))
    ck('잠시 꺼 둔 동안 키를 골라도 꺼 둔 상태가 유지됨', ok and g.cur == 'L' and (g.state() or [''])[0] == '1', (ok, g.cur, g.state()))
    g.cmd(5)
    ck('다시 켜면 단축키가 켜짐', (g.state() or [''])[0] == '0', g.state())

    # --- 누르고 있을 키와 함께 눌러 쓰던 원래 단축키와 겹칠 때의 안내
    ck('겹치는 것이 없는 동안에는 주의 그림이 없음', g.warns == (False, False), g.warns)
    ok = g.pick(g.pickh, *press(LWIN))
    ck('Windows 키로 바꾸면 넣어 둔 키 가운데 겹치는 것을 알림 (F9 는 겹치지 않음)', ok and g.note == LOST and g.warns[0], (ok, g.note, g.warns))
    ck('저장하기 전에 골라 둔 키(L)도 그때 알림', g.cur == 'L' and g.status == STAYS % ('L', '화면 잠금', 'L') and g.warns[1], (g.cur, g.status, g.warns))
    ok = g.pick(g.picki, *press(KS))
    ck('단축키가 있는 키를 고르면 저장하기 전에 사라질 기능을 알림', ok and g.status == '저장하면 왼쪽 Windows 키 + S의 원래 기능(검색)이 사라지고 내용이 써집니다.' and g.warns[1], (ok, g.status, g.warns))
    ok = g.pick(g.picki, *press(KG))
    ck('G 는 게임 바를 바꾸지 못한다고 알림', ok and g.status == STAYS % ('G', '게임 바', 'G') and g.warns[1], (ok, g.status, g.warns))
    ok = g.pick(g.picki, *press(KJ))
    ck('겹치지 않는 키(J)를 고르면 안내와 주의 그림이 사라짐', ok and g.cur == 'J' and g.status == '' and not g.warns[1], (ok, g.status, g.warns))
    ok = g.pick(g.picki, *press(SPACE))
    ck('겹치면서 길게 누르면 반복되는 키는 둘 다 알림', ok and g.status.replace('\r', '') == '저장하면 왼쪽 Windows 키 + 스페이스의 원래 기능(입력 언어 전환)이 사라지고 내용이 써집니다.\n'
       '길게 누를 때도 반복 대신 내용이 써집니다.' and g.warns[1], (ok, g.status, g.warns))
    ok = g.pick(g.picki, *press(KG))
    settext(g.ed[1], 'fake-G'); g.click(g.bt['저장'])
    ck('저장하면 누르고 있을 키의 안내에도 그 키가 더해짐', g.note == LOST + LONG and g.warns[0], (g.note, g.warns))
    ck('G 에 저장할 수 있고, 바꾸지 못한다는 안내가 남음', ok and g.status == 'G에 저장했습니다. ' + STAYS % ('G', '게임 바', 'G') and g.warns[1] and os.path.exists(os.path.join(D, 'vk47sc022.dat')), (ok, g.status, g.warns))
    ok = g.pick(g.pickh, *press(CAPS))
    ck('Caps Lock 으로 바꾸면 방금 저장한 키의 안내까지 모두 사라짐', ok and g.note == FN and g.status == '' and g.warns == (False, False), (ok, g.note, g.status, g.warns))
    ok = g.pick(g.pickh, *press(LWIN))
    ck('다시 Windows 키로 바꾸면 바꾸지 못하는 것도 알림', ok and g.note == LOST + LONG and g.warns[0], (ok, g.note, g.warns))
    ok = g.pick(g.pickh, *press(ESC))
    ck('누르고 있을 키 고르기를 그만두면 안내가 그대로 남음', ok and g.note == LOST + LONG and g.warns[0], (ok, g.note, g.warns))
    ok = g.pick(g.picki, *press(KS)) and g.pick(g.picki, *press(ESC))
    ck('넣을 키 고르기를 그만두면 앞서 고른 키의 안내가 다시 보임', ok and g.cur == 'S' and g.status == '저장하면 왼쪽 Windows 키 + S의 원래 기능(검색)이 사라지고 내용이 써집니다.' and g.warns[1], (ok, g.cur, g.status, g.warns))
    WILL = '저장하면 왼쪽 Windows 키 + S의 원래 기능(검색)이 사라지고 내용이 써집니다.'
    ok = g.pick(g.picki, ('d', KA), ('d', KJ))
    ck('두 키를 함께 눌러 그만두어도 골라 둔 키의 안내가 남음', ok and g.cur == 'S' and g.status.replace('\r', '') == ONE + '\n' + WILL and g.warns[1], (ok, g.cur, g.status, g.warns))
    ok = g.pick(g.picki, *press(LSHIFT))
    ck('넣을 수 없는 키를 눌러도 골라 둔 키의 안내가 남음', ok and g.cur == 'S' and g.status.replace('\r', '') == '이 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.\n' + WILL and g.warns[1], (ok, g.cur, g.status, g.warns))
    ok = g.pick(g.picki, *press(KA))
    ck('이미 넣어 둔 키이면 겹친다는 것과 바뀐다는 것을 함께 알림', ok and g.status.replace('\r', '').endswith(' 대신 내용이 써집니다.\n이미 넣어 둔 내용은 저장하면 바뀝니다.') and g.warns[1], (ok, g.status, g.warns))
    ok = g.pick(g.picki, *press(KG)); g.click(g.bt['지우기'], .3); ok = ok and answer(True)
    ck('G 를 지우면 누르고 있을 키의 안내에서도 빠짐', ok and g.status == 'G에 넣은 내용을 지웠습니다.' and g.note == LOST and g.warns == (True, False), (ok, g.status, g.note, g.warns))
    ok = g.pick(g.pickh, *press(LCTRL)) and g.pick(g.picki, *press(KS))
    ck('Ctrl 을 고르면 Ctrl 단축키를 알림', ok and g.note == LOST and g.status == '저장하면 왼쪽 Ctrl + S의 원래 기능(저장)이 사라지고 내용이 써집니다.', (ok, g.note, g.status))
    u.PostMessageW(W.HWND(g.w), 0x10, 0, None); time.sleep(.5)
    ck('창을 닫으면 안내를 남기지 않음', g.note == FN and g.status == '' and pr.poll() is None, (g.note, g.status))
    e = [x for x in read(LOG) if x.startswith('ERROR')]
    ck('오류 없음', not e and not errors() and pr.poll() is None, (e, errors()))
except Exception:
    say(traceback.format_exc()); res.append(False)
finally:
    if pr:
        try: pr.kill()
        except OSError: pass
    time.sleep(.3)
    shutil.rmtree(D, ignore_errors=True)
    if os.path.exists(LOG): os.remove(LOG)
say('결과: %d/%d' % (sum(res), len(res)))
out.close()
sys.exit(0 if all(res) else 1)
