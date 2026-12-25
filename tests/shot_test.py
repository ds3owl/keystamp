"""보이지 않는 데스크톱에서 설정 창의 두 탭을 그림으로 뽑고, 저장 폴더를 읽혀 본다 (내용은 읽지 않는다).
사용: shot_test.py <exe> <ahk> <저장 폴더> <그림 파일 앞부분> <결과 파일>   → 앞부분_1.png, 앞부분_2.png"""
import ctypes as C, ctypes.wintypes as W, os, struct, subprocess, sys, time, traceback
from PIL import Image
exe, script, data, png, outp = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3], sys.argv[4], sys.argv[5]
out = open(outp, 'w', encoding='utf-8')
C.WinDLL('shcore').SetProcessDpiAwareness(2)
u = C.WinDLL('user32'); g32 = C.WinDLL('gdi32'); k32 = C.WinDLL('kernel32')
u.FindWindowW.restype = W.HWND
u.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, C.c_void_p]; u.SendMessageW.restype = C.c_ssize_t
u.GetDC.restype = W.HDC; u.GetDC.argtypes = [W.HWND]
g32.CreateCompatibleDC.restype = W.HDC; g32.CreateCompatibleDC.argtypes = [W.HDC]
g32.CreateDIBSection.restype = W.HBITMAP; g32.CreateDIBSection.argtypes = [W.HDC, C.c_void_p, C.c_uint, C.POINTER(C.c_void_p), W.HANDLE, W.DWORD]
g32.SelectObject.argtypes = [W.HDC, W.HGDIOBJ]; g32.SelectObject.restype = W.HGDIOBJ
u.PrintWindow.argtypes = [W.HWND, W.HDC, C.c_uint]
k32.OpenProcess.restype = W.HANDLE
k32.VirtualAllocEx.restype = C.c_void_p; k32.VirtualAllocEx.argtypes = [W.HANDLE, C.c_void_p, C.c_size_t, W.DWORD, W.DWORD]
k32.WriteProcessMemory.argtypes = [W.HANDLE, C.c_void_p, C.c_void_p, C.c_size_t, C.c_void_p]
k32.VirtualFreeEx.argtypes = [W.HANDLE, C.c_void_p, C.c_size_t, W.DWORD]
CB = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)


def say(*a): out.write(' '.join(str(x) for x in a) + '\n'); out.flush()
def wtext(h): b = C.create_unicode_buffer(600); u.SendMessageW(W.HWND(h), 0x0D, 600, C.cast(b, C.c_void_p)); return b.value
def cls(h): b = C.create_unicode_buffer(80); u.GetClassNameW(W.HWND(h), b, 80); return b.value


class BIH(C.Structure):
    _fields_ = [('biSize', W.DWORD), ('w', C.c_long), ('h', C.c_long), ('planes', W.WORD), ('bits', W.WORD), ('comp', W.DWORD),
                ('size', W.DWORD), ('a', C.c_long), ('b', C.c_long), ('c', W.DWORD), ('d', W.DWORD)]


def shot(h, path):
    r = W.RECT(); u.GetWindowRect(W.HWND(h), C.byref(r)); w, hh = r.right - r.left, r.bottom - r.top
    dc = u.GetDC(None); mem = g32.CreateCompatibleDC(dc)
    bi = BIH(C.sizeof(BIH), w, -hh, 1, 32, 0, 0, 0, 0, 0, 0); bits = C.c_void_p()
    bmp = g32.CreateDIBSection(dc, C.byref(bi), 0, C.byref(bits), None, 0); g32.SelectObject(mem, bmp)
    ok = u.PrintWindow(W.HWND(h), mem, 2)
    Image.frombuffer('RGBA', (w, hh), C.string_at(bits, w * hh * 4), 'raw', 'BGRA', 0, 1).convert('RGB').save(path)
    return ok, w, hh


def lv_select(lv, row):
    pid = W.DWORD(); u.GetWindowThreadProcessId(W.HWND(lv), C.byref(pid))
    hp = k32.OpenProcess(0x38, False, pid.value); mem = k32.VirtualAllocEx(hp, None, 128, 0x3000, 4)
    for rr, state in ((-1, 0), (row, 3)):
        raw = struct.pack('IiiII', 8, max(rr, 0), 0, state, 3).ljust(128, b'\0')
        k32.WriteProcessMemory(hp, mem, raw, len(raw), None)
        u.SendMessageW(W.HWND(lv), 0x102B, W.WPARAM(rr & 0xFFFFFFFFFFFFFFFF), C.c_void_p(mem))
    k32.VirtualFreeEx(hp, mem, 0, 0x8000); k32.CloseHandle(hp); time.sleep(.3)


pr = None
try:
    pr = subprocess.Popen([exe, script, data]); time.sleep(1.5)
    w = u.FindWindowW('AutoHotkeyGUI', 'Keystamp')
    say('window:', bool(w and u.IsWindowVisible(W.HWND(w))))
    k = []
    def en(h, l): k.append((cls(h), h)); return True
    u.EnumChildWindows(W.HWND(w), CB(en), 0)
    st = [h for c, h in k if c == 'Static']; ed = [h for c, h in k if c == 'Edit']; lv = [h for c, h in k if c == 'SysListView32'][0]
    n = u.SendMessageW(W.HWND(lv), 0x1004, 0, None)
    say('hold key label:', wtext(st[1])); say('hint:', wtext(st[4])); say('items in list:', n)
    say('files:', sorted(f for f in os.listdir(data) if f.lower().endswith('.dat')))
    for i in range(n):
        lv_select(lv, i)
        say('row', i, 'key:', wtext(st[6]), '| name length:', len(wtext(ed[0])), '| content box length:', len(wtext(ed[1])))
    errs = []
    def top(h, l):
        if cls(h) == '#32770' and u.IsWindowVisible(W.HWND(h)): errs.append(1)
        return True
    u.EnumWindows(CB(top), 0); say('error dialogs:', len(errs))
    if n: lv_select(lv, 0)
    say('shot 1:', shot(w, png + '_1.png'))
    tab = [h for c, h in k if c == 'SysTabControl32'][0]
    u.SendMessageW(W.HWND(tab), 0x1330, 1, None); time.sleep(.5)
    say('shot 2:', shot(w, png + '_2.png'))
except Exception:
    say(traceback.format_exc())
finally:
    if pr: pr.kill()
out.close()
