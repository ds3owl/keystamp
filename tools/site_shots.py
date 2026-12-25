"""사이트(docs/media)에 실을 설정 창 그림 둘을 뽑는다. 실제 데스크톱에서 그리되 창은 화면 밖 자리에 포커스 없이 띄운다.
자료는 지어낸 것만 쓴다 (tests/mkdata.py). 사용: site_shots.py <exe> <ahk> <ko 또는 en> <그림 파일 앞부분>   → 앞부분-keys.png, 앞부분-settings.png"""
import ctypes as C, ctypes.wintypes as W, os, shutil, struct, subprocess, sys, tempfile, time
from PIL import Image
exe, script = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); lang, png = sys.argv[3], os.path.abspath(sys.argv[4])
HERE = os.path.dirname(os.path.abspath(__file__))
data = tempfile.mkdtemp(prefix='keystamp_shots_'); log = os.path.join(data, 'log.txt')
C.WinDLL('shcore').SetProcessDpiAwareness(2)
u = C.WinDLL('user32'); g32 = C.WinDLL('gdi32'); k32 = C.WinDLL('kernel32'); dwm = C.WinDLL('dwmapi')
u.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]; u.SendMessageW.restype = C.c_ssize_t
u.GetDC.restype = W.HDC; u.GetDC.argtypes = [W.HWND]
g32.CreateCompatibleDC.restype = W.HDC; g32.CreateCompatibleDC.argtypes = [W.HDC]
g32.CreateDIBSection.restype = W.HBITMAP; g32.CreateDIBSection.argtypes = [W.HDC, C.c_void_p, C.c_uint, C.POINTER(C.c_void_p), W.HANDLE, W.DWORD]
g32.SelectObject.argtypes = [W.HDC, W.HGDIOBJ]; g32.SelectObject.restype = W.HGDIOBJ
u.PrintWindow.argtypes = [W.HWND, W.HDC, C.c_uint]
u.GetForegroundWindow.restype = W.HWND
dwm.DwmGetWindowAttribute.argtypes = [W.HWND, W.DWORD, C.c_void_p, W.DWORD]
k32.OpenProcess.restype = W.HANDLE
k32.VirtualAllocEx.restype = C.c_void_p; k32.VirtualAllocEx.argtypes = [W.HANDLE, C.c_void_p, C.c_size_t, W.DWORD, W.DWORD]
k32.WriteProcessMemory.argtypes = [W.HANDLE, C.c_void_p, C.c_void_p, C.c_size_t, C.c_void_p]
k32.VirtualFreeEx.argtypes = [W.HANDLE, C.c_void_p, C.c_size_t, W.DWORD]
CB = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)


class BIH(C.Structure):
    _fields_ = [('biSize', W.DWORD), ('w', C.c_long), ('h', C.c_long), ('planes', W.WORD), ('bits', W.WORD), ('comp', W.DWORD),
                ('size', W.DWORD), ('a', C.c_long), ('b', C.c_long), ('c', W.DWORD), ('d', W.DWORD)]


def cls(h):
    b = C.create_unicode_buffer(80); u.GetClassNameW(W.HWND(h), b, 80); return b.value


def shot(h, path):
    """창을 그림으로. 보이지 않는 테두리(크기 조절 자리)는 잘라 낸다."""
    r = W.RECT(); u.GetWindowRect(W.HWND(h), C.byref(r)); w, hh = r.right - r.left, r.bottom - r.top
    f = W.RECT(); dwm.DwmGetWindowAttribute(W.HWND(h), 9, C.byref(f), C.sizeof(f))
    dc = u.GetDC(None); mem = g32.CreateCompatibleDC(dc)
    bi = BIH(C.sizeof(BIH), w, -hh, 1, 32, 0, 0, 0, 0, 0, 0); bits = C.c_void_p()
    bmp = g32.CreateDIBSection(dc, C.byref(bi), 0, C.byref(bits), None, 0); g32.SelectObject(mem, bmp)
    u.PrintWindow(W.HWND(h), mem, 2)
    im = Image.frombuffer('RGBA', (w, hh), C.string_at(bits, w * hh * 4), 'raw', 'BGRA', 0, 1).convert('RGB')
    im = im.crop((f.left - r.left, f.top - r.top, f.right - r.left, f.bottom - r.top))
    # 화면 밖에서 그리면 창 테두리 자리가 검게 남는다. 왼쪽, 오른쪽, 아래의 검은 줄을 잘라 낸다.
    px = im.load(); w, hh = im.size; a, b, c = 0, w, hh; my = hh * 2 // 3
    while px[a, my] == (0, 0, 0): a += 1
    while px[b - 1, my] == (0, 0, 0): b -= 1
    while px[w // 2, c - 1] == (0, 0, 0): c -= 1
    im = im.crop((a, 0, b, c)); im.save(path, optimize=True)
    return im.size


def lv_select(lv, row):
    pid = W.DWORD(); u.GetWindowThreadProcessId(W.HWND(lv), C.byref(pid))
    hp = k32.OpenProcess(0x38, False, pid.value); mem = k32.VirtualAllocEx(hp, None, 128, 0x3000, 4)
    for rr, state in ((-1, 0), (row, 3)):
        raw = struct.pack('IiiII', 8, max(rr, 0), 0, state, 3).ljust(128, b'\0')
        k32.WriteProcessMemory(hp, mem, raw, len(raw), None)
        u.SendMessageW(W.HWND(lv), 0x102B, W.WPARAM(rr & 0xFFFFFFFFFFFFFFFF), C.c_void_p(mem))
    k32.VirtualFreeEx(hp, mem, 0, 0x8000); k32.CloseHandle(hp); time.sleep(.3)


subprocess.run([sys.executable, '-X', 'utf8', os.path.join(HERE, '..', 'tests', 'mkdata.py'), data, lang], check=True)
fg = u.GetForegroundWindow()
pr = subprocess.Popen([exe, '/ErrorStdOut=UTF-8', '/include', os.path.join(HERE, 'site_inc.ahk'), script, data, '/background'], env=dict(os.environ, QI_TEST_OUT=log))
try:
    w = 0; lim = time.time() + 15
    while not w and time.time() < lim:
        time.sleep(.3)
        try:
            for line in open(log, encoding='utf-8-sig').read().splitlines():
                if line.startswith('Built|'): w = int(line.split('|')[1])
                if line.startswith('ERROR'): print(line)
        except OSError: pass
    if not w: raise SystemExit('설정 창을 만들지 못함')
    k = []
    def en(h, l): k.append((cls(h), h)); return True
    u.EnumChildWindows(W.HWND(w), CB(en), 0)
    lv = [h for c, h in k if c == 'SysListView32'][0]; tab = [h for c, h in k if c == 'SysTabControl32'][0]
    lv_select(lv, 1)
    print('keys', shot(w, png + '-keys.png'))
    # '윈도우를 시작할 때 실행' 은 기본으로 켜져 있다. 시험용 자료는 시작 폴더를 건드리지 않으려고 꺼 두므로, 그림에서는 표시만 기본 모양으로 맞춘다 (누른 것이 아니라서 설정은 바뀌지 않는다).
    checks = [h for c, h in k if c == 'Button' and u.GetWindowLongW(W.HWND(h), -16) & 0xF == 3]
    u.SendMessageW(W.HWND(checks[-1]), 0xF1, 1, None)
    u.SendMessageW(W.HWND(tab), 0x1330, 1, None); time.sleep(.5)
    u.SendMessageW(W.HWND(w), 0x0128, (1 | (1 << 16)), None); time.sleep(.2)      # 포커스 점선은 감춘다 (WM_UPDATEUISTATE, UIS_SET, UISF_HIDEFOCUS)
    print('settings', shot(w, png + '-settings.png'))
    r = W.RECT(); u.GetWindowRect(W.HWND(w), C.byref(r)); print('off screen', r.left < -10000, '| foreground unchanged', u.GetForegroundWindow() == fg)
finally:
    pr.kill(); time.sleep(.3); shutil.rmtree(data, ignore_errors=True)
