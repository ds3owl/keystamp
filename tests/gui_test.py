"""설정 창, 저장 파일, 자동으로 켜기를 창 메시지만으로 시험한다 (키 입력 흉내 없음). desk.py 가 보이지 않는 데스크톱에서 돌린다.
사용: gui_test.py <exe> <ahk> <결과 파일>"""
import ctypes as C, ctypes.wintypes as W, os, re, shutil, struct, subprocess, sys, time, traceback
exe, script, outp = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3]
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'td_gui'); LINK = os.path.join(D, 'Keystamp.lnk'); INI = os.path.join(D, 'settings.ini')
FN = 'Fn 키는 고를 수 없습니다. Fn은 키보드 안에서만 처리되어 윈도우에 신호가 오지 않습니다.'
NONE = '아직 고르지 않음'
STAYS = '왼쪽 Windows 키 + %s의 원래 기능(%s)은 바꾸지 못합니다. %s에 넣은 내용은 길게 눌러서 써 주세요.'
LONG = '넣어 둔 키만 길게 눌러서 쓰기'
DROPPED = '전에 고른 키는 이제 누르고 있을 키로 쓸 수 없어 풀었습니다. 다시 골라 주세요.'
ADMIN = '관리자 권한으로 켠 프로그램 안에서는 써지지 않습니다. 윈도우가 막기 때문입니다.'
ACCOUNT = '내용은 이 윈도우 계정에서만 풀리게 암호화해 저장합니다. PC를 바꾸거나 윈도우를 다시 설치하면 다시 넣어야 합니다.'
HINT0 = '넣어 둔 키를 살짝 길게 누르면 써집니다. 누르고 있을 키를 고르면 그 키와 함께 눌러도 써집니다.'
P, A = 'P123456789012', '가나은행 110-222-333444'
out = open(outp, 'w', encoding='utf-8')
u = C.WinDLL('user32', use_last_error=True); k32 = C.WinDLL('kernel32', use_last_error=True)
u.FindWindowW.restype = u.GetForegroundWindow.restype = W.HWND
u.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]; u.SendMessageW.restype = C.c_ssize_t
u.PostMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]
u.GetWindowLongW.argtypes = [W.HWND, C.c_int]; u.GetWindowLongW.restype = C.c_long
u.GetParent.argtypes = [W.HWND]; u.GetParent.restype = W.HWND
u.GetDlgCtrlID.argtypes = [W.HWND]
k32.OpenProcess.restype = W.HANDLE
k32.VirtualAllocEx.restype = C.c_void_p; k32.VirtualAllocEx.argtypes = [W.HANDLE, C.c_void_p, C.c_size_t, W.DWORD, W.DWORD]
k32.WriteProcessMemory.argtypes = [W.HANDLE, C.c_void_p, C.c_void_p, C.c_size_t, C.c_void_p]
k32.VirtualFreeEx.argtypes = [W.HANDLE, C.c_void_p, C.c_size_t, W.DWORD]
CB = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
res = []


def say(*a):
    out.write(' '.join(str(x) for x in a) + '\n'); out.flush()


def ck(n, ok, got=''):
    res.append(bool(ok)); say('통과' if ok else '실패', n, '' if ok else repr(got))


def wtext(h):
    b = C.create_unicode_buffer(600); u.SendMessageW(W.HWND(h), 0x0D, 600, C.cast(b, C.c_void_p)); return b.value


def cls(h):
    b = C.create_unicode_buffer(80); u.GetClassNameW(W.HWND(h), b, 80); return b.value


def title(h):
    b = C.create_unicode_buffer(400); u.GetWindowTextW(W.HWND(h), b, 400); return b.value


def tops():
    L = []
    def en(h, l): L.append(h); return True
    u.EnumWindows(CB(en), 0); return L


APP = 'Keystamp'


def entry():
    h = u.FindWindowW('AutoHotkeyGUI', APP); return h if h and u.IsWindowVisible(W.HWND(h)) else 0


def errors():
    return [title(h) for h in tops() if cls(h) == '#32770' and u.IsWindowVisible(W.HWND(h)) and 'Keystamp.ahk' in title(h)]


class BLOB(C.Structure):
    _fields_ = [('n', W.DWORD), ('p', C.c_void_p)]


def protect(s):
    b = s.encode('utf-8'); buf = C.create_string_buffer(b, len(b)); i = BLOB(len(b), C.cast(buf, C.c_void_p)); o = BLOB()
    assert C.windll.crypt32.CryptProtectData(C.byref(i), None, None, None, None, 1, C.byref(o))
    r = C.string_at(o.p, o.n); C.windll.kernel32.LocalFree(C.c_void_p(o.p)); return r


def reveal(name):
    try: b = open(os.path.join(D, name), 'rb').read()
    except OSError: return None
    buf = C.create_string_buffer(b, len(b)); i = BLOB(len(b), C.cast(buf, C.c_void_p)); o = BLOB()
    if not C.windll.crypt32.CryptUnprotectData(C.byref(i), None, None, None, None, 1, C.byref(o)): return None
    r = C.string_at(o.p, o.n); C.windll.kernel32.LocalFree(C.c_void_p(o.p)); return r.decode('utf-8')


def put(name, s):
    open(os.path.join(D, name), 'wb').write(protect(s))


dats = lambda: sorted(f for f in os.listdir(D) if f.lower().endswith('.dat'))


def lv_select(lv, row):
    """다른 프로그램의 목록에서 한 줄을 고른다 (줄 정보는 그 프로그램의 메모리에 적어 줘야 한다)."""
    pid = W.DWORD(); u.GetWindowThreadProcessId(W.HWND(lv), C.byref(pid))
    hp = k32.OpenProcess(0x38, False, pid.value)
    mem = k32.VirtualAllocEx(hp, None, 128, 0x3000, 4)
    for r, state in ((-1, 0), (row, 3)):
        raw = struct.pack('IiiII', 8, max(r, 0), 0, state, 3).ljust(128, b'\0')
        k32.WriteProcessMemory(hp, mem, raw, len(raw), None)
        u.SendMessageW(W.HWND(lv), 0x102B, W.WPARAM(r & 0xFFFFFFFFFFFFFFFF), C.c_void_p(mem))
    k32.VirtualFreeEx(hp, mem, 0, 0x8000); k32.CloseHandle(hp); time.sleep(.3)


class Win:
    def __init__(s):
        s.w = entry(); k = []
        if s.w:
            def en(h, l): k.append((cls(h), h, wtext(h))); return True
            u.EnumChildWindows(W.HWND(s.w), CB(en), 0)
        s.st = [h for c, h, t in k if c == 'Static']; s.btl = [(t, h) for c, h, t in k if c == 'Button']; s.bt = {t: h for t, h in s.btl}
        s.ed = [h for c, h, t in k if c == 'Edit']; s.lv = [h for c, h, t in k if c == 'SysListView32']
        s.cb = [h for c, h, t in k if c == 'ComboBox']; s.lb = [h for c, h, t in k if c == 'ListBox']
        s.tabs = [h for c, h, t in k if c == 'SysTabControl32']
        s.alltext = [t for c, h, t in k if c == 'Static']
        picks = [h for t, h in s.btl if t in ('키 고르기', 'Choose key')]
        s.pickh, s.picki = (picks + [0, 0])[:2]
    key = property(lambda s: wtext(s.st[1])); note = property(lambda s: wtext(s.st[2])); hint = property(lambda s: wtext(s.st[4]))
    cur = property(lambda s: wtext(s.st[6])); status = property(lambda s: wtext(s.st[-1]))
    warn = property(lambda s: bool(u.IsWindowVisible(W.HWND(s.st[-2]))))     # 상태 줄 앞의 주의 그림
    name = property(lambda s: wtext(s.ed[0])); text = property(lambda s: wtext(s.ed[1]))
    count = property(lambda s: u.SendMessageW(W.HWND(s.lv[0]), 0x1004, 0, None))
    auto = property(lambda s: u.SendMessageW(W.HWND(s.bt['윈도우를 켤 때 자동으로 켜기']), 0xF0, 0, None))
    long = property(lambda s: u.SendMessageW(W.HWND(s.bt[LONG]), 0xF0, 0, None))
    delon = property(lambda s: bool(u.IsWindowEnabled(W.HWND(s.bt['지우기']))))
    time = property(lambda s: wtext(s.cb[0])); timeon = property(lambda s: bool(u.IsWindowEnabled(W.HWND(s.cb[0]))))
    exbox = property(lambda s: wtext(s.cb[1]))
    excount = property(lambda s: u.SendMessageW(W.HWND(s.lb[0]), 0x18B, 0, None))
    ntabs = property(lambda s: u.SendMessageW(W.HWND(s.tabs[0]), 0x1304, 0, None))

    def click(s, n, wait=.5):
        u.PostMessageW(W.HWND(s.bt[n]), 0xF5, 0, None); time.sleep(wait)

    def tab(s, i):
        """탭을 고른다 (0 = 키와 내용, 1 = 설정). 쓰는 사람이 탭을 누른 것과 같은 알림이 간다."""
        u.SendMessageW(W.HWND(s.tabs[0]), 0x1330, i, None); time.sleep(.3)

    def notify(s, h, code):
        """고르는 칸에서 일어난 일을 창에 알린다 (1 = 고른 것이 바뀜, 7 = 목록을 펼침)."""
        u.SendMessageW(u.GetParent(W.HWND(h)), 0x111, (code << 16) | (u.GetDlgCtrlID(W.HWND(h)) & 0xFFFF), C.c_void_p(h)); time.sleep(.4)

    def pick_time(s, i):
        u.SendMessageW(W.HWND(s.cb[0]), 0x14E, i, None); s.notify(s.cb[0], 1)

    def exitems(s):
        r = []
        for i in range(s.excount):
            b = C.create_unicode_buffer(300); u.SendMessageW(W.HWND(s.lb[0]), 0x189, i, C.cast(b, C.c_void_p)); r.append(b.value)
        return r

    def exadd(s, text):
        settext(s.cb[1], text); s.click('추가')

    def exdel(s, i):
        u.SendMessageW(W.HWND(s.lb[0]), 0x186, i & 0xFFFFFFFFFFFFFFFF, None); s.click('빼기')

    def running(s):
        s.notify(s.cb[1], 7)
        r = []
        for i in range(u.SendMessageW(W.HWND(s.cb[1]), 0x146, 0, None)):
            b = C.create_unicode_buffer(300); u.SendMessageW(W.HWND(s.cb[1]), 0x148, i, C.cast(b, C.c_void_p)); r.append(b.value)
        return r

    def row(s, i):
        lv_select(s.lv[0], i)


def settext(h, t):
    u.SendMessageW(W.HWND(h), 0x0C, 0, C.cast(C.c_wchar_p(t), C.c_void_p)); time.sleep(.05)


def answer(yes):
    d = 0; lim = time.time() + 3
    while not d and time.time() < lim:
        time.sleep(.1); d = u.FindWindowW('#32770', APP)
    if d: u.PostMessageW(W.HWND(d), 0x111, 6 if yes else 7, None); time.sleep(.6)
    return bool(d)


pr = None


def start(*args, fresh=False, wait=1.2):
    global pr
    stop()
    if fresh:
        shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
    pr = subprocess.Popen([exe, script, D] + list(args)); time.sleep(wait)
    lim = time.time() + 15                 # 처음 켜는 실행 파일은 백신 검사로 늦게 뜰 수 있다
    while '/background' not in args and not entry() and time.time() < lim: time.sleep(.3)


def stop():
    global pr
    if pr:
        pr.kill(); pr.wait(); pr = None; time.sleep(.2)


def ini(key):
    try:
        raw = open(INI, 'rb').read()
        txt = raw.decode('utf-16') if raw[:2] in (b'\xff\xfe', b'\xfe\xff') else raw.decode('utf-8', 'replace')
    except OSError:
        return None
    for line in txt.splitlines():
        if line.strip().lower().startswith(key.lower() + '='):
            return line.split('=', 1)[1].strip()
    return None


def setini(key, **more):
    conf = dict(Key=key, AutoStart='0', Lang='ko'); conf.update(more)
    open(INI, 'w', encoding='utf-16').write('[General]\n' + ''.join('%s=%s\n' % kv for kv in conf.items()))


def link():
    if not os.path.exists(LINK): return None
    ps = "$s=(New-Object -ComObject WScript.Shell).CreateShortcut($args[0]); $s.TargetPath; $s.Arguments; $s.WorkingDirectory; $s.IconLocation"
    raw = subprocess.run(['powershell', '-NoProfile', '-Command', '[Console]::OutputEncoding=[Text.Encoding]::UTF8; & {' + ps + '}', LINK], capture_output=True).stdout.decode('utf-8', 'replace')
    return [x.strip() for x in raw.splitlines()]


def mklink(target, args):
    ps = "$s=(New-Object -ComObject WScript.Shell).CreateShortcut($args[0]); $s.TargetPath=$args[1]; $s.Arguments=$args[2]; $s.Save()"
    subprocess.run(['powershell', '-NoProfile', '-Command', '& {' + ps + '}', LINK, target, args], capture_output=True)


def tray_open():
    """트레이 그림을 한 번 누른 것을 알린다. 막 켠 직후에는 아직 받을 준비가 안 됐을 수 있어, 창이 뜨지 않으면 몇 번 다시 한다."""
    for i in range(6):
        hit = False
        for h in tops():
            if cls(h) == 'AutoHotkey' and os.path.basename(script) in title(h):
                u.PostMessageW(W.HWND(h), 0x404, 1028, C.c_void_p(0x201)); hit = True    # 한 번 누름
        time.sleep(.9)
        if hit and entry(): return True
    return False


tmp = lambda: [f for f in os.listdir(D) if f.lower().endswith('.tmp')]
helper = None
try:
    # --- 처음 켰을 때
    start(fresh=True)
    g = Win()
    ck('직접 켜면 설정 창이 열림', g.w)
    ck('오류 창 없음', not errors(), errors())
    st = u.GetWindowLongW(g.w, -16) & 0xFFFFFFFF; ex = u.GetWindowLongW(g.w, -20) & 0xFFFFFFFF
    ck('항상 맨 위가 아님', not ex & 8)
    ck('내리기(–) 단추 있음', st & 0x20000)
    ck('탭이 둘', g.tabs and g.ntabs == 2, g.tabs and g.ntabs)
    ck('처음에는 고른 키도 넣어 둔 것도 없음', g.key == NONE and g.cur == NONE and g.count == 0 and not g.delon, (g.key, g.cur, g.count))
    ck('키 고르기 단추가 둘', g.pickh and g.picki)
    ck('Fn 안내', g.note == FN, g.note)
    ck('안내 글 (키를 고르기 전)', g.hint == HINT0, g.hint)
    ck('상태 줄은 비어 있음', g.status == '', g.status)
    ck('설정 탭이 가려져 있을 때는 그 안의 칸이 잠겨 있음', not g.timeon)
    g.tab(1)
    ck('길게 누르기는 켜져 있고 시간은 0.35초', g.long == 1 and g.time == '0.35초' and g.timeon, (g.long, g.time, g.timeon))
    g.tab(0)
    ck('안내 글 두 가지 (관리자 권한, 다시 넣어야 하는 때)', ADMIN in g.alltext and ACCOUNT in g.alltext, g.alltext[-4:])
    ck('받지 않을 프로그램 목록은 비어 있음', g.excount == 0, g.excount)
    lk = link()
    ck('처음 켜면 자동으로 켜는 바로 가기를 만듦', lk is not None)
    ck('바로 가기 대상은 프로그램', lk and lk[0].lower() == exe.lower(), lk)
    ck('바로 가기 인수는 스크립트와 /background', lk and lk[1] == '"%s" /background' % script, lk)
    ck('바로 가기 작업 폴더', lk and lk[2].lower() == os.path.dirname(script).lower(), lk)
    ck('바로 가기 그림', lk and lk[3].lower().startswith(os.path.join(os.path.dirname(script), 'Keystamp.ico').lower()), lk)
    ck('설정에 자동으로 켜기 = 1', ini('AutoStart') == '1', ini('AutoStart'))
    ck('체크 칸이 켜져 있음', g.auto == 1, g.auto)
    g.click('저장'); ck('키를 고르지 않고 저장하면 안내', g.status == '넣을 키를 먼저 골라 주세요.', g.status)

    # --- 체크 칸으로 끄고 켜기
    g.tab(1)
    g.click('윈도우를 켤 때 자동으로 켜기', .8)
    ck('끄면 바로 가기가 없어지고 설정 = 0', not os.path.exists(LINK) and ini('AutoStart') == '0' and g.auto == 0, (ini('AutoStart'), g.auto))
    ck('끈 뒤 안내', g.status == '윈도우를 켤 때 자동으로 켜지 않습니다.', g.status)
    start()
    g = Win(); g.tab(1)
    ck('꺼 둔 채 다시 켜도 바로 가기를 만들지 않음', not os.path.exists(LINK) and g.auto == 0)
    g.click('윈도우를 켤 때 자동으로 켜기', .8)
    ck('다시 켜면 바로 가기가 생김', os.path.exists(LINK) and ini('AutoStart') == '1' and g.auto == 1)
    ck('켠 뒤 안내', g.status == '윈도우를 켤 때 자동으로 켜집니다.', g.status)

    # --- 길게 누르기를 끄고 켜기, 시간 바꾸기
    g.click(LONG)
    ck('길게 누르기를 끄면 설정 = 0, 시간 칸이 잠기고 안내 글이 바뀜',
       ini('LongPress') == '0' and g.long == 0 and not g.timeon and g.hint == '누르고 있을 키를 고르거나 길게 누르기를 켜야 써집니다.'
       and g.status == '길게 누르기를 껐습니다.', (ini('LongPress'), g.long, g.timeon, g.hint, g.status))
    g.click(LONG)
    ck('다시 켜면 설정 = 1이고 안내 글이 돌아옴', ini('LongPress') == '1' and g.long == 1 and g.timeon and g.hint == HINT0
       and g.status == '길게 누르기를 켰습니다.', (ini('LongPress'), g.long, g.timeon, g.hint, g.status))
    g.pick_time(5)
    ck('시간을 0.5초로 바꾸면 설정에 적힘', ini('HoldMs') == '500' and g.status == '길게 누르는 시간을 0.5초로 바꿨습니다.', (ini('HoldMs'), g.status))

    # --- 길게 누르기를 받지 않을 프로그램
    g.exadd('')
    ck('빈 칸으로 추가를 누르면 안내', g.status.startswith('켜져 있는 프로그램에서 고르거나') and g.excount == 0, g.status)
    g.exadd('notepad')
    ck('이름만 적으면 .exe 를 붙여 넣음', g.exitems() == ['notepad.exe'] and ini('Exclude') == 'notepad.exe' and g.exbox == ''
       and g.status == 'notepad.exe에서는 길게 누르기를 받지 않습니다.', (g.exitems(), ini('Exclude'), g.exbox, g.status))
    g.exadd(r'C:\Games\Some Game.exe')
    ck('경로를 적으면 파일 이름만 넣음', g.exitems() == ['notepad.exe', 'Some Game.exe'] and ini('Exclude') == 'notepad.exe|Some Game.exe', (g.exitems(), ini('Exclude')))
    g.exadd('NOTEPAD.EXE')
    ck('이미 있는 것은 다시 넣지 않음', g.excount == 2, g.exitems())
    g.exdel(-1)
    ck('고르지 않고 빼기를 누르면 그대로', g.excount == 2, g.exitems())
    g.exdel(0)
    ck('골라서 빼면 목록과 설정에서 빠짐', g.exitems() == ['Some Game.exe'] and ini('Exclude') == 'Some Game.exe'
       and g.status == '목록에서 뺐습니다: notepad.exe', (g.exitems(), ini('Exclude'), g.status))
    helper = subprocess.Popen([sys.executable, '-c', "import tkinter as t; r = t.Tk(); r.title('helper window'); r.mainloop()"]); time.sleep(2.5)
    settext(g.cb[1], 'typed')
    run = g.running()
    ck('목록을 펼치면 켜져 있는 프로그램이 나오고 적던 글은 그대로', len(run) >= 1 and all(x.lower().endswith('.exe') for x in run) and g.exbox == 'typed', (run, g.exbox))
    helper.kill(); helper = None; settext(g.cb[1], '')
    start()
    g = Win()
    ck('다시 켜도 시간과 목록이 그대로', g.time == '0.5초' and g.exitems() == ['Some Game.exe'] and g.long == 1, (g.time, g.exitems(), g.long))

    # --- 설정 파일의 값이 이상할 때
    stop(); setini('', HoldMs='9999', LongPress='0', Exclude='a.exe||b.exe|'); start(); g = Win(); g.tab(1)
    ck('시간이 너무 크면 고를 수 있는 가장 긴 시간(1초), 빈 이름은 건너뜀', g.time == '1초' and g.long == 0 and not g.timeon and g.exitems() == ['a.exe', 'b.exe'], (g.time, g.long, g.exitems()))
    stop(); setini('', HoldMs='abc'); start(); g = Win(); g.tab(1)
    ck('시간이 숫자가 아니면 0.35초', g.time == '0.35초' and g.long == 1 and g.timeon and g.excount == 0, (g.time, g.long, g.timeon))
    ck('오류 창 없음 (설정 칸 시험 뒤)', not errors(), errors())

    # --- 여러 가지 키를 읽음. 키 번호 이름이 아닌 파일은 건드리지 않음
    stop()
    put('vk50sc019.dat', '통관번호\n' + P); put('vk41sc01E.dat', '계좌번호\n' + A); put('P.dat', '다른 파일\n' + 'other')
    put('vk31sc002.dat', '숫자 키\n' + 'one-1'); put('vk78sc043.dat', '\n' + 'f9-content')
    open(os.path.join(D, 'vk32sc003.dat'), 'wb').write(b'not-a-real-file')
    open(os.path.join(D, 'note.dat'), 'wb').write(b'x')
    start()
    g = Win()
    ck('키 번호 이름이 아닌 파일은 그대로 둠', dats() == ['P.dat', 'note.dat', 'vk31sc002.dat', 'vk32sc003.dat', 'vk41sc01E.dat', 'vk50sc019.dat', 'vk78sc043.dat'] and reveal('P.dat') == '다른 파일\nother', dats())
    ck('다섯 키가 목록에 있음', g.count == 5, g.count)
    ck('오류 창 없음 (읽은 뒤)', not errors(), errors())
    g.row(0); ck('첫 줄 = 숫자 1 키', g.cur == '1' and g.name == '숫자 키' and g.delon, (g.cur, g.name))
    g.row(1); ck('둘째 줄 = 읽지 못한 파일의 키 (이름 없음)', g.cur == '2' and g.name == '' and g.delon, (g.cur, g.name))
    g.row(2); ck('셋째 줄 = P', g.cur == 'P' and g.name == '통관번호', (g.cur, g.name))
    ck('저장한 내용은 창에 보여 주지 않음', g.text == '')
    g.row(3); ck('넷째 줄 = A', g.cur == 'A' and g.name == '계좌번호', (g.cur, g.name))
    g.row(4); ck('다섯째 줄 = F9 (이름 없음)', g.cur == 'F9' and g.name == '', (g.cur, g.name))

    # --- 이름만 고치기, 내용 바꾸기, 저장 실패, 읽지 못한 것 다시 넣기, 지우기
    g.row(2); settext(g.ed[0], '새 이름'); g.click('저장')
    ck('이름만 고침', g.status == 'P에 저장했습니다.' and reveal('vk50sc019.dat') == '새 이름\n' + P, (g.status, reveal('vk50sc019.dat')))
    ck('저장한 뒤 칸이 비고 고른 키도 풀림', g.name == g.text == '' and g.cur == NONE and not g.delon, (g.name, g.text, g.cur))
    g.row(3); settext(g.ed[1], 'new-A-77'); g.click('저장')
    ck('내용을 바꿈', g.status == 'A에 저장했습니다.' and reveal('vk41sc01E.dat') == '계좌번호\nnew-A-77', reveal('vk41sc01E.dat'))
    ck('임시 파일이 남지 않음', not tmp(), tmp())
    os.chmod(os.path.join(D, 'vk41sc01E.dat'), 0o444)
    g.row(3); settext(g.ed[1], 'must-not-be-saved'); g.click('저장')
    ck('저장하지 못하면 알리고, 전에 넣어 둔 내용은 그대로 남음', g.status == 'A에 저장하지 못했습니다.' and reveal('vk41sc01E.dat') == '계좌번호\nnew-A-77' and not tmp(),
       (g.status, reveal('vk41sc01E.dat'), tmp()))
    os.chmod(os.path.join(D, 'vk41sc01E.dat'), 0o666); settext(g.ed[1], '')
    g.row(1); g.click('저장')
    ck('읽지 못한 키는 내용을 다시 넣으라고 안내', g.status == '저장된 내용을 읽지 못했습니다. 내용을 다시 넣어 주세요.', g.status)
    settext(g.ed[0], '둘'); settext(g.ed[1], 'two-2'); g.click('저장')
    ck('다시 넣으면 저장됨', g.status == '2에 저장했습니다.' and reveal('vk32sc003.dat') == '둘\ntwo-2', (g.status, reveal('vk32sc003.dat')))
    raw = b''.join(open(os.path.join(D, f), 'rb').read() for f in dats() if f.startswith('vk'))
    ck('파일에 내용과 이름이 그대로 보이지 않음', not any(x.encode(c) in raw for x in ('123456', '110-222', 'new-A', 'two-2', '새 이름', '계좌번호') for c in ('utf-8', 'utf-16-le')))
    g.row(4); g.click('지우기', .3); ok = answer(False)
    ck('지울지 묻고, 아니요면 그대로', ok and 'vk78sc043.dat' in dats() and g.count == 5, dats())
    put('vk5Dsc043.dat', '옛것\nstale-9')      # 같은 자리에 남은 옛 파일 (키 번호가 바뀌어 다시 저장했는데 옛 파일을 지우지 못했을 때)
    with open(os.path.join(D, 'vk5Dsc043.dat'), 'rb'):       # 그 옛 파일을 다른 프로그램이 잡고 있어 지워지지 않는 동안
        g.row(4); g.click('지우기', .3); ok = answer(True)
        stuck = (ok, [f for f in dats() if 'sc043' in f.lower()], g.count, g.status, reveal('vk78sc043.dat') is not None)
    ck('남은 옛 파일을 지우지 못하면 알리고, 지금 내용은 그대로 둠',
       stuck == (True, ['vk5Dsc043.dat', 'vk78sc043.dat'], 5, 'F9에 넣은 내용을 지우지 못했습니다.', True), stuck)
    g.row(4); g.click('지우기', .3); ok = answer(True)
    ck('예면 지움 (같은 자리에 남은 옛 파일도)', ok and not [f for f in dats() if 'sc043' in f.lower()] and g.count == 4 and g.status == 'F9에 넣은 내용을 지웠습니다.', (dats(), g.count, g.status))

    # --- 창을 다시 열 때와 닫을 때
    g.row(0); settext(g.ed[1], 'typing-now'); w0 = g.w
    tray_open()
    ck('창이 열려 있을 때 트레이 그림을 눌러도 치던 내용과 고른 키가 그대로', entry() == w0 and wtext(g.ed[1]) == 'typing-now' and g.cur == '1', (entry() == w0, wtext(g.ed[1]), g.cur))
    settext(g.ed[0], '남기면 안 됨'); settext(g.ed[1], 'typed-but-not-saved')
    u.PostMessageW(W.HWND(g.w), 0x10, 0, None); time.sleep(.6)
    ck('X로 닫으면 창이 숨음', not u.IsWindowVisible(W.HWND(g.w)))
    ck('X로 닫으면 내용 칸과 이름 칸을 비움', wtext(g.ed[1]) == '' and wtext(g.ed[0]) == '', (wtext(g.ed[1]), wtext(g.ed[0])))
    ck('프로그램은 계속 켜져 있음', pr.poll() is None)
    ck('트레이 그림을 한 번 누르면 다시 열림', tray_open() and entry() == w0)
    g = Win()
    g.row(0); settext(g.ed[1], 'typed-but-not-saved-2')
    u.PostMessageW(W.HWND(g.w), 0x111, 2, None); time.sleep(.6)
    ck('Esc로 닫으면 창이 숨고 내용 칸을 비움', not u.IsWindowVisible(W.HWND(g.w)) and wtext(g.ed[1]) == '', wtext(g.ed[1]))
    tray_open(); g = Win()
    settext(g.ed[1], 'keep-while-minimized')
    u.PostMessageW(W.HWND(g.w), 0x112, 0xF020, None); time.sleep(.5)
    ck('내리면(–) 치던 내용은 그대로', u.IsIconic(W.HWND(g.w)) and wtext(g.ed[1]) == 'keep-while-minimized', wtext(g.ed[1]))
    ck('내려 둔 창도 트레이 그림을 누르면 다시 뜸', tray_open() and not u.IsIconic(W.HWND(g.w)) and wtext(g.ed[1]) == 'keep-while-minimized', wtext(g.ed[1]))
    settext(g.ed[1], '')

    # --- 키 고르기 도중에 창이 앞에 있지 않으면 그만둠 (이 데스크톱에서는 창을 앞으로 가져올 수 없다)
    before = ini('Key')
    for nm, h in (('누르고 있을 키', g.pickh), ('넣을 키', g.picki)):
        u.PostMessageW(W.HWND(h), 0xF5, 0, None); time.sleep(.8)
        ck(nm + ': 창이 앞에 있지 않으면 고르기를 그만둠', wtext(h) == '키 고르기' and u.IsWindowEnabled(W.HWND(h)), wtext(h))
    ck('그만둔 뒤 안내와 고른 키가 그대로', g.note == FN and g.cur == NONE and g.status == '' and ini('Key') == before, (g.note, g.cur, g.status, ini('Key')))
    ck('오류 창 없음 (설정 창 시험 뒤)', not errors(), errors())

    # --- 저장해 둔 '누르고 있을 키'가 쓸 수 없는 키이면 받지 않음
    for spec, want, note, why in (('vk14sc03A', 'Caps Lock', FN, 'Caps Lock 은 받음'), ('vk4Bsc025', NONE, DROPPED, '글자 키(K)는 받지 않고, 풀었다고 알림'),
                                  ('vk20sc039', NONE, DROPPED, '스페이스는 받지 않음'), ('vk31sc002', NONE, DROPPED, '숫자 키는 받지 않음'),
                                  ('vk61sc04F', NONE, DROPPED, '숫자판 키는 받지 않음'), ('vk5Bsc15B', '왼쪽 Windows 키', FN, '왼쪽 Windows 키는 받음'),
                                  ('vk77sc042', 'F8', FN, 'F8 은 받음'), ('zz', NONE, FN, '이상한 값은 받지 않음')):
        stop(); setini(spec); start()
        g = Win(); ck('고른 키: ' + why, g.key == want and g.note == note and pr.poll() is None, (g.key, g.note))
    stop(); setini('vk14sc03A'); start(); g = Win()
    ck('안내 글에 고른 키가 나옴', g.hint == 'Caps Lock + 넣어 둔 키, 또는 넣어 둔 키만 살짝 길게 누르면 써집니다.', g.hint)
    stop(); setini('vk14sc03A', LongPress='0'); start(); g = Win()
    ck('길게 누르기를 꺼 두면 안내 글에서 빠짐', g.hint == 'Caps Lock + 넣어 둔 키를 누르면 써집니다.', g.hint)

    stop(); setini('vk5Bsc15B'); put('vk4Csc026.dat', '엘\nlll'); start(); g = Win()
    n = g.count
    rows = {}
    for i in range(n):
        g.row(i); rows[g.cur] = i
    g.row(rows['L']); settext(g.ed[0], '엘2'); g.click('저장')
    ck('Windows 키를 골랐을 때 L 에 저장하면 바꾸지 못한다는 안내와 주의 그림', g.status == 'L에 저장했습니다. ' + STAYS % ('L', '화면 잠금', 'L') and g.warn, (g.status, g.warn))
    g.row(rows['A']); settext(g.ed[0], '에이'); g.click('저장')
    ck('다른 키에는 그 안내가 없고 주의 그림도 사라짐', g.status == 'A에 저장했습니다.' and not g.warn, (g.status, g.warn))
    g.row(rows['L']); ck('목록에서 L 을 고르면 바꾸지 못한다는 안내', g.status == STAYS % ('L', '화면 잠금', 'L') and g.warn, (g.status, g.warn))
    g.row(rows['A']); ck('목록에서 A 를 고르면 빠른 설정 대신 써진다는 안내', g.status in ['왼쪽 Windows 키 + A의 원래 기능(%s) 대신 내용이 써집니다.' % x for x in ('빠른 설정', '알림 센터')] and g.warn, (g.status, g.warn))
    # 설정 탭에서 길게 누르기를 끄고 켤 때: L 은 길게 눌러야만 쓸 수 있으므로 어떻게 되는지 함께 알린다
    g.row(rows['L']); g.tab(1); g.click(LONG)
    ck('L 을 골라 둔 채 길게 누르기를 끄면 L 의 안내도 바뀜', g.status == '길게 누르기를 껐습니다. 왼쪽 Windows 키 + L의 원래 기능(화면 잠금)은 바꾸지 못합니다. 다른 키를 고르거나 길게 누르기를 켜 주세요.' and g.warn, (g.status, g.warn))
    g.click(LONG); g.tab(0)
    ck('다시 켜면 길게 누르라는 안내로 돌아옴', g.status == '길게 누르기를 켰습니다. ' + STAYS % ('L', '화면 잠금', 'L') and g.warn, (g.status, g.warn))
    g.row(rows['A']); g.click(LONG)
    ck('겹치는 다른 키를 골라 두었을 때도 안내가 남음', g.status.startswith('길게 누르기를 껐습니다. 왼쪽 Windows 키 + A의 원래 기능(') and g.warn, (g.status, g.warn))
    g.click(LONG); settext(g.ed[0], '에이'); g.click('저장'); g.tab(1); g.click(LONG)
    ck('고른 키가 없어도 넣어 둔 L 이 어떻게 되는지 알림', g.cur == '아직 고르지 않음' and g.status == '길게 누르기를 껐습니다. L의 원래 기능은 바꾸지 못합니다.' and g.warn, (g.cur, g.status, g.warn))
    g.click(LONG); g.tab(0)
    ck('길게 누르기를 켜면 주의 그림이 사라짐', g.status == '길게 누르기를 켰습니다.' and not g.warn, (g.status, g.warn))
    stop(); setini('vk5Bsc15B', LongPress='0'); start(); g = Win(); g.row(rows['L'])
    ck('길게 누르기를 꺼 두었으면 L 의 안내가 달라짐', g.status == '왼쪽 Windows 키 + L의 원래 기능(화면 잠금)은 바꾸지 못합니다. 다른 키를 고르거나 길게 누르기를 켜 주세요.' and g.warn, (g.status, g.warn))
    stop(); setini('vk14sc03A'); start(); g = Win(); g.row(rows['L']); g.row(rows['A'])
    ck('Caps Lock 을 골랐으면 겹치는 단축키 안내가 없음', g.status == '' and not g.warn, (g.status, g.warn))

    # --- 켜는 방식에 따른 창
    start('/background')
    ck('자동으로 켜질 때(/background)는 창이 없음', not entry() and pr.poll() is None)
    ck('그때도 트레이로 열림', tray_open() and entry())
    start('/background')
    first = pr; pr = subprocess.Popen([exe, script, D]); lim = time.time() + 15
    while not entry() and time.time() < lim: time.sleep(.3)
    time.sleep(.5)
    ck('뒤에서 켜져 있을 때 한 번 더 실행하면(바로 가기를 누른 것) 설정 창이 열리고 하나만 남음',
       entry() and first.poll() is not None and pr.poll() is None and not errors(), (bool(entry()), first.poll(), pr.poll(), errors()))
    start()
    ck('넣어 둔 것이 있어도 직접 켜면 설정 창', entry())
    for f in dats(): os.remove(os.path.join(D, f))
    start('/background')
    ck('넣어 둔 것이 없어도 자동으로 켜질 때는 창이 없음', not entry() and pr.poll() is None)

    # --- 바로 가기 스스로 고치기
    stop(); open(INI, 'w', encoding='ascii').write('[General]\nAutoStart=1\nLang=ko\n'); mklink(r'C:\Windows\notepad.exe', 'old')
    start('/background')
    lk = link()
    ck('옛 위치를 가리키는 바로 가기를 지금 위치로 고침', lk and lk[0].lower() == exe.lower() and lk[1] == '"%s" /background' % script, lk)
    stop(); os.remove(LINK)
    start('/background')
    ck('쓰는 사람이 바로 가기를 지웠으면 다시 만들지 않고 꺼 둠', not os.path.exists(LINK) and ini('AutoStart') == '0', ini('AutoStart'))
    start('/background')
    ck('꺼 둔 상태가 유지됨', not os.path.exists(LINK) and ini('AutoStart') == '0')

    # --- 켜져 있는 동안 저장 폴더가 지워졌을 때: 내용을 저장하거나 설정을 바꾸면 폴더부터 다시 만든다
    stop(); setini('vk14sc03A'); put('vk50sc019.dat', '통관번호\n' + P); start(); g = Win()
    shutil.rmtree(D, ignore_errors=True); was = os.path.isdir(D)
    g.row(0); settext(g.ed[1], 'after-delete'); g.click('저장')
    ck('저장 폴더가 지워져도 저장됨', not was and g.status == 'P에 저장했습니다.' and reveal('vk50sc019.dat') == '통관번호\nafter-delete',
       (was, g.status, reveal('vk50sc019.dat')))
    shutil.rmtree(D, ignore_errors=True); was = os.path.isdir(D)
    g.tab(1); g.click(LONG)
    ck('저장 폴더가 지워져도 바꾼 설정이 적힘', not was and ini('LongPress') == '0', (was, ini('LongPress')))
    stop(); os.makedirs(D, exist_ok=True)

    # --- 영어 화면
    stop(); setini('vk5Bsc15B', Lang='en'); put('vk50sc019.dat', 'Customs\n' + P); start(); g = Win()
    ck('영어: 단추', g.w and g.pickh and g.picki and all(x in g.bt for x in ('Save', 'Delete', 'Add', 'Remove')), [t for t, h in g.btl])
    ck('영어: 누르고 있을 키 이름과 안내', g.w and g.key == 'Left Windows' and g.note == 'The Fn key cannot be chosen. Fn is handled inside the keyboard and Windows never sees it.'
       and g.hint == 'Hold Left Windows and press a key that has text, or just press that key a little longer.', g.w and (g.key, g.note, g.hint))
    ck('영어: 시간 칸', g.w and g.time == '0.35 s', g.w and g.time)
    if g.w:
        g.row(0); settext(g.ed[0], 'Customs no'); g.click('Save')
    ck('영어: 저장 안내', g.w and g.status == 'Saved to P.' and reveal('vk50sc019.dat') == 'Customs no\n' + P, g.w and g.status)
    han = [t for t in g.alltext + [t for t, h in g.btl] if re.search('[가-힣]', t)]
    ck('영어: 화면에 한글이 남아 있지 않음', g.w and not han, han)
    ck('오류 창 없음 (끝)', not errors(), errors())
except Exception:
    res.append(False); say('시험 도중 오류'); say(traceback.format_exc())
finally:
    stop()
    if helper: helper.kill()
    shutil.rmtree(D, ignore_errors=True)
say('결과: %d/%d' % (sum(res), len(res)))
out.close()
sys.exit(0 if all(res) else 1)
