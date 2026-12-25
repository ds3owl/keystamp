"""진짜 키 신호로 본 스크립트의 키 처리를 시험한다. 창을 띄우지 않고 시험 키가 다른 프로그램에 닿지 않는다.
쓰는 사람이 타자 중이면 판정이 자꾸 밀리므로 되도록 입력이 없을 때 돌린다.
(길게 누르는지 기다리는 0.35초 사이에 쓰는 사람이 친 키는 본 스크립트가 받아서 다시 보낸다. 실제로 쓸 때와 같다.)
- 시험 키는 윈도우에 배정되지 않은 키 번호(vk97~vk99, vkD8)를 실제 키보드에 없는 자리로만 보낸다.
- drive_sink.ahk 를 먼저 켜 두어, 시험할 스크립트가 통과시킨 시험 키도 다른 프로그램에 닿기 전에 삼킨다.
- 본 스크립트가 써 넣으려는 글은 drive_inc.ahk 가 가로채 파일에 적는다. 실제로는 아무것도 써지지 않는다.
- 창을 띄우지 않고, 포커스와 마우스를 건드리지 않는다.
사용: drive_test.py <exe> <ahk>"""
import ctypes as C, ctypes.wintypes as W, os, shutil, subprocess, sys, time
exe, script = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'td_drive'); LOG = os.path.join(HERE, 'drive_log.txt'); INC = os.path.join(HERE, 'drive_inc.ahk'); SINK = os.path.join(HERE, 'drive_sink.ahk')
TXT, TWO = 'fake-CONTENT-123', 'fake-TWO-456'
CK, HK, DK, TK = (0x97, 0x76), (0x98, 0x6E), (0x99, 0x6D), (0xD8, 0x6C)    # 내용 키, 누르고 있을 키, 둘째 내용 키, '타자'로 세는 키. 실제 키보드에 없는 자리만 쓴다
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
        arr[i].type = 1; arr[i].u.k = KI(key[0], key[1], 0 if down else 2, 0, 0)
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


def start(**ini):
    global pr
    stop()
    shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
    for name, s in (('vk97sc076', '첫째\n' + TXT), ('vk99sc06D', '둘째\n' + TWO)):
        open(os.path.join(D, name + '.dat'), 'wb').write(protect(s))
    conf = dict(Key='vk98sc06E', AutoStart='0', Lang='ko'); conf.update(ini)
    open(os.path.join(D, 'settings.ini'), 'w', encoding='utf-16').write('[General]\n' + ''.join('%s=%s\n' % kv for kv in conf.items()))
    if os.path.exists(LOG): os.remove(LOG)
    pr = subprocess.Popen([exe, '/ErrorStdOut=UTF-8', '/include', INC, script, D, '/background'], env=dict(os.environ, QI_TEST_OUT=LOG))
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


def quiet(limit=30):
    """쓰는 사람이 마지막으로 키를 누른 뒤 1.2초가 지날 때까지 기다린다 (타자 뒤 쉬는 시간 0.7초보다 길게)."""
    t0 = time.time(); n = len(log()); last = time.time()
    while time.time() - t0 < limit:
        time.sleep(.2); now = log()
        if 'User' in now[n:]: last = time.time()
        n = len(now)
        if time.time() - last >= 1.2: return True
    return False


skipped = []


def run(name, act, want, settle=.7, tries=3):
    """act 를 하고, 그 사이 새로 적힌 줄을 want(줄들)로 판정한다.
    쓰는 사람이 그 사이에 키를 눌렀으면 타자와 겹쳐 판정할 수 없으므로 세지 않고 다시 한다."""
    got = []; clean = 0; ok = False
    for n in range(12):
        quiet()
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
TAPC = 'Send|{SC076}'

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
        lambda g: n_text(g) == 1 and has(g, TAPC), settle=.8)
    # --- 길게 누르기
    run('넣어 둔 키만 살짝 길게: 한 번 써지고 키는 통과하지 않음',
        lambda: hold(CK, .45),
        lambda g: g == ['SendText|' + TXT])
    run('짧게 치면 그 키의 원래 기능',
        lambda: tap(CK, .08),
        lambda g: g == [TAPC])
    run('누름과 뗌이 틈 없이 붙어 와도 짧게 친 것으로 봄 (내용이 써지지 않음)',
        lambda: send((CK, True), (CK, False)),
        lambda g: g == [TAPC])
    run('붙어 오는 누름과 뗌 세 번: 세 번 다 키로 나가고 내용은 써지지 않음 (짧게 친 직후의 것은 타자로 보고 그대로 통과)',
        lambda: [send((CK, True), (CK, False)) or time.sleep(.5) for _ in range(3)],
        lambda g: g.count(TAPC) + g.count('Pass|SC076') == 3 and len(g) == 3 and g[0] == TAPC, settle=.9)
    run('1.5초 눌러도 한 번만',
        lambda: hold(CK, 1.5, repeat=.3),
        lambda g: g == ['SendText|' + TXT])
    run('타자 직후에는 길게 눌러도 써지지 않고, 반복 신호가 와도 그대로 (키는 통과)',
        lambda: (tap(TK, .03), hold(CK, 1.8, repeat=.3)),
        lambda g: n_text(g) == 0 and g.count('Pass|SC076') > 20 and not has(g, TAPC), settle=.5)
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
        lambda g: n_text(g) == 1 and has(g, TAPC), tries=2)
    run('다른 키를 겹쳐 쳐도 순서대로 (첫 키 다음에 둘째 키)',
        lambda: (down(CK), time.sleep(.06), down(TK), time.sleep(.05), up(CK), time.sleep(.04), up(TK)),
        lambda g: g[:1] == [TAPC] and len(g) == 2 and g[1].startswith('Send|{Blind}{vk') and n_text(g) == 0)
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

    # --- 길게 누르기를 끈 설정
    start(LongPress='0')
    run('길게 누르기를 끄면 길게 눌러도 써지지 않고 키가 통과',
        lambda: hold(CK, .6),
        lambda g: n_text(g) == 0 and has(g, 'Pass|SC076') and not has(g, TAPC))
    run('그때도 고른 키와 함께 누르면 써짐',
        lambda: (down(HK), time.sleep(.09), tap(CK, .08), time.sleep(.05), up(HK)),
        lambda g: n_text(g) == 1)
    # --- 길게 누르는 시간을 바꾼 설정
    start(HoldMs='600')
    run('시간을 0.6초로 두면 0.45초는 짧게 친 것',
        lambda: hold(CK, .45),
        lambda g: g == [TAPC])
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
finally:
    for key in (CK, HK, DK, TK): up(key)
    time.sleep(.2)
    stop()
    sink.kill()
    shutil.rmtree(D, ignore_errors=True)
    if os.path.exists(LOG): os.remove(LOG)
print('결과: %d/%d' % (sum(res), len(res)) + (', 판정 못 한 것 %d' % len(skipped) if skipped else ''))
sys.exit(0 if all(res) and not skipped else 1)
