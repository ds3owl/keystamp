"""설치 파일(Keystamp-Setup)을 시험한다: 조용히 설치, 파일·등록 정보·시작 메뉴, 덮어 설치(꺼 둔 채, 켜 둔 채, 다른 폴더로),
설치하지 못했을 때, 제거와 뒷정리, 자동 시작 바로 가기와 설정.
시험용 이름(Keystamp Test)과 시험 폴더로만 설치하고, 스크립트 자리에는 키를 지켜보지 않는 껍데기를 넣는다.
시험용 설치 파일은 시작프로그램 폴더와 설정 파일(settings.ini)도 시험 폴더의 것만 본다.
다른 폴더에서 돌고 있는 Keystamp, 그 자동 시작 바로 가기, 저장한 글은 건드리지 않으며 끝에서 그대로인지 확인한다.
공개용 설치 파일(dist\\Keystamp-Setup-<판>.exe)이 있으면 그것도 시험 폴더에 설치해 내용물을 대조하고 지운다.
관리자 권한으로 돌리면 설치 프로그램이 Keystamp 를 다시 켜지 않으므로, 보통 권한의 창에서 돌린다.
사용: python tests\\setup_test.py"""
import contextlib, ctypes, hashlib, os, re, shutil, subprocess, sys, time, winreg
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
TD = os.path.join(HERE, 'td_setup'); BUNDLE = os.path.join(TD, 'bundle'); START = os.path.join(TD, 'startup'); DATA = os.path.join(TD, 'data')
APP = os.path.join(TD, 'app'); APP2 = os.path.join(TD, '앱 é')    # é 는 한국어 윈도우의 ANSI 코드 페이지(949)에 없는 글자
REAL = os.path.join(TD, 'real'); LOG = os.path.join(TD, 'launched.txt'); SETUPLOG = os.path.join(TD, 'setup.log')
SRC = os.path.join(ROOT, 'dist', 'Keystamp')
NAME = 'Keystamp Test'; GUID = 'CB977DE7-DD21-4B0E-A7F6-4E8BA788837A'; REAL_GUID = 'EB1D3F6E-BED0-4743-9565-18288845AF10'
DEFAULT = os.path.join(os.environ['LOCALAPPDATA'], 'Programs', NAME)    # /DIR 없이 처음 설치할 때의 폴더. 시험은 쓰지 않는다
SETUP = os.path.join(ROOT, 'dist', 'Keystamp-Setup-test.exe')
MENU = os.path.join(os.environ['APPDATA'], 'Microsoft', 'Windows', 'Start Menu', 'Programs')
USER_LINK = os.path.join(MENU, 'Startup', 'Keystamp.lnk'); USER_DATA = os.path.join(os.environ['LOCALAPPDATA'], 'Keystamp')
SILENT = ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART']
AGAIN = '/background /resume'    # 설치 프로그램이 Keystamp 를 다시 켤 때 붙이는 인자
INI = os.path.join(DATA, 'settings.ini'); INI_TEXT = '[General]\r\nLang=ko\r\nAutoStart=1\r\nKey=vk15sc138\r\n[Other]\r\nAutoStart=1\r\n'
k32 = ctypes.WinDLL('kernel32', use_last_error=True); k32.CreateFileW.restype = ctypes.c_void_p; k32.CloseHandle.argtypes = [ctypes.c_void_p]
ok = bad = 0


def ps(cmd):
    r = subprocess.run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', '[Console]::OutputEncoding = [Text.Encoding]::UTF8; ' + cmd],
                       capture_output=True, text=True, encoding='utf-8', errors='replace', creationflags=subprocess.CREATE_NO_WINDOW)
    return (r.stdout or '').strip(), (r.stderr or '').strip()


def check(what, cond, got=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1
    print(('  통과  ' if cond else '  실패  ') + what + ('' if cond else '   [' + str(got) + ']'))


def procs():
    """돌고 있는 Keystamp.exe 의 (번호, 경로) 목록."""
    out, _ = ps("Get-CimInstance Win32_Process -Filter \"Name='Keystamp.exe'\" | ForEach-Object { $_.ProcessId.ToString() + '|' + $_.ExecutablePath }")
    return [(int(l.split('|')[0]), l.split('|', 1)[1]) for l in out.splitlines() if '|' in l]


def mine(): return [p for p in procs() if p[1].lower().startswith(TD.lower() + os.sep)]
def others(): return sorted(p for p in procs() if not p[1].lower().startswith(TD.lower() + os.sep))
def same(a, b): return os.path.normcase(a.rstrip('\\')) == os.path.normcase(b.rstrip('\\'))
def exe(folder): return os.path.join(folder, 'Keystamp.exe')
def script(folder): return os.path.join(folder, 'Keystamp.ahk')
def running(folder): return [pid for pid, path in procs() if same(path, exe(folder))]


def stop():
    """시험이 켠 것(시험 폴더의 Keystamp.exe)만 끈다."""
    for pid, _ in mine(): ps('Stop-Process -Id %d -Force' % pid)


def sha(path): return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def tree(folder):
    return {os.path.relpath(os.path.join(d, f), folder).lower(): sha(os.path.join(d, f)) for d, _, fs in os.walk(folder) for f in fs}


def holds(folder, bundle):
    """폴더에 묶음의 파일이 모두 그대로 들어 있는가."""
    got = tree(folder)
    return all(got.get(k) == v for k, v in tree(bundle).items())


def reg(guid):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Microsoft\Windows\CurrentVersion\Uninstall\{%s}_is1' % guid) as k:
            return {n: winreg.QueryValueEx(k, n)[0] for n in ('DisplayName', 'DisplayVersion', 'InstallLocation', 'Publisher')}
    except OSError: return None


def installed_to(folder):
    r = reg(GUID)
    return bool(r) and same(r['InstallLocation'], folder)


def target(link):
    out, _ = ps("(New-Object -ComObject WScript.Shell).CreateShortcut('%s').TargetPath" % link)
    return out


def make_link(folder):
    """그 폴더의 껍데기를 돌려, 프로그램이 만드는 것과 같은 자동 시작 바로 가기를 시험용 시작프로그램 폴더에 만든다."""
    run([exe(folder), '/ErrorStdOut=UTF-8', script(folder), '/link', MYLINK])
    return os.path.exists(MYLINK) and ('"%s" /background' % script(folder)).encode('utf-16-le') in open(MYLINK, 'rb').read()


def make_plain_link(link, to):
    """대상만 있는 바로 가기. 사람이 시작프로그램 폴더에 직접 넣은 것과 같다."""
    ps("$s = (New-Object -ComObject WScript.Shell).CreateShortcut('%s'); $s.TargetPath = '%s'; $s.Save()" % (link, to))


def write_ini():
    """프로그램의 IniWrite 처럼 UTF-16 으로 적은 시험용 설정 파일."""
    with open(INI, 'wb') as f: f.write(b'\xff\xfe' + INI_TEXT.encode('utf-16-le'))


def read_ini():
    try: return open(INI, 'rb').read()[2:].decode('utf-16-le')
    except OSError: return None


def user_state():
    """쓰는 사람의 것: 자동 시작 바로 가기의 해시, 저장 폴더의 파일 이름·크기·고친 때. 내용은 읽지 않는다."""
    link = sha(USER_LINK) if os.path.exists(USER_LINK) else None
    data = sorted((f, os.path.getsize(os.path.join(USER_DATA, f)), os.path.getmtime(os.path.join(USER_DATA, f))) for f in os.listdir(USER_DATA)) if os.path.isdir(USER_DATA) else None
    return link, data


def run(args, wait=120):
    return subprocess.run(args, capture_output=True, timeout=wait).returncode


def setup(*more): return run([SETUP] + SILENT + list(more))


def launched():
    """껍데기가 켜질 때마다 적은 '폴더 이름|인자' 줄들."""
    try: return open(LOG, encoding='utf-8').read().splitlines()
    except OSError: return []


def start(folder):
    """그 폴더의 껍데기를 인자 없이 켜고 번호를 돌려준다."""
    n = len(launched())
    subprocess.Popen([exe(folder)])
    until(lambda: len(launched()) > n)
    return running(folder)


@contextlib.contextmanager
def held(path):
    """파일을 다른 프로그램이 쓰고 있는 것처럼 잡아 둔다. 그동안 읽을 수는 있지만 고치거나 지울 수 없다."""
    h = k32.CreateFileW(path, 0x80000000, 1, None, 3, 0, None)    # GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING
    if h in (None, ctypes.c_void_p(-1).value): raise ctypes.WinError(ctypes.get_last_error())
    try: yield
    finally: k32.CloseHandle(h)


def told(lang):
    """설치 기록에 그 언어의 거절 까닭이 적혔는가."""
    text = re.search(r'^%s\.CannotStop=(.+)$' % lang, open(os.path.join(ROOT, 'setup', 'Keystamp.iss'), encoding='utf-8').read(), re.M).group(1)
    return text in open(SETUPLOG, encoding='utf-8-sig').read()


def until(cond, wait=20):
    lim = time.time() + wait
    while time.time() < lim:
        if cond(): return True
        time.sleep(.3)
    return cond()


def uninstallers(folder):
    try: return sorted(os.path.join(folder, n) for n in os.listdir(folder) if re.match(r'(?i)unins\d{3}\.exe$', n))
    except OSError: return []


def uninstall(folder):
    un = uninstallers(folder)
    code = run([un[-1]] + SILENT) if un else -1
    # 제거 프로그램은 임시 사본이 제 파일(unins000.exe, .dat)을 맨 나중에 지운다. 그것까지 없어진 뒤에 돌아와야, 바로 이어서 같은 폴더에
    # 설치할 때 새 제거 프로그램이 unins001 로 만들어지지 않는다 (12-28: 바쁜 PC 에서 한 번 그렇게 되어 시험 흔적이 남았다)
    until(lambda: not os.path.exists(exe(folder)) and not uninstallers(folder), 30)
    return code


def since_release(version, want, got):
    """공개용 설치 파일에 든 것(got)과 지금 묶음(want)의 차이가, 그 판을 낸 뒤 저장소에서 고친 파일들과 정확히 같으면 그 이름들을 돌려준다.
    다른 까닭의 차이가 하나라도 있으면 None. 낸 판의 내용은 git 의 v<판> 태그에서 읽는다."""
    def git(*a):
        r = subprocess.run(['git', '-C', ROOT] + list(a), capture_output=True, creationflags=subprocess.CREATE_NO_WINDOW)
        return r.stdout if r.returncode == 0 else None
    def lines(b): return b if b is None else b.replace(b'\r\n', b'\n')
    def read(*p):
        try: return open(os.path.join(*p), 'rb').read()
        except OSError: return None
    names = git('ls-tree', '-r', '-z', '--name-only', 'v' + version)
    if names is None: return None
    names = {n.replace('/', '\\').lower(): n for n in names.decode('utf-8').split('\0') if n}
    differ, changed = set(), set()
    for k in set(want) | set(got):
        if k.startswith('unins000.'): continue
        old = lines(git('show', 'v%s:%s' % (version, names[k]))) if k in names else None
        if want.get(k) != got.get(k):
            differ.add(k)
            if lines(read(REAL, k)) != old: return None    # 공개용 설치 파일에 낸 판과 다른 것이 들어 있다
        if old != lines(read(ROOT, k)) and not (old is None and read(ROOT, k) is None): changed.add(k)
    return sorted(differ) if differ and differ == changed else None


if ctypes.windll.shell32.IsUserAnAdmin(): sys.exit('관리자 권한이 아닌 창에서 돌려 주세요. 관리자 권한의 설치 프로그램은 Keystamp 를 다시 켜지 않습니다.')
version = open(os.path.join(ROOT, 'Keystamp.ahk'), encoding='utf-8').readline().split('Keystamp ')[1].split(' ')[0]
MYLINK = os.path.join(START, 'Keystamp.lnk'); MENULINK = os.path.join(MENU, NAME + '.lnk')
before_others, before_user = others(), user_state()
shutil.rmtree(TD, ignore_errors=True); os.makedirs(START); os.makedirs(DATA)
shutil.copytree(SRC, BUNDLE)
shutil.copyfile(os.path.join(HERE, 'setup_stub.ahk'), script(BUNDLE))
try:
    print('시험용 설치 파일 만들기')
    check('껍데기 스크립트의 문법이 맞음', subprocess.run([exe(BUNDLE), '/ErrorStdOut=UTF-8', '/validate', script(BUNDLE)], capture_output=True).returncode == 0)
    check('Keystamp.ahk 가 /resume 을 앎', '/resume' in open(os.path.join(ROOT, 'Keystamp.ahk'), encoding='utf-8').read())
    out, err = ps("& '%s' -AppName '%s' -AppGuid %s -BundleDir '%s' -OutputName Keystamp-Setup-test -TestStartupDir '%s' -TestDataDir '%s'" % (os.path.join(ROOT, 'build-setup.ps1'), NAME, GUID, BUNDLE, START, DATA))
    check('설치 파일이 만들어짐', os.path.exists(SETUP), (out + ' ' + err)[-300:])
    check('시험 전에는 등록 정보와 시작 메뉴 항목이 없음', reg(GUID) is None and not os.path.exists(MENULINK) and not os.path.exists(DEFAULT))

    print('조용히 설치')
    code = setup('/DIR=' + APP)
    check('설치가 끝남(0)', code == 0, code)
    check('넣은 파일이 묶음과 같음', holds(APP, BUNDLE), sorted(set(tree(BUNDLE)) - set(tree(APP))))
    check('제거 프로그램이 들어 있음', os.path.exists(os.path.join(APP, 'unins000.exe')))
    r = reg(GUID)
    check('등록 정보의 이름과 판', bool(r) and r['DisplayName'] == NAME and r['DisplayVersion'] == version and r['Publisher'] == 'ds3owl', r)
    check('등록 정보의 설치 위치', installed_to(APP), r)
    check('시작 메뉴 바로 가기가 설치한 실행 파일을 가리킴', same(target(MENULINK), exe(APP)), target(MENULINK))
    time.sleep(1)
    check('조용한 설치는 프로그램을 켜지 않음', not mine() and not launched(), (mine(), launched()))

    print('꺼 둔 채 /DIR 없이 덮어 설치')
    with open(os.path.join(APP, 'README.md'), 'a') as f: f.write('x')
    code = setup()
    check('덮어 설치가 끝남(0)', code == 0, code)
    check('전에 설치한 폴더에 넣음', holds(APP, BUNDLE) and installed_to(APP) and not os.path.exists(DEFAULT), reg(GUID))
    time.sleep(1)
    check('꺼져 있던 프로그램을 켜지 않음', not mine() and not launched(), (mine(), launched()))

    print('켜 둔 채 /DIR 없이 덮어 설치')
    old = start(APP)
    check('인자 없이 켜면 옆의 스크립트가 돎', launched() == ['app|'], launched())
    code = setup()
    check('덮어 설치가 끝남(0)', code == 0, code)
    until(lambda: len(launched()) >= 2)
    now = running(APP)
    check('돌던 것을 끄고 설치함', bool(old) and not set(old) & set(now), (old, now))
    check('끈 것을 뒤에서 다시 켬(%s)' % AGAIN, launched()[1:] == ['app|' + AGAIN] and len(now) == 1, (launched(), now))

    print('프로그램 파일이 잠겨 있으면 설치하지 않음')
    files, old, n = tree(APP), now, len(launched())
    with held(exe(APP)): code = setup('/LANG=ko', '/LOG=' + SETUPLOG)
    check('켜 둔 채: 설치하지 않고 끝남(7)', code == 7, code)
    check('까닭을 한국어로 알림', told('ko'))
    check('파일이 그대로임', tree(APP) == files)
    until(lambda: len(launched()) > n)
    now = running(APP)
    check('껐던 것을 다시 켬(%s)' % AGAIN, launched()[n:] == ['app|' + AGAIN] and len(now) == 1 and now != old, (launched()[n:], old, now))
    stub = open(script(APP), encoding='utf-8').read()
    with open(script(APP), 'w', encoding='utf-8', newline='') as f: f.write(stub.replace('/resume', ''))
    n = len(launched())
    with held(exe(APP)): code = setup()
    until(lambda: len(launched()) > n)
    check('/resume 을 모르는 0.1.0 이면 /background 만 붙여 다시 켬', code == 7 and launched()[n:] == ['app|/background'], (code, launched()[n:]))
    with open(script(APP), 'w', encoding='utf-8', newline='') as f: f.write(stub)
    stop(); n = len(launched())
    with held(exe(APP)): code = setup('/LANG=en', '/LOG=' + SETUPLOG)
    check('꺼 둔 채: 설치하지 않고 끝남(7)', code == 7, code)
    check('까닭을 영어로 알림', told('en'))
    time.sleep(1)
    check('파일이 그대로이고 프로그램을 켜지 않음', holds(APP, BUNDLE) and not mine() and len(launched()) == n, launched()[n:])

    print('파일을 넣다가 실패하면 껐던 것을 다시 켬')
    old, n = start(APP), len(launched())
    with held(os.path.join(APP, 'README.md')): code = setup()
    check('설치가 중간에 멈춤(5)', code == 5, code)
    until(lambda: len(launched()) > n)
    now = running(APP)
    check('껐던 것을 다시 켬(%s)' % AGAIN, launched()[n:] == ['app|' + AGAIN] and len(now) == 1 and now != old, (launched()[n:], old, now))
    check('프로그램 파일이 빠지지 않음', holds(APP, BUNDLE))

    print('다른 폴더(ANSI 코드 페이지에 없는 글자가 든 이름)로 덮어 설치')
    aside, n = start(BUNDLE), len(launched())
    code = setup('/DIR=' + APP2)
    check('설치가 끝남(0)', code == 0, code)
    check('새 폴더에 넣음', holds(APP2, BUNDLE) and installed_to(APP2), reg(GUID))
    until(lambda: len(launched()) > n)
    check('전에 설치한 폴더에서 돌던 것을 끔', not running(APP), running(APP))
    check('새 폴더의 것을 켬(%s)' % AGAIN, launched()[n:] == ['앱 é|' + AGAIN] and len(running(APP2)) == 1, (launched()[n:], mine()))
    check('설치와 상관없는 폴더에서 도는 것은 그대로 둠', len(aside) == 1 and running(BUNDLE) == aside, (aside, running(BUNDLE)))

    print('제거: ANSI 코드 페이지에 없는 글자가 든 폴더')
    write_ini()
    check('프로그램이 만드는 것과 같은 자동 시작 바로 가기를 준비함', make_link(APP2))
    code = uninstall(APP2)
    check('제거가 끝남(0)', code == 0, code)
    check('돌던 것을 끔', until(lambda: not running(APP2), 10), mine())
    check('이 설치를 가리키는 자동 시작 바로 가기를 지움', not os.path.exists(MYLINK))
    check('설정에서 [General] 의 AutoStart 만 지움', read_ini() == INI_TEXT.replace('AutoStart=1\r\n', '', 1), repr(read_ini()))
    check('프로그램 폴더를 지움', until(lambda: not os.path.exists(APP2), 15), os.listdir(APP2) if os.path.exists(APP2) else '')
    check('등록 정보와 시작 메뉴 항목을 지움', reg(GUID) is None and not os.path.exists(MENULINK))
    stop()

    print('제거: 영문 폴더')    # 다른 폴더로 옮겨 설치하면서 남은 처음 폴더를 제 제거 프로그램으로 지운다
    write_ini()
    check('프로그램이 만드는 것과 같은 자동 시작 바로 가기를 준비함', make_link(APP))
    code = uninstall(APP)
    check('제거가 끝나고 폴더를 지움', code == 0 and until(lambda: not os.path.exists(APP), 15), code)
    check('바로 가기와 [General] 의 AutoStart 를 지움', not os.path.exists(MYLINK) and read_ini() == INI_TEXT.replace('AutoStart=1\r\n', '', 1), repr(read_ini()))

    print('제거: 다른 폴더를 가리키는 자동 시작 바로 가기는 그대로 둠')
    code = setup('/DIR=' + APP)
    write_ini(); made = make_link(BUNDLE); link = sha(MYLINK)
    code2 = uninstall(APP)
    check('다시 설치하고 제거함', code == 0 and code2 == 0 and made, (code, code2, made))
    check('다른 폴더를 가리키는 바로 가기가 그대로임', os.path.exists(MYLINK) and sha(MYLINK) == link)
    check('설정을 건드리지 않음', read_ini() == INI_TEXT, repr(read_ini()))

    print('제거: 사람이 만든 바로 가기, 설정 파일이 없을 때')
    code = setup('/DIR=' + APP)
    os.remove(INI); os.remove(MYLINK); make_plain_link(MYLINK, exe(APP)); made = os.path.exists(MYLINK)
    code2 = uninstall(APP)
    check('다시 설치하고 제거함', code == 0 and code2 == 0 and made, (code, code2, made))
    check('이 설치를 가리키는 바로 가기를 지우고, 없던 설정 파일을 만들지 않음', not os.path.exists(MYLINK) and not os.path.exists(INI))
    check('등록 정보와 시작 메뉴 항목을 지움', reg(GUID) is None and not os.path.exists(MENULINK))

    real = os.path.join(ROOT, 'dist', 'Keystamp-Setup-%s.exe' % version)
    reallink = os.path.join(MENU, 'Keystamp.lnk')
    if not os.path.exists(real):
        print('건너뜀: 공개용 설치 파일(dist\\%s)이 없어 그 시험은 하지 않음' % os.path.basename(real))
    elif reg(REAL_GUID) is not None or os.path.exists(reallink):
        print('이 PC에 Keystamp 가 설치돼 있어 공개용 설치 파일 시험은 건너뜀')
    else:
        print('공개용 설치 파일')
        code = run([real] + SILENT + ['/DIR=' + REAL])
        check('설치가 끝남(0)', code == 0, code)
        want = tree(SRC); got = tree(REAL)
        differ = {k for k in set(want) | set(got) if want.get(k) != got.get(k)} - {'unins000.exe', 'unins000.dat', 'unins000.msg'}
        newer = since_release(version, want, got) if differ else None
        if newer: print('  참고  공개용 설치 파일은 그 판을 낸 뒤 고친 파일이 들어가기 전의 것임. 다음 판을 낼 때 새로 만든다: ' + ', '.join(newer))
        else: check('넣은 파일이 dist\\Keystamp 와 같음', bool(want) and not differ, sorted(differ))
        r = reg(REAL_GUID)
        check('등록 정보의 이름과 판', bool(r) and r['DisplayName'] == 'Keystamp' and r['DisplayVersion'] == version, r)
        check('시작 메뉴 바로 가기', same(target(reallink), exe(REAL)))
        check('프로그램을 켜지 않음', not mine(), mine())
        code = uninstall(REAL)
        check('제거가 끝나고 흔적이 없음', code == 0 and reg(REAL_GUID) is None and not os.path.exists(reallink) and until(lambda: not os.path.exists(REAL), 15), code)
finally:
    stop()
    for folder in (APP2, APP, DEFAULT, REAL):
        if uninstallers(folder): uninstall(folder)
    stop()
    print('뒷정리')
    check('시험이 켠 프로그램이 남아 있지 않음', not mine(), mine())
    check('시험용 등록 정보와 시작 메뉴 항목이 남아 있지 않음', reg(GUID) is None and not os.path.exists(MENULINK) and not os.path.exists(DEFAULT))
    check('다른 곳에서 돌던 Keystamp 가 그대로 돎', others() == before_others, (before_others, others()))
    check('쓰던 자동 시작 바로 가기와 저장 폴더가 그대로임', user_state() == before_user)
    shutil.rmtree(TD, ignore_errors=True)
    try: os.remove(SETUP)
    except OSError: pass

print('\n%d/%d 통과' % (ok, ok + bad))
sys.exit(1 if bad else 0)
