"""Microsoft Store 판(MSIX 꾸러미)에서만 쓰는 처리를 시험한다: 꾸러미인지 알아보기, 자동 시작을 시작 작업으로 켜고 끄기,
시작 메뉴에서 켰을 때의 실행 종류. 시험 꾸러미(ds3owl.Keystamp.Test)를 잠깐 등록했다가 끝나면 지운다.
윈도우의 개발자 모드가 켜져 있어야 한다. 키를 읽거나 보내지 않고 창도 띄우지 않으므로 쓰는 중에도 돌릴 수 있다.
사용: python tests\\store_test.py"""
import os, shutil, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
LAYOUT = os.path.join(ROOT, 'dist', 'msix'); INC = os.path.join(HERE, 'store_inc.ahk')
DATA = os.path.join(HERE, 'td_store')       # 꾸러미 안에서는 AppData 가 꾸러미 전용 자리로 돌려지므로 그 밖의 폴더를 쓴다
NAME = 'ds3owl.Keystamp.Test'
ok = bad = 0


def ps(cmd):
    r = subprocess.run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', cmd], capture_output=True, text=True, encoding='utf-8', errors='replace')
    return (r.stdout or '').strip(), (r.stderr or '').strip()


def check(what, cond, got=''):
    global ok, bad
    if cond: ok += 1
    else: bad += 1
    print(('  통과  ' if cond else '  실패  ') + what + ('' if cond else '   [' + str(got) + ']'))


def read(folder, wait=20):
    """시험 틀이 적은 값들. done 이 적힐 때까지 기다린다."""
    path = os.path.join(folder, 'store_log.txt'); lim = time.time() + wait; vals = {}
    while time.time() < lim:
        time.sleep(.4)
        try: lines = open(path, encoding='utf-8-sig').read().splitlines()
        except OSError: continue
        vals = {}
        for line in lines:
            p = line.split('|')
            if p[0] == 'VAL': vals[p[1]] = '|'.join(p[2:])
            if p[0] == 'ERROR': vals.setdefault('errors', []).append(line)
        if 'done' in vals: break
    return vals


def stop():
    """시험이 켠 것(꾸러미 폴더의 Keystamp.exe)이 남아 있으면 끈다. 다른 곳의 Keystamp 는 건드리지 않는다."""
    ps("Get-CimInstance Win32_Process -Filter \"Name='Keystamp.exe'\" | Where-Object { $_.ExecutablePath -like '%s\\*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" % LAYOUT)


def fresh(name):
    d = os.path.join(DATA, name); shutil.rmtree(d, ignore_errors=True); os.makedirs(d); return d


def installed():
    out, _ = ps("(Get-AppxPackage -Name '%s' | Select-Object -First 1).PackageFullName" % NAME)
    return out


def remove():
    full = installed()
    if full: ps("Remove-AppxPackage -Package '%s'" % full)


out, err = ps("& '%s' -LayoutOnly" % os.path.join(ROOT, 'build-msix.ps1'))
if not os.path.exists(os.path.join(LAYOUT, 'AppxManifest.xml')): raise SystemExit('꾸러미 폴더를 만들지 못함: ' + err)
exe = os.path.join(LAYOUT, 'Keystamp.exe'); ahk = os.path.join(LAYOUT, 'Keystamp.ahk')
manifest = open(os.path.join(LAYOUT, 'AppxManifest.xml'), encoding='utf-8').read()
print('꾸러미 폴더')
check('시험 꾸러미는 자동 시작이 꺼진 채로 만들어짐', 'Enabled="false"' in manifest and NAME in manifest)
check('꾸러미에 주석과 채우지 않은 값이 없음', '<!--' not in manifest and '{{' not in manifest)
check('권한은 runFullTrust 하나', manifest.count('Capability ') == 1 and 'runFullTrust' in manifest)

print('꾸러미가 아닐 때 (압축 파일 판)')
d = fresh('plain')
subprocess.Popen([exe, '/ErrorStdOut=UTF-8', '/include', INC, ahk, d, '/background'])
v = read(d); stop()
check('꾸러미가 아니라고 알아봄', v.get('packaged') == '0', v)
check('윈도우가 켠 것으로 보지 않음', v.get('byWindows') == '0', v)
check('자동 시작을 켜면 바로 가기를 만듦 (전과 같음)', v.get('enable') == '1' and v.get('link1') == '1' and v.get('ini1') == '1', v)
check('끄면 바로 가기를 지움', v.get('disable') == '0' and v.get('link2') == '0' and v.get('ini2') == '0', v)
check('오류 없음', 'errors' not in v, v.get('errors'))

remove()
try:
    out, err = ps("Add-AppxPackage -Register '%s'" % os.path.join(LAYOUT, 'AppxManifest.xml'))
    full = installed()
    if not full: raise SystemExit('시험 꾸러미를 등록하지 못함 (개발자 모드가 꺼져 있을 수 있음): ' + err)
    family, _ = ps("(Get-AppxPackage -Name '%s').PackageFamilyName" % NAME)

    print('꾸러미 안에서')
    d = fresh('pkg')
    args = '/ErrorStdOut=UTF-8 /include "%s" "%s" "%s" /background' % (INC, ahk, d)
    out, err = ps("Invoke-CommandInDesktopPackage -PackageFamilyName '%s' -AppId 'Keystamp' -Command '%s' -Args '%s'" % (family, exe, args))
    v = read(d); stop()
    check('꾸러미라고 알아봄', v.get('packaged') == '1', (v, err))
    check('실행 종류를 오류 없이 물어봄', v.get('kind', 'ERR').lstrip('-').isdigit() or v.get('kind') == 'none', v.get('kind'))
    check('처음에는 시작 작업이 꺼져 있음', v.get('state0') == '0' and v.get('on0') == '0', v)
    check('자동 시작을 켜면 시작 작업이 켜짐', v.get('enable') == '1' and v.get('state1') == '2' and v.get('ini1') == '1', v)
    check('끄면 시작 작업이 꺼짐', v.get('disable') == '0' and v.get('state2') == '0' and v.get('ini2') == '0', v)
    check('꾸러미에서는 바로 가기를 만들지 않음', v.get('link1') == '0' and v.get('link2') == '0', v)
    check('오류 없음', 'errors' not in v, v.get('errors'))

    print('시작 메뉴에서 켠 것처럼 (인자 없이)')
    d = fresh('shell')
    os.replace(ahk, os.path.join(LAYOUT, 'Keystamp.real.ahk'))
    # 시험용 껍데기: 인자 없이 켜져도 시험 폴더를 쓰고, 키를 지켜보지 않고, 창을 띄우지 않게 한 뒤 본 스크립트를 부른다
    open(ahk, 'w', encoding='utf-8').write('A_Args.Push("%s", "/background")\n#Include "%s"\n#Include "Keystamp.real.ahk"\n' % (d, INC))
    # 껍데기에 문법 오류가 있으면 오류 창이 화면에 뜨므로, 켜기 전에 문법부터 본다
    good = subprocess.run([exe, '/ErrorStdOut=UTF-8', '/validate', ahk], capture_output=True).returncode == 0
    check('시험용 껍데기의 문법이 맞음', good)
    if good: ps("Start-Process 'shell:AppsFolder\\%s!Keystamp'" % family)
    v = read(d) if good else {}
    stop()
    check('실행 파일이 옆의 스크립트를 찾아 실행함', v.get('done') == '1', v)
    check('꾸러미라고 알아봄', v.get('packaged') == '1', v)
    check('실행 종류가 직접 켬(0)으로 옴', v.get('kind') == '0', v.get('kind'))
    check('윈도우가 켠 것으로 보지 않음', v.get('byWindows') == '0', v)
    check('오류 없음', 'errors' not in v, v.get('errors'))
finally:
    stop(); remove()
    time.sleep(1)
    print('뒷정리')
    check('시험 꾸러미를 지움', not installed())
    shutil.rmtree(DATA, ignore_errors=True)

print('\n%d/%d 통과' % (ok, ok + bad))
sys.exit(1 if bad else 0)
