"""진짜 키 신호로 본 스크립트의 키 처리를 시험한다. 창을 띄우지 않고 시험 키가 다른 프로그램에 닿지 않는다.
쓰는 사람이 타자 중이면 판정이 자꾸 밀리므로 되도록 입력이 없을 때 돌린다.
(길게 누르는지 기다리는 0.35초 사이에 쓰는 사람이 친 키는 본 스크립트가 받아서 다시 보낸다. 실제로 쓸 때와 같다.)
- 시험 키는 윈도우에 배정되지 않은 키 번호(vk97~vk99, vkD8)를 실제 키보드에 없는 자리로만 보낸다.
  메뉴 키 자리(sc 15D)의 시험만 실제 키보드에 있는 자리를 쓰는데, 키 번호는 vk97 이라 어느 프로그램에 닿아도 메뉴 키가 아니다.
- drive_sink.ahk 를 먼저 켜 두어, 시험할 스크립트가 통과시킨 시험 키도 다른 프로그램에 닿기 전에 삼킨다.
- 본 스크립트가 써 넣으려는 글은 drive_inc.ahk 가 가로채 파일에 적는다. 실제로는 아무것도 써지지 않는다.
- 창을 띄우지 않고, 포커스와 마우스를 건드리지 않는다.
사용: drive_test.py <exe> <ahk>"""
import ctypes as C, ctypes.wintypes as W, os, shutil, subprocess, sys, time
exe, script = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'td_drive'); LOG = os.path.join(HERE, 'drive_log.txt'); INC = os.path.join(HERE, 'drive_inc.ahk'); SINK = os.path.join(HERE, 'drive_sink.ahk')
TXT, TWO, MENU, MENU2 = 'fake-CONTENT-123', 'fake-TWO-456', 'fake-MENU-789', 'fake-MENUVK-321'
CK, HK, DK, TK = (0x97, 0x76), (0x98, 0x6E), (0x99, 0x6D), (0xD8, 0x6C)    # 내용 키, 누르고 있을 키, 둘째 내용 키, '타자'로 세는 키. 실제 키보드에 없는 자리만 쓴다
MK = (0x97, 0x15D)                                                          # 메뉴 키 자리의 내용 키. 키 번호는 메뉴 키(vk5D)가 아니다
MV = (0x97, 0x6B)                                                           # 넣어 둘 때의 키 번호가 메뉴 키(vk5D)인 다른 자리. 시험이 보내는 키 번호는 vk97 이다
SK = (0xA1, 0x136)                                                          # 오른쪽 Shift. 고른 키와 함께 더 누르는 키로만 쓴다
RK = (0xA3, 0x11D)                                                          # 오른쪽 Ctrl. Ctrl 같은 키를 누르고 있을 키로 쓰는 경우의 시험에만 쓴다
u = C.WinDLL('user32', use_last_error=True); k32 = C.WinDLL('kernel32', use_last_error=True)
u.GetForegroundWindow.restype = W.HWND
k32.OpenProcess.restype = W.HANDLE
res = []


class KI(C.Structure): _fields_ = [('vk', W.WORD), ('sc', W.WORD), ('fl', W.DWORD), ('t', W.DWORD), ('x', C.c_size_t)]
class UN(C.Union): _fields_ = [('k', KI), ('pad', C.c_byte * 32)]
class IN(C.Structure): _fields_ = [('type', W.DWORD), ('u', UN)]
class BLOB(C.Structure): _fields_ = [('n', W.DWORD), ('p', C.c_void_p)]


def send(*evs):
    """(키, 누름) 여러 개를 한 번에 보낸다. 한 번에 보내면 사이에 틈이 없다."""
    arr = (IN * len(evs))()
    for i, (key, down) in enumerate(evs):
        arr[i].type = 1; arr[i].u.k = KI(key[0], key[1] & 0xFF, (0 if down else 2) | (1 if key[1] & 0x100 else 0), 0, 0)   # 자리 번호가 0x100 이상이면 확장 키
    u.SendInput(len(evs), arr, C.sizeof(IN))


def down(key): send((key, True))
def up(key): send((key, False))
def tap(key, s=.06): down(key); time.sleep(s); up(key)


def hold(key, s, repeat=None, release=True):
    """s 초 동안 누른다. repeat 가 있으면 그 시간 뒤부터 0.04초마다 반복 신호를 낸다 (실제 키보드처럼)."""
    down(key); t0 = time.time()
    while time.time() - t0 < s:
        time.sleep(.01)
        if repeat is not None and time.time() - t0 >= repeat:
            down(key); time.sleep(.03)
    if release: up(key)


def protect(s):
    b = s.encode('utf-8'); buf = C.create_string_buffer(b, len(b)); i = BLOB(len(b), C.cast(buf, C.c_void_p)); o = BLOB()
    assert C.windll.crypt32.CryptProtectData(C.byref(i), None, None, None, None, 1, C.byref(o))
    r = C.string_at(o.p, o.n); C.windll.kernel32.LocalFree(C.c_void_p(o.p)); return r


def fg_exe():
    pid = W.DWORD(); u.GetWindowThreadProcessId(u.GetForegroundWindow(), C.byref(pid))
    h = k32.OpenProcess(0x1000, False, pid.value)
    if not h: return ''
    b = C.create_unicode_buffer(600); n = W.DWORD(600)
    ok = k32.QueryFullProcessImageNameW(W.HANDLE(h), 0, b, C.byref(n)); k32.CloseHandle(W.HANDLE(h))
    return os.path.basename(b.value) if ok else ''


pr = None


def start(type_ms=0, mv=0x5D, **ini):
    """type_ms: 글을 써 넣는 데 걸리는 시간을 흉내 낸다 (그동안 누른 키는 줄을 선다). mv: SC06B 자리의 키를 넣어 둘 때의 키 번호"""
    global pr
    stop()
    shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
    for name, s in (('vk97sc076', '첫째\n' + TXT), ('vk99sc06D', '둘째\n' + TWO), ('vk97sc15D', '메뉴 키 자리\n' + MENU), ('vk%02Xsc06B' % mv, '메뉴 키로 바뀐 키\n' + MENU2)):
        open(os.path.join(D, name + '.dat'), 'wb').write(protect(s))
    conf = dict(Key='vk98sc06E', AutoStart='0', Lang='ko'); conf.update(ini)
    open(os.path.join(D, 'settings.ini'), 'w', encoding='utf-16').write('[General]\n' + ''.join('%s=%s\n' % kv for kv in conf.items()))
    if os.path.exists(LOG): os.remove(LOG)
    env = dict(os.environ, QI_TEST_OUT=LOG, QI_TEST_TYPE_MS=str(type_ms))
    pr = subprocess.Popen([exe, '/ErrorStdOut=UTF-8', '/include', INC, script, D, '/background'], env=env)
    time.sleep(1.6)
    return pr.poll() is None


def stop():
    global pr
    if pr:
        pr.kill(); pr.wait(); pr = None; time.sleep(.3)


def log():
    try: return open(LOG, encoding='utf-8-sig').read().splitlines()
    except OSError: return []


def main_window():
    found = []
    CB = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
    def en(h, l):
        pid = W.DWORD(); u.GetWindowThreadProcessId(W.HWND(h), C.byref(pid))
        b = C.create_unicode_buffer(40); u.GetClassNameW(W.HWND(h), b, 40)
        if pr and pid.value == pr.pid and b.value == 'AutoHotkey': found.append(h)
        return True
    u.EnumWindows(CB(en), 0)
    return found[0] if found else 0


GAP = 1.2      # 쓰는 사람이 키를 누르지 않은 채 이만큼 지나야 시험 키를 보낸다. 진짜 Ctrl 을 누른 것으로 만드는 시험에서는 4초로 늘린다


def quiet(limit=30):
    """쓰는 사람이 마지막으로 키를 누른 뒤 GAP 초가 지날 때까지 기다린다 (타자 뒤 쉬는 시간 0.7초보다 길게)."""
    t0 = time.time(); n = len(log()); last = time.time()
    while time.time() - t0 < limit:
        time.sleep(.2); now = log()
        if 'User' in now[n:]: last = time.time()
        n = len(now)
        if time.time() - last >= GAP: return True
    return False


skipped = []


def run(name, act, want, settle=.7, tries=3):
    """act 를 하고, 그 사이 새로 적힌 줄을 want(줄들)로 판정한다.
    쓰는 사람이 그 사이에 키를 눌렀으면 타자와 겹쳐 판정할 수 없으므로 세지 않고 다시 한다."""
    got = []; clean = 0; ok = False
    for n in range(12):
        if not quiet() and GAP > 2: continue      # Ctrl 을 누른 것으로 만드는 시험은 타자가 멈추지 않으면 하지 않는다 (타자가 Ctrl+글자로 들어가면 안 된다)
        before = len(log()); act(); time.sleep(settle); raw = log()[before:]
        got = [x for x in raw if x != 'User']
        ok = want(got)
        if ok: break
        if 'User' not in raw:
            clean += 1
            if clean >= tries: break
        time.sleep(1.5)
    if not ok and clean == 0:
        skipped.append(name); print('판정 못 함 (타자와 겹침)', name, flush=True); return
    res.append(ok)
    short = got if len(got) <= 8 else got[:4] + ['... %d줄 ...' % (len(got) - 8)] + got[-4:]
    print('통과' if ok else '실패', name, '' if ok else short, flush=True)


n_text = lambda g, s=TXT: g.count('SendText|' + s)
has = lambda g, s: any(x == s for x in g)
errors = lambda g: [x for x in g if x.startswith('ERROR')]
# 짧게 친 넣어 둔 키는 그 자리(SC076)의 키로 다시 나간다. 지금 자판이 그 자리에 배정한 키 번호가 있으면 함께 적힌다.
import re
is_tap = lambda x, sc='076': re.fullmatch(r'Send\|\{(vk[0-9A-F]{2})?SC%s\}' % sc, x) is not None
n_tap = lambda g: sum(1 for x in g if is_tap(x))
again = lambda key: ['Send|{Blind}{vk%02Xsc%03X %s}' % (key[0], key[1], how) for how in ('down', 'up')]    # 받아 둔 키를 다시 보내는 것 (누름, 뗌)
T_DOWN, T_UP = again(TK)

sink = subprocess.Popen([exe, '/ErrorStdOut=UTF-8', SINK]); time.sleep(1.2)
try:
    ok = start(); res.append(ok); print('통과' if ok else '실패', '시험용으로 켜짐', flush=True)
    # --- 고른 키와 함께
    run('고른 키를 누른 채 넣어 둔 키: 한 번 써지고 키는 통과하지 않음',
        lambda: (down(HK), time.sleep(.09), tap(CK, .08), time.sleep(.05), up(HK)),
        lambda g: n_text(g) == 1 and not has(g, 'Pass|SC076') and not has(g, 'Pass|SC06E') and not any(x.startswith('Send|') for x in g))
    run('고른 키를 누른 채 오래 눌러도 한 번만',
        lambda: (down(HK), time.sleep(.09), hold(CK, 1.2, repeat=.3), time.sleep(.05), up(HK)),
        lambda g: n_text(g) == 1 and not has(g, 'Pass|SC076'), settle=.8)
    run('한 번 누른 채 두 키를 차례로',
        lambda: (down(HK), time.sleep(.09), tap(CK, .08), time.sleep(.25), tap(DK, .08), time.sleep(.1), up(HK)),
        lambda g: n_text(g) == 1 and n_text(g, TWO) == 1)
    run('고른 키만 짧게 눌렀다 떼면 원래 기능',
        lambda: tap(HK, .08),
        lambda g: g == ['Send|{Blind}{vk98sc06E}'])
    run('고른 키를 먼저 떼도 한 번만 써지고 그 뒤 키가 막히지 않음',
        lambda: (down(HK), time.sleep(.09), down(CK), time.sleep(.1), up(HK), hold(CK, .7, repeat=0), time.sleep(1.2), tap(CK)),
        lambda g: n_text(g) == 1 and n_tap(g) >= 1, settle=.8)
    # --- 길게 누르기
    run('넣어 둔 키만 살짝 길게: 한 번 써지고 키는 통과하지 않음',
        lambda: hold(CK, .45),
        lambda g: g == ['SendText|' + TXT])
    run('짧게 치면 그 키의 원래 기능',
        lambda: tap(CK, .08),
        lambda g: len(g) == 1 and is_tap(g[0]))
    run('누름과 뗌이 틈 없이 붙어 와도 짧게 친 것으로 봄 (내용이 써지지 않음)',
        lambda: send((CK, True), (CK, False)),
        lambda g: len(g) == 1 and is_tap(g[0]))
    run('붙어 오는 누름과 뗌 세 번: 세 번 다 키로 나가고 내용은 써지지 않음 (짧게 친 직후의 것은 타자로 보고 그대로 통과)',
        lambda: [send((CK, True), (CK, False)) or time.sleep(.5) for _ in range(3)],
        lambda g: n_tap(g) + g.count('Pass|SC076') == 3 and len(g) == 3 and is_tap(g[0]), settle=.9)
    run('1.5초 눌러도 한 번만',
        lambda: hold(CK, 1.5, repeat=.3),
        lambda g: g == ['SendText|' + TXT])
    run('타자 직후에는 길게 눌러도 써지지 않고, 반복 신호가 와도 그대로 (키는 통과)',
        lambda: (tap(TK, .03), hold(CK, 1.8, repeat=.3)),
        lambda g: n_text(g) == 0 and g.count('Pass|SC076') > 20 and n_tap(g) == 0, settle=.5)
    run('그 뒤 쉬었다가 길게 누르면 써짐',
        lambda: hold(CK, .45),
        lambda g: g == ['SendText|' + TXT])
    run('4초 눌러도 한 번만 (키가 눌린 채 걸린 경우)',
        lambda: hold(CK, 4.0, repeat=.3),
        lambda g: g == ['SendText|' + TXT], tries=2)
    run('뗀 신호를 놓쳐도 조금 뒤에는 다시 됨',
        lambda: (hold(CK, .6, release=False), time.sleep(3.2), hold(CK, .45)),
        lambda g: n_text(g) == 2 and not has(g, 'Pass|SC076'), tries=2)
    run('고른 키와 함께 쓴 뒤 뗀 신호를 놓쳐도 조금 뒤에는 키가 막히지 않음',
        lambda: (down(HK), time.sleep(.09), down(CK), time.sleep(.1), up(HK), time.sleep(3.4), tap(CK, .08)),
        lambda g: n_text(g) == 1 and n_tap(g) >= 1, tries=2)
    run('다른 키를 겹쳐 쳐도 순서대로 (첫 키 다음에 둘째 키)',
        lambda: (down(CK), time.sleep(.06), down(TK), time.sleep(.05), up(CK), time.sleep(.04), up(TK)),
        lambda g: len(g) in (2, 3) and is_tap(g[0]) and g[1] == T_DOWN and g[2:] in ([], [T_UP]) and n_text(g) == 0)
    # --- 다른 프로그램이나 바코드 스캐너처럼 틈 없이 잇달아 오는 키 (받아 둔 것을 온 순서대로 다시 보내야 한다)
    run('틈 없이 온 네 신호 (넣어 둔 키 누름, 다른 키 누름과 뗌, 넣어 둔 키 뗌): 순서 그대로, 내용은 써지지 않음',
        lambda: send((CK, True), (TK, True), (TK, False), (CK, False)),
        lambda g: len(g) == 3 and is_tap(g[0]) and g[1:] == [T_DOWN, T_UP])
    run('틈 없이 온 글자 여섯: 넣어 둔 키로 시작해도 빠지거나 뒤바뀌지 않음',
        lambda: send((CK, True), (CK, False), (TK, True), (TK, False), (DK, True), (DK, False), (TK, True), (TK, False), (CK, True), (CK, False), (TK, True), (TK, False)),
        lambda g: len(g) == 11 and is_tap(g[0]) and g[1:] == again(TK) + again(DK) + again(TK) + again(CK) + again(TK), settle=.9)
    run('틈 없이 같은 넣어 둔 키를 두 번: 두 번 다 나감',
        lambda: send((CK, True), (CK, False), (CK, True), (CK, False)),
        lambda g: len(g) == 3 and is_tap(g[0]) and g[1:] == again(CK), settle=.9)
    run('넣어 둔 키 다음에 친 다른 넣어 둔 키를 오래 누르고 있어도 (1초 뒤부터 반복 신호) 그 키의 내용이 써지지 않음',
        lambda: (down(CK), time.sleep(.05), down(DK), time.sleep(.03), up(CK), time.sleep(1.0), [(down(DK), time.sleep(.04)) for _ in range(10)], up(DK)),
        lambda g: is_tap(g[0]) and g[1] == again(DK)[0] and g.count('Pass|SC06D') == 10 and n_text(g, TWO) == 0 and n_text(g) == 0, settle=.9)
    # --- 메뉴 키 자리에 넣은 내용: 누름을 막았으면 뗌도 막는다. 윈도우는 메뉴 키를 뗀 신호만 받아도 바로 가기 메뉴를 연다
    run('메뉴 키 자리를 길게: 한 번 써지고 누름도 뗌도 통과하지 않음',
        lambda: hold(MK, 1.0, repeat=.3),
        lambda g: g == ['SendText|' + MENU])
    run('고른 키를 누른 채 메뉴 키 자리: 한 번 써지고 누름도 뗌도 통과하지 않음',
        lambda: (down(HK), time.sleep(.09), tap(MK, .08), time.sleep(.05), up(HK)),
        lambda g: g == ['SendText|' + MENU])
    run('메뉴 키 자리를 짧게 치면 그 키가 한 번만 나감 (막아 둔 누름의 뗌이 따로 나가지 않음)',
        lambda: tap(MK, .08),
        lambda g: len(g) == 1 and is_tap(g[0], '15D'))
    run('글자를 막 친 뒤의 메뉴 키 자리는 누름과 뗌이 모두 그대로 통과',
        lambda: (tap(TK, .03), tap(MK, .08)),
        lambda g: g == ['Pass|SC15D', 'PassUp|SC15D'])
    # --- 넣어 둘 때의 키 번호가 메뉴 키(vk5D)인 다른 자리: 다른 프로그램이 메뉴 키로 바꿔 보내는 키. 메뉴 키 자리와 똑같이 다룬다
    run('메뉴 키로 바뀐 키를 길게: 한 번 써지고 누름도 뗌도 통과하지 않음',
        lambda: hold(MV, 1.0, repeat=.3),
        lambda g: g == ['SendText|' + MENU2])
    run('고른 키를 누른 채 메뉴 키로 바뀐 키: 한 번 써지고 누름도 뗌도 통과하지 않음',
        lambda: (down(HK), time.sleep(.09), tap(MV, .08), time.sleep(.05), up(HK)),
        lambda g: g == ['SendText|' + MENU2])
    run('메뉴 키로 바뀐 키를 짧게 치면 메뉴 키로 한 번만 나감 (그 자리의 원래 키로 나가지 않고, 막아 둔 누름의 뗌이 따로 나가지 않음)',
        lambda: tap(MV, .08),
        lambda g: g == ['Send|{vk5DSC06B}'])
    run('글자를 막 친 뒤의 메뉴 키로 바뀐 키는 누름과 뗌이 모두 그대로 통과',
        lambda: (tap(TK, .03), tap(MV, .08)),
        lambda g: g == ['Pass|SC06B', 'PassUp|SC06B'])
    # --- 잠시 끄기
    hw = main_window()
    run('잠시 끄면 길게 눌러도 써지지 않고 키가 그대로 통과',
        lambda: (u.PostMessageW(W.HWND(hw), 0x5555, 0, 0), time.sleep(.4), hold(CK, .45)),
        lambda g: g[:1] == ['Paused|1'] and n_text(g) == 0 and has(g, 'Pass|SC076'), tries=1)
    run('잠시 끈 동안에는 고른 키와 함께 눌러도 써지지 않음',
        lambda: (down(HK), time.sleep(.09), tap(CK, .08), time.sleep(.05), up(HK)),
        lambda g: n_text(g) == 0 and has(g, 'Pass|SC076') and has(g, 'Pass|SC06E'), tries=1)
    run('다시 켜면 써짐',
        lambda: (u.PostMessageW(W.HWND(hw), 0x5555, 0, 0), time.sleep(.4), hold(CK, .45)),
        lambda g: g == ['Paused|0', 'SendText|' + TXT], tries=1)
    e = errors(log()); res.append(not e); print('통과' if not e else '실패', '오류 없음 (기본 설정)', e, flush=True)

    # --- 같은 자리가 보통 키였다가 메뉴 키가 되거나 그 반대가 될 때 (다른 프로그램이 그 키를 메뉴 키로 바꿔 보내기 시작하거나 그만둔 뒤 다시 저장).
    #     보통 키는 누름을 막아도 뗌은 통과시키고, 메뉴 키는 뗌도 막는다. 처음에 보통 키로 걸렸던 자리도 메뉴 키가 되면 뗌을 막아야 한다
    start(mv=0x99)
    hw = main_window()

    def role(name, vk, how, want):
        n = len(log()); u.PostMessageW(W.HWND(hw), 0x5557, vk, how); got = None
        for _ in range(40):
            time.sleep(.1)
            got = ([x for x in log()[n:] if x.startswith('Role|')] or [None])[-1]
            if got: break
        res.append(got == want); print('통과' if got == want else '실패', name, '' if got == want else got, flush=True)

    plain = lambda g: g == ['SendText|' + MENU2, 'PassUp|SC06B']
    run('보통 키로 넣어 둔 자리: 길게 누르면 써지고 뗌은 막지 않음',
        lambda: hold(MV, 1.0, repeat=.3), plain)
    role('그 자리를 메뉴 키로 다시 저장', 0x5D, 0, 'Role|1')
    run('보통 키였던 자리가 메뉴 키가 된 뒤: 길게 누르면 써지고 누름도 뗌도 통과하지 않음',
        lambda: hold(MV, 1.0, repeat=.3),
        lambda g: g == ['SendText|' + MENU2])
    run('그 뒤 짧게 치면 메뉴 키로 한 번만 나감',
        lambda: tap(MV, .08),
        lambda g: g == ['Send|{vk5DSC06B}'])
    role('지웠다가 보통 키로 다시 넣음', 0x99, 1, 'Role|0')
    run('다시 보통 키가 된 뒤: 길게 누르면 써지고 뗌은 막지 않음',
        lambda: hold(MV, 1.0, repeat=.3), plain)
    role('지웠다가 메뉴 키로 다시 넣음', 0x5D, 1, 'Role|1')
    run('지웠다가 메뉴 키로 다시 넣은 뒤: 길게 누르면 써지고 누름도 뗌도 통과하지 않음',
        lambda: hold(MV, 1.0, repeat=.3),
        lambda g: g == ['SendText|' + MENU2])
    e = errors(log()); res.append(not e); print('통과' if not e else '실패', '오류 없음 (메뉴 키와 보통 키를 오간 뒤)', e, flush=True)

    # --- 길게 누르기를 끈 설정
    start(LongPress='0')
    run('길게 누르기를 끄면 길게 눌러도 써지지 않고 키가 통과',
        lambda: hold(CK, .6),
        lambda g: n_text(g) == 0 and has(g, 'Pass|SC076') and n_tap(g) == 0)
    run('그때도 고른 키와 함께 누르면 써짐',
        lambda: (down(HK), time.sleep(.09), tap(CK, .08), time.sleep(.05), up(HK)),
        lambda g: n_text(g) == 1)
    # --- 길게 누르는 시간을 바꾼 설정
    start(HoldMs='600')
    run('시간을 0.6초로 두면 0.45초는 짧게 친 것',
        lambda: hold(CK, .45),
        lambda g: len(g) == 1 and is_tap(g[0]))
    run('0.8초는 길게 누른 것',
        lambda: hold(CK, .8),
        lambda g: g == ['SendText|' + TXT])
    # --- 길게 누르기를 받지 않을 프로그램
    fg = fg_exe()
    if fg:
        start(Exclude='nothing-here.exe|' + fg)
        same = lambda: fg_exe().lower() == fg.lower()
        run('지금 앞에 있는 프로그램(%s)을 넣어 두면 길게 눌러도 써지지 않음' % fg,
            lambda: hold(CK, .45),
            lambda g: (n_text(g) == 0 and has(g, 'Pass|SC076')) or not same())
        run('그때도 고른 키와 함께 누르면 써짐',
            lambda: (down(HK), time.sleep(.09), tap(CK, .08), time.sleep(.05), up(HK)),
            lambda g: n_text(g) == 1)
    start(Exclude='nothing-here.exe')
    run('다른 프로그램만 넣어 두었으면 길게 누르기가 됨',
        lambda: hold(CK, .45),
        lambda g: g == ['SendText|' + TXT])
    e = errors(log()); res.append(not e); print('통과' if not e else '실패', '오류 없음 (설정을 바꾼 뒤)', e, flush=True)

    # --- Ctrl 같은 키를 누르고 있을 키로. 오른쪽 Ctrl 을 다른 프로그램이 보낸 키처럼 넣는다 (다른 키와 함께 누르지 않으면 아무 일도 하지 않는 키).
    GAP = 4.0
    start(Key='vkA3sc11D')
    LIFT, BACK = 'Mod|{Blind}{RControl up}', 'Mod|{Blind}{RControl DownR}'
    FORGET = 'Mod|{Blind}'        # Ctrl 을 뗀 뒤, AutoHotkey 가 '눌러 둔 키'로 기억한 것을 지운다 (보내는 키는 없다)
    ctrl_down = lambda: bool(u.GetAsyncKeyState(0xA3) & 0x8000)

    def released(name):
        time.sleep(.3); ok = not ctrl_down(); res.append(ok); print('통과' if ok else '실패', name, flush=True)

    run('오른쪽 Ctrl 을 누른 채 넣어 둔 키: 써 넣는 동안만 Ctrl 을 뗀 것으로 해 두었다가 되돌림',
        lambda: (down(RK), time.sleep(.3), tap(CK, .08), time.sleep(.2), up(RK)),
        lambda g: g == [LIFT, 'SendText|' + TXT, BACK, FORGET])
    released('Ctrl 을 떼면 눌린 채로 남지 않음')
    run('한 번 누른 채 두 키를 차례로: 둘째 키도 써짐',
        lambda: (down(RK), time.sleep(.3), tap(CK, .08), time.sleep(.3), tap(DK, .08), time.sleep(.2), up(RK)),
        lambda g: g == [LIFT, 'SendText|' + TXT, BACK, LIFT, 'SendText|' + TWO, BACK, FORGET])
    released('두 키를 쓴 뒤에도 Ctrl 이 눌린 채로 남지 않음')
    run('넣어 둔 키보다 Ctrl 을 먼저 떼도 한 번만 써짐',
        lambda: (down(RK), time.sleep(.3), down(CK), time.sleep(.15), up(RK), time.sleep(.1), up(CK)),
        lambda g: g == [LIFT, 'SendText|' + TXT, BACK, FORGET])
    released('Ctrl 을 먼저 뗀 뒤에도 눌린 채로 남지 않음')
    run('Ctrl 을 누르자마자(0.03초 뒤) 넣어 둔 키를 눌러도 써짐',
        lambda: (down(RK), time.sleep(.03), tap(CK, .08), time.sleep(.2), up(RK)),
        lambda g: g == [LIFT, 'SendText|' + TXT, BACK, FORGET])
    run('Ctrl 없이 넣어 둔 키만 길게 누르면 써짐',
        lambda: hold(CK, .45),
        lambda g: g == ['SendText|' + TXT])
    run('Ctrl 만 눌렀다 떼면 아무것도 보내지 않음',
        lambda: tap(RK, .08),
        lambda g: g == [])
    released('끝난 뒤 Ctrl 이 눌린 채로 남지 않음')
    # --- 고른 키와 넣어 둔 키가 들어 있는 다른 단축키 (Windows+Shift+S 나, 키보드와 마우스의 단추가 한꺼번에 보내는 Ctrl+C 같은 것). 가로채지 않는다
    passed = lambda g: g == ['Pass|SC076']
    run('Ctrl 과 Shift 를 누른 채 넣어 둔 키: 써지지 않고 단축키로 지나감',
        lambda: (down(RK), time.sleep(.2), down(SK), time.sleep(.2), tap(CK, .08), time.sleep(.1), up(SK), up(RK)), passed)
    run('Shift 를 먼저 누르고 Ctrl 을 눌러도 같음',
        lambda: (down(SK), time.sleep(.2), down(RK), time.sleep(.2), tap(CK, .08), time.sleep(.1), up(RK), up(SK)), passed)
    run('Ctrl, Shift, 넣어 둔 키가 틈 없이 한꺼번에 옴 (키보드의 캡처 단추): 지나감',
        lambda: send((RK, True), (SK, True), (CK, True), (CK, False), (SK, False), (RK, False)), passed)
    run('Ctrl 과 넣어 둔 키가 틈 없이 한꺼번에 옴: 지나감',
        lambda: send((RK, True), (CK, True), (CK, False), (RK, False)), passed)
    for ms in (2, 6, 12):
        run('Ctrl 과 넣어 둔 키가 0.0%02d초 틈으로 옴: 지나감' % ms,
            lambda: (down(RK), time.sleep(ms / 1000), down(CK), time.sleep(ms / 1000), up(CK), time.sleep(ms / 1000), up(RK)), passed)
    run('단축키로 지나간 키를 계속 누른 채 Shift 를 먼저 떼도, 반복 신호로 내용이 써지지 않음',
        lambda: (down(RK), time.sleep(.2), down(SK), time.sleep(.1), down(CK), time.sleep(.3), up(SK), [(down(CK), time.sleep(.04)) for _ in range(12)], up(CK), up(RK)),
        lambda g: g == ['Pass|SC076'] * 13)
    run('그 바로 뒤에 Ctrl 만 누른 채 넣어 둔 키: 전처럼 써짐',
        lambda: (down(RK), time.sleep(.2), down(SK), time.sleep(.1), tap(CK, .05), up(SK), time.sleep(.05), tap(CK, .06), time.sleep(.2), up(RK)),
        lambda g: g == ['Pass|SC076', LIFT, 'SendText|' + TXT, BACK, FORGET])
    released('단축키들이 지나간 뒤에도 Ctrl 이 눌린 채로 남지 않음')
    # --- 길게 누르는지 기다리는 동안 온 것. 고른 키까지 받아 두었다가 온 순서 그대로 다시 보낸다
    mod = lambda key, how: 'Mod|{Blind}{vk%02Xsc%03X %s}' % (key[0], key[1], how)
    run('넣어 둔 키를 누르고 있는 동안 단축키(Ctrl+Shift+다른 넣어 둔 키)가 한꺼번에 옴: 써지지 않고 순서 그대로 나감',
        lambda: (down(CK), time.sleep(.1), send((RK, True), (SK, True), (DK, True), (DK, False), (SK, False), (RK, False)), time.sleep(.05), up(CK)),
        lambda g: len(g) == 7 and is_tap(g[0]) and g[1:] == [mod(RK, 'DownR'), mod(SK, 'DownR')] + again(DK) + [mod(SK, 'up'), mod(RK, 'up')])
    run('Ctrl+다른 넣어 둔 키만 한꺼번에 와도 같음',
        lambda: (down(CK), time.sleep(.1), send((RK, True), (DK, True), (DK, False), (RK, False)), time.sleep(.05), up(CK)),
        lambda g: len(g) == 5 and is_tap(g[0]) and g[1:] == [mod(RK, 'DownR')] + again(DK) + [mod(RK, 'up')])
    released('받아 두었다가 다시 보낸 뒤에도 Ctrl 이 눌린 채로 남지 않음')
    run('넣어 둔 키를 누르고 있는 동안 손으로 Ctrl 을 누르고 다른 넣어 둔 키를 누름: 먼저 누른 키가 나가고 내용이 써짐',
        lambda: (down(CK), time.sleep(.04), down(RK), time.sleep(.2), tap(DK, .08), time.sleep(.2), up(RK), time.sleep(.05), up(CK)),
        lambda g: is_tap(g[0]) and [x for x in g[1:] if x != mod(RK, 'up')] == [mod(RK, 'DownR'), LIFT, 'SendText|' + TWO, BACK, FORGET])
    released('그 뒤에도 Ctrl 이 눌린 채로 남지 않음')
    e = errors(log()); res.append(not e); print('통과' if not e else '실패', '오류 없음 (Ctrl 을 누르고 있을 키로)', e, flush=True)

    # --- 긴 글을 써 넣는 중에(0.4초 걸리는 것으로 흉내) 같은 키를 한 번 더 누름. 둘째 누름도 써진다
    start(type_ms=400, Key='vkA3sc11D')
    run('써 넣는 중에 같은 키를 한 번 더 눌러도 두 번 써짐 (Ctrl 을 다른 프로그램이 눌러 준 경우)',
        lambda: (down(RK), time.sleep(.3), tap(CK, .06), time.sleep(.1), tap(CK, .06), time.sleep(1.0), up(RK)),
        lambda g: g == [LIFT, 'SendText|' + TXT, 'SendText|' + TXT, BACK, FORGET], settle=.9)
    released('두 번 쓴 뒤에도 Ctrl 이 눌린 채로 남지 않음')
    run('써 넣는 중에 Ctrl 을 떼고, 단추가 Ctrl+다른 넣어 둔 키를 한꺼번에 보냄: 써지지 않고 지나감',
        lambda: (down(RK), time.sleep(.3), tap(CK, .06), time.sleep(.05), up(RK), time.sleep(.05), send((RK, True), (DK, True), (DK, False), (RK, False)), time.sleep(.6)),
        lambda g: n_text(g) == 1 and n_text(g, TWO) == 0 and g.count('Pass|SC06D') == 1, settle=.9)
    released('그 뒤에도 Ctrl 이 눌린 채로 남지 않음 (써 넣는 중)')
    # --- 아주 긴 글(4초 걸리는 것으로 흉내)을 쓰는 동안 그 키를 누르고 있다가 뗌. 줄에 서 있던 반복 신호로 한 번 더 써지지 않는다
    start(type_ms=4000, Key='vkA3sc11D')
    run('아주 긴 글을 쓰는 동안 누르고 있던 키의 반복 신호로 한 번 더 써지지 않음',
        lambda: (down(RK), time.sleep(.3), hold(CK, 1.0, repeat=.1), time.sleep(3.8), up(RK)),
        lambda g: g == [LIFT, 'SendText|' + TXT, BACK, FORGET], settle=.9)
    released('긴 글을 쓴 뒤에도 Ctrl 이 눌린 채로 남지 않음')
    e = errors(log()); res.append(not e); print('통과' if not e else '실패', '오류 없음 (써 넣는 중에 다시 누름)', e, flush=True)

    # --- Caps Lock 같은 고른 키가 들어 있는 단축키 (Tab 을 골랐을 때의 Alt+Tab, F4 를 골랐을 때의 Alt+F4). 그 키를 가로채지 않는다
    start()
    held = lambda key: bool(u.GetAsyncKeyState(key[0]) & 0x8000)
    passed = lambda n: lambda g: g == ['Pass|SC06E'] * n
    run('Ctrl 을 누른 채 고른 키: 지나감', lambda: (down(RK), time.sleep(.1), tap(HK, .08), time.sleep(.05), up(RK)), passed(1))
    run('Ctrl 과 고른 키가 한꺼번에 옴: 지나감', lambda: send((RK, True), (HK, True), (HK, False), (RK, False)), passed(1))
    run('Shift 와 고른 키가 한꺼번에 옴: 지나감', lambda: send((SK, True), (HK, True), (HK, False), (SK, False)), passed(1))
    run('지나간 고른 키를 누르고 있는 동안 Ctrl 을 먼저 떼도 끝까지 지나감',
        lambda: (down(RK), time.sleep(.1), down(HK), time.sleep(.1), up(RK), [(time.sleep(.04), down(HK)) for _ in range(5)], time.sleep(.04), up(HK)), passed(6))
    run('그 뒤 고른 키만 누른 채 넣어 둔 키: 전처럼 써짐',
        lambda: (down(HK), time.sleep(.09), tap(CK, .08), time.sleep(.05), up(HK)), lambda g: g == ['SendText|' + TXT])
    run('고른 키를 누르고 있는 동안 Ctrl 을 더 눌러도 고른 키는 지나가지 않고 내용은 써짐',
        lambda: (down(HK), time.sleep(.1), down(RK), time.sleep(.1), down(HK), time.sleep(.05), tap(CK, .08), time.sleep(.05), up(RK), time.sleep(.05), up(HK)),
        lambda g: g == ['SendText|' + TXT])
    ok = not held(HK) and not held(RK) and not held(SK); res.append(ok); print('통과' if ok else '실패', '끝난 뒤 눌린 채로 남은 키가 없음', flush=True)
    e = errors(log()); res.append(not e); print('통과' if not e else '실패', '오류 없음 (고른 키가 든 단축키)', e, flush=True)
finally:
    for key in (CK, HK, DK, TK, MK, MV, SK, RK): up(key)
    time.sleep(.2)
    stop()
    sink.kill()
    shutil.rmtree(D, ignore_errors=True)
    if os.path.exists(LOG): os.remove(LOG)
print('결과: %d/%d' % (sum(res), len(res)) + (', 판정 못 한 것 %d' % len(skipped) if skipped else ''))
sys.exit(0 if all(res) and not skipped else 1)
