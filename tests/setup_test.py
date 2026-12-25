"""설치 파일(Keystamp-Setup)을 시험한다: 조용히 설치, 파일·등록 정보·시작 메뉴, 켜 둔 채 덮어 설치, 제거와 뒷정리.
시험용 이름(Keystamp Test)과 시험 폴더로만 설치하고, 스크립트 자리에는 키를 지켜보지 않는 껍데기를 넣는다.
다른 폴더에서 돌고 있는 Keystamp, 그 자동 시작 바로 가기, 저장한 글은 건드리지 않으며 끝에서 그대로인지 확인한다.
공개용 설치 파일(dist\\Keystamp-Setup-<판>.exe)이 있으면 그것도 시험 폴더에 설치해 내용물을 대조하고 지운다.
사용: python tests\\setup_test.py"""
import glob, hashlib, json, os, shutil, subprocess, sys, time, winreg
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
TD = os.path.join(HERE, 'td_setup'); BUNDLE = os.path.join(TD, 'bundle'); APP = os.path.join(TD, 'app'); START = os.path.join(TD, 'startup')
REAL = os.path.join(TD, 'real'); LOG = os.path.join(TD, 'launched.txt')
SRC = os.path.join(ROOT, 'dist', 'Keystamp')
NAME = 'Keystamp Test'; GUID = 'CB977DE7-DD21-4B0E-A7F6-4E8BA788837A'; REAL_GUID = 'EB1D3F6E-BED0-4743-9565-18288845AF10'
SETUP = os.path.join(ROOT, 'dist', 'Keystamp-Setup-test.exe')
MENU = os.path.join(os.environ['APPDATA'], 'Microsoft', 'Windows', 'Start Menu', 'Programs')
USER_LINK = os.path.join(MENU, 'Startup', 'Keystamp.lnk'); USER_DATA = os.path.join(os.environ['LOCALAPPDATA'], 'Keystamp')
SILENT = ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART']
ok = bad = 0


def ps(cmd):
    r = subprocess.run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', cmd], capture_output=True, text=True, encoding='utf-8', errors='replace')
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


def stop():
    """시험이 켠 것(시험 폴더의 Keystamp.exe)만 끈다."""
    for pid, _ in mine(): ps('Stop-Process -Id %d -Force' % pid)


def sha(path): return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def tree(folder):
    return {os.path.relpath(os.path.join(d, f), folder).lower(): sha(os.path.join(d, f)) for d, _, fs in os.walk(folder) for f in fs}


def reg(guid):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Microsoft\Windows\CurrentVersion\Uninstall\{%s}_is1' % guid) as k:
            return {n: winreg.QueryValueEx(k, n)[0] for n in ('DisplayName', 'DisplayVersion', 'InstallLocation', 'Publisher')}
    except OSError: return None


def target(link):
    out, _ = ps("(New-Object -ComObject WScript.Shell).CreateShortcut('%s').TargetPath" % link)
    return out


def make_link(link, to):
    ps("$s = (New-Object -ComObject WScript.Shell).CreateShortcut('%s'); $s.TargetPath = '%s'; $s.Save()" % (link, to))


def user_state():
    """쓰는 사람의 것: 자동 시작 바로 가기의 해시, 저장 폴더의 파일 이름·크기·고친 때. 내용은 읽지 않는다."""
    link = sha(USER_LINK) if os.path.exists(USER_LINK) else None
    data = sorted((f, os.path.getsize(os.path.join(USER_DATA, f)), os.path.getmtime(os.path.join(USER_DATA, f))) for f in os.listdir(USER_DATA)) if os.path.isdir(USER_DATA) else None
    return link, data


def run(args, wait=120):
    return subprocess.run(args, capture_output=True, timeout=wait).returncode


def launched():
    try: return open(LOG, encoding='utf-8').read().splitlines()
    except OSError: return []


def until(cond, wait=20):
    lim = time.time() + wait
    while time.time() < lim:
        if cond(): return True
        time.sleep(.3)
    return cond()


def uninstall(folder):
    un = os.path.join(folder, 'unins000.exe')
    code = run([un] + SILENT) if os.path.exists(un) else -1
    until(lambda: not os.path.exists(os.path.join(folder, 'Keystamp.exe')), 30)
    return code


version = open(os.path.join(ROOT, 'Keystamp.ahk'), encoding='utf-8').readline().split('Keystamp ')[1].split(' ')[0]
before_others, before_user = others(), user_state()
shutil.rmtree(TD, ignore_errors=True); os.makedirs(START)
shutil.copytree(SRC, BUNDLE)
shutil.copyfile(os.path.join(HERE, 'setup_stub.ahk'), os.path.join(BUNDLE, 'Keystamp.ahk'))
exe = os.path.join(SRC, 'Keystamp.exe')
try:
    print('시험용 설치 파일 만들기')
    check('껍데기 스크립트의 문법이 맞음', subprocess.run([exe, '/ErrorStdOut=UTF-8', '/validate', os.path.join(BUNDLE, 'Keystamp.ahk')], capture_output=True).returncode == 0)
    out, err = ps("& '%s' -AppName '%s' -AppGuid %s -BundleDir '%s' -OutputName Keystamp-Setup-test -TestStartupDir '%s'" % (os.path.join(ROOT, 'build-setup.ps1'), NAME, GUID, BUNDLE, START))
    check('설치 파일이 만들어짐', os.path.exists(SETUP), (out + ' ' + err)[-300:])
    check('시험 전에는 등록 정보와 시작 메뉴 항목이 없음', reg(GUID) is None and not os.path.exists(os.path.join(MENU, NAME + '.lnk')))

    print('조용히 설치')
    code = run([SETUP] + SILENT + ['/DIR=' + APP])
    check('설치가 끝남(0)', code == 0, code)
    want = tree(BUNDLE); got = tree(APP)
    check('넣은 파일이 묶음과 같음', all(got.get(k) == v for k, v in want.items()), sorted(set(want) - set(got)))
    check('제거 프로그램이 들어 있음', 'unins000.exe' in got)
    r = reg(GUID)
    check('등록 정보의 이름과 판', bool(r) and r['DisplayName'] == NAME and r['DisplayVersion'] == version and r['Publisher'] == 'ds3owl', r)
    check('등록 정보의 설치 위치', bool(r) and os.path.normcase(r['InstallLocation'].rstrip('\\')) == os.path.normcase(APP), r)
    link = os.path.join(MENU, NAME + '.lnk')
    check('시작 메뉴 바로 가기가 설치한 실행 파일을 가리킴', os.path.normcase(target(link)) == os.path.normcase(os.path.join(APP, 'Keystamp.exe')), target(link))
    time.sleep(1)
    check('조용한 설치는 프로그램을 켜지 않음', not mine() and not launched(), (mine(), launched()))

    print('켜 둔 채 조용히 덮어 설치')
    subprocess.Popen([os.path.join(APP, 'Keystamp.exe')])
    check('인자 없이 켜면 옆의 스크립트가 돎', until(lambda: launched() == ['start|']), launched())
    old = [p[0] for p in mine()]
    code = run([SETUP] + SILENT + ['/DIR=' + APP])
    check('덮어 설치가 끝남(0)', code == 0, code)
    until(lambda: len(launched()) >= 2)
    now = [p[0] for p in mine()]
    check('돌던 것을 끄고 설치함', bool(old) and not set(old) & set(now), (old, now))
    check('끈 것을 뒤에서 다시 켬(/background)', launched()[-1:] == ['start|/background'] and len(now) == 1, (launched(), now))

    print('제거')
    mylink = os.path.join(START, 'Keystamp.lnk')
    make_link(mylink, os.path.join(APP, 'Keystamp.exe'))
    check('이 설치를 가리키는 자동 시작 바로 가기를 준비함', os.path.exists(mylink))
    code = uninstall(APP)
    check('제거가 끝남(0)', code == 0, code)
    check('돌던 것을 끔', until(lambda: not mine(), 10), mine())
    check('이 설치를 가리키는 자동 시작 바로 가기를 지움', not os.path.exists(mylink))
    check('프로그램 폴더를 지움', until(lambda: not os.path.exists(APP), 15), os.listdir(APP) if os.path.exists(APP) else '')
    check('등록 정보와 시작 메뉴 항목을 지움', reg(GUID) is None and not os.path.exists(link))

    print('다른 폴더를 가리키는 자동 시작 바로 가기는 그대로 둠')
    code = run([SETUP] + SILENT + ['/DIR=' + APP])
    make_link(mylink, exe)
    code2 = uninstall(APP)
    check('다시 설치하고 제거함', code == 0 and code2 == 0, (code, code2))
    check('다른 폴더를 가리키는 바로 가기가 남아 있음', os.path.exists(mylink) and os.path.normcase(target(mylink)) == os.path.normcase(exe))
    check('등록 정보와 시작 메뉴 항목을 지움', reg(GUID) is None and not os.path.exists(link))

    real = os.path.join(ROOT, 'dist', 'Keystamp-Setup-%s.exe' % version)
    reallink = os.path.join(MENU, 'Keystamp.lnk')
    if not os.path.exists(real):
        print('공개용 설치 파일이 없어 그 시험은 건너뜀 (build-setup.ps1 을 먼저 돌린다)')
    elif reg(REAL_GUID) is not None or os.path.exists(reallink):
        print('이 PC에 Keystamp 가 설치돼 있어 공개용 설치 파일 시험은 건너뜀')
    else:
        print('공개용 설치 파일')
        code = run([real] + SILENT + ['/DIR=' + REAL])
        check('설치가 끝남(0)', code == 0, code)
        want = tree(SRC); got = tree(REAL)
        check('넣은 파일이 dist\\Keystamp 와 같음', bool(want) and all(got.get(k) == v for k, v in want.items()) and set(got) - set(want) <= {'unins000.exe', 'unins000.dat', 'unins000.msg'}, sorted(set(got) ^ set(want)))
        r = reg(REAL_GUID)
        check('등록 정보의 이름과 판', bool(r) and r['DisplayName'] == 'Keystamp' and r['DisplayVersion'] == version, r)
        check('시작 메뉴 바로 가기', os.path.normcase(target(reallink)) == os.path.normcase(os.path.join(REAL, 'Keystamp.exe')))
        check('프로그램을 켜지 않음', not mine(), mine())
        code = uninstall(REAL)
        check('제거가 끝나고 흔적이 없음', code == 0 and reg(REAL_GUID) is None and not os.path.exists(reallink) and until(lambda: not os.path.exists(REAL), 15), code)
finally:
    stop()
    for folder in (APP, REAL):
        if os.path.exists(os.path.join(folder, 'unins000.exe')): uninstall(folder)
    stop()
    print('뒷정리')
    check('시험이 켠 프로그램이 남아 있지 않음', not mine(), mine())
    check('시험용 등록 정보와 시작 메뉴 항목이 남아 있지 않음', reg(GUID) is None and not os.path.exists(os.path.join(MENU, NAME + '.lnk')))
    check('다른 곳에서 돌던 Keystamp 가 그대로 돎', others() == before_others, (before_others, others()))
    check('쓰던 자동 시작 바로 가기와 저장 폴더가 그대로임', user_state() == before_user)
    shutil.rmtree(TD, ignore_errors=True)
    try: os.remove(SETUP)
    except OSError: pass

print('\n%d/%d 통과' % (ok, ok + bad))
sys.exit(1 if bad else 0)
