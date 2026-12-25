"""'키 고르기'를 진짜 키 신호로 시험한다. 창을 띄우지 않고, 포커스와 마우스를 건드리지 않는다.
- 설정 창은 보이지 않게 만들어 두고 단추는 창 메시지로 누른다 (capture_inc.ahk).
- 키는 실제 키보드에 없는 자리(sc 06C~06E, 076)로만 보낸다. drive_sink.ahk 가 그 자리의 키를 모두 삼켜 다른 프로그램에 닿지 않는다.
  삼키는지는 맨 먼저 확인하고, 삼키지 못하면 시험을 하지 않는다.
- 키 고르기는 원래 기다리는 동안 모든 키를 받아 가서 삼킨다. 시험에서는 capture_inc.ahk 가 시험 자리의 키만 받아 가게 바꾸므로,
  쓰는 사람이 타자를 치는 중에 돌려도 그 키를 삼키지 않는다. 길게 누르기는 타자 중에는 받아지지 않으므로 그 부분은 몇 번 다시 해 본다.
사용: capture_test.py <exe> <ahk>"""
import ctypes as C, ctypes.wintypes as W, os, shutil, subprocess, sys, time
exe, script = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'td_capture'); LOG = os.path.join(HERE, 'capture_log.txt'); SEEN = os.path.join(HERE, 'capture_seen.txt')
INC, SINK, PROBE = (os.path.join(HERE, f) for f in ('capture_inc.ahk', 'drive_sink.ahk', 'capture_probe.ahk'))
INI = os.path.join(D, 'settings.ini')
FN = 'Fn 키는 고를 수 없습니다. Fn은 키보드 안에서만 처리되어 윈도우에 신호가 오지 않습니다.'
NONE, PICK, BUSY = '아직 고르지 않음', '키 고르기', '키를 누르세요'
A, B, Z, T = 0x76, 0x6E, 0x6D, 0x6C    # 시험에 쓰는 자리 넷
X = 0x6B                               # 키 고르기에 넘기지 않는 자리 (쓰는 사람이 누른 다른 키 노릇)
u = C.WinDLL('user32', use_last_error=True)
u.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]; u.SendMessageW.restype = C.c_ssize_t
u.PostMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]
u.GetParent.argtypes = [W.HWND]; u.GetParent.restype = W.HWND
u.GetDlgCtrlID.argtypes = [W.HWND]
CB = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
res = []


class KI(C.Structure): _fields_ = [('vk', W.WORD), ('sc', W.WORD), ('fl', W.DWORD), ('t', W.DWORD), ('x', C.c_size_t)]
class UN(C.Union): _fields_ = [('k', KI), ('pad', C.c_byte * 32)]
class IN(C.Structure): _fields_ = [('type', W.DWORD), ('u', UN)]


def key(vk, sc, down):
    i = IN(); i.type = 1; i.u.k = KI(vk, sc, 0 if down else 2, 0, 0); u.SendInput(1, C.byref(i), C.sizeof(IN))


def tap(vk, sc, s=.08):
    key(vk, sc, True); time.sleep(s); key(vk, sc, False); time.sleep(.45)


def ck(n, ok, got=''):
    res.append(bool(ok)); print('통과' if ok else '실패', n, '' if ok else repr(got), flush=True)


def wtext(h):
    b = C.create_unicode_buffer(600); u.SendMessageW(W.HWND(h), 0x0D, 600, C.cast(b, C.c_void_p)); return b.value


def cls(h):
    b = C.create_unicode_buffer(80); u.GetClassNameW(W.HWND(h), b, 80); return b.value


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

    def click(s, h, wait=.5):
        """단추를 누른 것을 창에 알린다. 창이 보이지 않아도 된다."""
        u.PostMessageW(u.GetParent(W.HWND(h)), 0x111, u.GetDlgCtrlID(W.HWND(h)) & 0xFFFF, C.c_void_p(h)); time.sleep(wait)

    def pick(s, h, *keys):
        """키 고르기를 누르고, 기다리는 상태인 것을 확인한 뒤에만 키를 보낸다. keys: (vk, sc, 누름) 들."""
        s.click(h)
        if wtext(h) != BUSY:
            return False
        for vk, sc, down in keys:
            key(vk, sc, down); time.sleep(.09)
        time.sleep(.5)
        return wtext(h) == PICK


press = lambda vk, sc: ((vk, sc, True), (vk, sc, False))


def typed(name, act):
    """act 를 하면 넣어 둔 내용이 한 번 써지는지 본다. 쓰는 사람의 타자와 겹치면 길게 누르기가 받아지지 않으므로 몇 번 다시 해 본다."""
    got = []
    for i in range(12):
        time.sleep(1.3); n = len(read(LOG)); act(); time.sleep(.6); got = [x for x in read(LOG)[n:] if x != 'User']
        if got == ['SendText|fake-PICKED-1']: break
    ck(name, got == ['SendText|fake-PICKED-1'], got)
procs = []


def spawn(*a, env=None):
    a = list(a); a.insert(1, '/ErrorStdOut=UTF-8')      # 스크립트를 읽다가 나는 오류도 창으로 뜨지 않게
    p = subprocess.Popen(a, env=env); procs.append(p); return p


try:
    for f in (LOG, SEEN, SEEN + '2', SEEN + '3'):
        if os.path.exists(f): os.remove(f)
    shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
    open(INI, 'w', encoding='utf-16').write('[General]\nAutoStart=0\nLang=ko\n')
    # --- 삼키는 스크립트가 시험 자리의 키를 삼키는지 먼저 확인한다
    after = spawn(exe, PROBE, SEEN); time.sleep(1.0)            # 삼키는 스크립트보다 뒤에서 키를 받는 쪽 (다른 프로그램과 같은 자리)
    sink = spawn(exe, SINK); time.sleep(1.2)
    before = spawn(exe, PROBE, SEEN + '2'); time.sleep(1.0)     # 삼키는 스크립트보다 앞에서 키를 받는 쪽 (시험할 스크립트와 같은 자리)
    for sc in (A, B, Z, T, X): tap(0x97, sc, .05)
    seen_after, seen_before = len(read(SEEN)), len(read(SEEN + '2'))
    after.kill(); before.kill()
    ck('시험 키가 실제로 들어감 (앞쪽에서 다섯 번 받음)', seen_before == 5, seen_before)
    ck('삼키는 스크립트 뒤로는 시험 자리의 키가 가지 않음 (다른 프로그램에 닿지 않음)', seen_after == 0, seen_after)
    if seen_before != 5 or seen_after != 0:
        raise SystemExit('삼키는 것을 확인하지 못해 시험을 하지 않습니다')

    mid = spawn(exe, PROBE, SEEN + '3'); time.sleep(1.0)        # 시험할 스크립트가 통과시킨 키를 받는 쪽 (삼키는 스크립트보다는 앞)
    seen = lambda: len(read(SEEN + '3'))
    pr = spawn(exe, '/include', INC, script, D, '/background', env=dict(os.environ, QI_TEST_OUT=LOG))
    w = 0; lim = time.time() + 8
    while not w and time.time() < lim:
        time.sleep(.3)
        for line in read(LOG):
            if line.startswith('Built|'): w = int(line.split('|')[1])
    ck('설정 창을 보이지 않게 만들어 둠', w and not u.IsWindowVisible(W.HWND(w)), w)
    g = Win(w)

    # --- 누르고 있을 키 고르기
    g.click(g.pickh)
    ck('키 고르기를 누르면 기다리는 상태가 되고 안내가 나옴', wtext(g.pickh) == BUSY and not u.IsWindowEnabled(W.HWND(g.pickh))
       and g.note == '누르고 있을 키를 한 번 눌렀다 떼 주세요. Esc 키를 누르면 취소합니다.', (wtext(g.pickh), g.note))
    n3 = seen(); key(0x99, X, True); time.sleep(.1); key(0x99, X, False); time.sleep(.3)
    ck('고르는 중에도 시험 자리가 아닌 키는 삼키지 않고 지나가며 고른 키가 되지도 않음 (쓰는 사람의 타자가 빠지지 않음)',
       seen() == n3 + 1 and wtext(g.pickh) == BUSY and ini('Key') is None, (seen() - n3, wtext(g.pickh), ini('Key')))
    key(0x98, B, True); time.sleep(.3)
    ck('누르고만 있을 때는 아직 정하지 않음', wtext(g.pickh) == BUSY and ini('Key') is None, (wtext(g.pickh), ini('Key')))
    key(0x98, B, False); time.sleep(.5)
    name = g.key
    ck('고르는 중에 누른 시험 키는 삼킴 (다른 프로그램으로 가지 않음)', seen() == n3 + 1, seen() - n3)
    ck('떼면 그 키로 정하고 설정에 적음', wtext(g.pickh) == PICK and u.IsWindowEnabled(W.HWND(g.pickh)) and ini('Key') == 'vk98sc06E' and name != NONE and g.note == FN, (wtext(g.pickh), ini('Key'), name, g.note))
    ok = g.pick(g.pickh, (0x99, Z, True), (0x97, A, True), (0x97, A, False), (0x99, Z, False))
    ck('두 키를 함께 누르면 그만두고 알림 (고른 키는 그대로)', ok and g.note == '키를 하나만 눌렀다 떼 주세요. 고르기를 그만두었습니다.' and ini('Key') == 'vk98sc06E' and g.key == name, (ok, g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(0x1B, T))
    ck('Esc 를 누르면 그만둠 (고른 키는 그대로)', ok and g.note == FN and ini('Key') == 'vk98sc06E', (ok, g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(0x41, Z))
    ck('글자 키는 고를 수 없다고 알림', ok and g.note == '글자, 숫자, 기호 키와 스페이스는 누르고 있을 키로 고를 수 없습니다. 다른 키를 골라 주세요.' and ini('Key') == 'vk98sc06E', (ok, g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(0x20, Z))
    ck('스페이스도 고를 수 없음', ok and g.note.startswith('글자, 숫자, 기호 키와 스페이스는') and ini('Key') == 'vk98sc06E', (ok, g.note, ini('Key')))
    ok = g.pick(g.pickh, *press(0x0D, Z))
    ck('Enter 처럼 길게 눌러 쓰는 키는 고르되 안내만 함', ok and ini('Key') == 'vk0Dsc06D' and g.key == 'Enter'
       and g.note == 'Enter 키를 누르고 있을 키로 쓰면, 길게 눌러 반복하는 원래 기능은 쓸 수 없습니다.', (ok, ini('Key'), g.key, g.note))
    key(0xD8, T, True); time.sleep(.25)
    ok = g.pick(g.pickh, *press(0x98, B))
    key(0xD8, T, False); time.sleep(.2)
    ck('고르기를 시작할 때 이미 눌려 있던 키는 세지 않음', ok and ini('Key') == 'vk98sc06E' and g.note == FN, (ok, ini('Key'), g.note))

    # --- 내용을 넣을 키 고르기
    g.click(g.picki)
    ck('넣을 키 고르기를 누르면 안내가 나옴', wtext(g.picki) == BUSY and g.status == '내용을 넣을 키를 한 번 눌렀다 떼 주세요. Esc 키를 누르면 취소합니다.', (wtext(g.picki), g.status))
    key(0x97, A, True); time.sleep(.1); key(0x97, A, False); time.sleep(.5)
    item = g.cur
    ck('떼면 그 키가 넣을 키가 됨', wtext(g.picki) == PICK and item != NONE and g.status == '', (wtext(g.picki), item, g.status))
    u.SendMessageW(W.HWND(g.ed[0]), 0x0C, 0, C.cast(C.c_wchar_p('시험'), C.c_void_p)); u.SendMessageW(W.HWND(g.ed[1]), 0x0C, 0, C.cast(C.c_wchar_p('fake-PICKED-1'), C.c_void_p))
    g.click(g.bt['저장'])
    ck('저장됨', g.status == item + '에 저장했습니다.' and os.path.exists(os.path.join(D, 'vk97sc076.dat')), (g.status, os.listdir(D)))
    typed('방금 넣은 키를 길게 누르면 바로 써짐', lambda: (key(0x97, A, True), time.sleep(.5), key(0x97, A, False)))
    typed('고른 키를 누른 채 눌러도 써짐', lambda: (key(0x98, B, True), time.sleep(.1), key(0x97, A, True), time.sleep(.08), key(0x97, A, False), time.sleep(.05), key(0x98, B, False)))
    ok = g.pick(g.picki, *press(0xA0, Z))
    ck('Shift 같은 키에는 넣을 수 없다고 알림', ok and g.status == 'Ctrl, Shift, Alt, Windows 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.', (ok, g.status))
    ok = g.pick(g.picki, *press(0x98, B))
    ck('누르고 있을 키에는 넣을 수 없다고 알림', ok and g.status == '누르고 있을 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.', (ok, g.status))
    ok = g.pick(g.picki, *press(0x08, Z))
    ck('Backspace 처럼 길게 눌러 쓰는 키는 고르되 안내만 함', ok and g.cur == 'Backspace'
       and g.status == 'Backspace 키는 원래 길게 누르면 반복되는 키입니다. 내용을 넣으면 길게 누를 때 반복 대신 내용이 써집니다.', (ok, g.cur, g.status))
    ok = g.pick(g.picki, *press(0x97, A))
    ck('이미 넣어 둔 키를 고르면 저장하면 바뀐다고 알림', ok and g.cur == item and g.status == item + '에는 이미 넣어 둔 내용이 있습니다. 저장하면 바뀝니다.', (ok, g.cur, g.status))
    ok = g.pick(g.picki, *press(0x1B, T))
    ck('Esc 를 누르면 그만둠', ok and g.status == '', (ok, g.status))
    ok = g.pick(g.pickh, *press(0x97, A))
    ck('내용을 넣어 둔 키는 누르고 있을 키로 고를 수 없다고 알림', ok and g.note == '내용을 넣어 둔 키는 누르고 있을 키로 고를 수 없습니다. 다른 키를 골라 주세요.' and ini('Key') == 'vk98sc06E', (ok, g.note, ini('Key')))
    typed('고르기를 여러 번 한 뒤에도 길게 누르기가 됨 (단축키가 다시 켜짐)', lambda: (key(0x97, A, True), time.sleep(.5), key(0x97, A, False)))
    e = [x for x in read(LOG) if x.startswith('ERROR')]
    ck('오류 없음', not e and pr.poll() is None, e)
finally:
    for sc in (A, B, Z, T, X):
        for vk in (0x97, 0x98, 0x99, 0xD8): key(vk, sc, False)
    time.sleep(.3)
    for p in reversed(procs):
        try: p.kill()
        except OSError: pass
    time.sleep(.3)
    shutil.rmtree(D, ignore_errors=True)
    for f in (LOG, SEEN, SEEN + '2', SEEN + '3'):
        if os.path.exists(f): os.remove(f)
print('결과: %d/%d' % (sum(res), len(res)))
sys.exit(0 if all(res) else 1)
