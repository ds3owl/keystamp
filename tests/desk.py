"""보이지 않는 별도 데스크톱을 만들어 그 안에서 시험 스크립트를 돌린다.
거기서 뜨는 창은 쓰는 사람의 화면에 나오지 않고 포커스도 가져가지 않는다. 키 입력은 흉내 내지 않는다(창 메시지만 쓴다).
사용: python desk.py <시험.py> [인수...]   (마지막에 결과 파일 경로가 덧붙는다)"""
import ctypes as C, ctypes.wintypes as W, os, subprocess, sys, time
u = C.WinDLL('user32', use_last_error=True); k = C.WinDLL('kernel32', use_last_error=True)
u.CreateDesktopW.restype = W.HANDLE
u.CreateDesktopW.argtypes = [W.LPCWSTR, W.LPCWSTR, C.c_void_p, W.DWORD, W.DWORD, C.c_void_p]


class SI(C.Structure):
    _fields_ = [('cb', W.DWORD), ('r', W.LPWSTR), ('desk', W.LPWSTR), ('title', W.LPWSTR), ('x', W.DWORD), ('y', W.DWORD),
                ('xs', W.DWORD), ('ys', W.DWORD), ('xc', W.DWORD), ('yc', W.DWORD), ('fill', W.DWORD), ('flags', W.DWORD),
                ('show', W.WORD), ('r2', W.WORD), ('r3', C.c_void_p), ('i', W.HANDLE), ('o', W.HANDLE), ('e', W.HANDLE)]


class PI(C.Structure):
    _fields_ = [('proc', W.HANDLE), ('thread', W.HANDLE), ('pid', W.DWORD), ('tid', W.DWORD)]


k.CreateProcessW.argtypes = [W.LPCWSTR, W.LPWSTR, C.c_void_p, C.c_void_p, W.BOOL, W.DWORD, C.c_void_p, W.LPCWSTR, C.POINTER(SI), C.POINTER(PI)]
name = 'qi_test_%d' % os.getpid()
desk = u.CreateDesktopW(name, None, None, 0, 0x10000000, None)
if not desk:
    print('데스크톱을 만들지 못함', C.get_last_error()); sys.exit(2)
out = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), 'desk_out_%s.txt' % os.path.splitext(os.path.basename(sys.argv[1]))[0])   # 시험마다 따로 두어 여럿을 함께 돌릴 수 있다
if os.path.exists(out): os.remove(out)
cmd = subprocess.list2cmdline([sys.executable, '-X', 'utf8'] + sys.argv[1:] + [out])
si = SI(); si.cb = C.sizeof(SI); si.desk = 'WinSta0\\' + name
pi = PI()
ok = k.CreateProcessW(None, C.create_unicode_buffer(cmd), None, None, False, 0x08000000, None, None, C.byref(si), C.byref(pi))
if not ok:
    print('시험을 시작하지 못함', C.get_last_error()); u.CloseDesktop(desk); sys.exit(2)
r = k.WaitForSingleObject(pi.proc, 900000)
if r != 0:
    print('시간 초과, 시험을 멈춤'); subprocess.run(['taskkill', '/F', '/T', '/PID', str(pi.pid)], capture_output=True)
code = W.DWORD(); k.GetExitCodeProcess(pi.proc, C.byref(code))
time.sleep(0.3)
u.CloseDesktop(desk)
sys.stdout.reconfigure(errors='replace')    # 결과에 이 콘솔의 글자표에 없는 글자가 있어도(영어 화면의 줄표 등) 멈추지 않는다
print(open(out, encoding='utf-8').read() if os.path.exists(out) else '(결과 파일 없음)')
print('exit', code.value)
sys.exit(0 if code.value == 0 else 1)
