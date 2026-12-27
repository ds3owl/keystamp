"""이미 켜져 있을 때 다시 켜는 경우와, 잠시 꺼 둔 상태를 되살리는 경우를 시험한다. desk.py 가 보이지 않는 데스크톱에서 돌린다.
- 자동으로 켜진 쪽(/background)은 먼저 켜진 것이 있으면 조용히 끝난다 (먼저 켜진 쪽의 창과 치던 내용을 건드리지 않는다).
- 직접 켠 쪽은 먼저 켜진 것을 끄고 그 자리를 잇는다.
- 잠시 꺼 둔 상태는 업데이트 뒤 다시 켜질 때(/resume)와 켜져 있는 것의 자리를 이을 때만 되살리고, 보통으로 켤 때는 켜진 상태로 시작한다.
저장 폴더를 따로 주므로, 같은 스크립트 파일로 켠 것만 같은 프로그램으로 본다. 쓰는 사람이 켜 둔 Keystamp 는 건드리지 않는다.
키보드는 지켜보지 않는다 (pick_inc.ahk 가 그 부분을 가짜로 바꾼다).
사용: single_test.py <exe> <ahk> <결과 파일>"""
import ctypes as C, ctypes.wintypes as W, os, shutil, subprocess, sys, time, traceback
exe, script, outp = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3]
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'td_single'); LOG = os.path.join(HERE, 'single_log.txt'); INC = os.path.join(HERE, 'pick_inc.ahk')
INI = os.path.join(D, 'settings.ini')
u = C.WinDLL('user32', use_last_error=True)
CB = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
out = open(outp, 'w', encoding='utf-8')
res = []; procs = []


def say(*a):
    out.write(' '.join(str(x) for x in a) + '\n'); out.flush()


def ck(name, ok, detail=''):
    res.append(bool(ok)); say('통과' if ok else '실패', name, '' if ok else detail)


def read(p):
    try: return open(p, encoding='utf-8-sig').read().splitlines()
    except OSError: return []


def ini(k, path=None):
    try: raw = open(path or INI, 'rb').read()
    except OSError: return None
    txt = raw.decode('utf-16') if raw[:2] in (b'\xff\xfe', b'\xfe\xff') else raw.decode('utf-8', 'replace')
    for line in txt.splitlines():
        if line.strip().lower().startswith(k.lower() + '='): return line.split('=', 1)[1].strip()
    return None


def windows(pid):
    """그 프로세스의 창들: (창, 종류, 제목, 보이는가)"""
    found = []
    def en(h, l):
        p = W.DWORD(); u.GetWindowThreadProcessId(W.HWND(h), C.byref(p))
        if p.value == pid:
            c = C.create_unicode_buffer(80); u.GetClassNameW(W.HWND(h), c, 80)
            t = C.create_unicode_buffer(300); u.GetWindowTextW(W.HWND(h), t, 300)
            found.append((h, c.value, t.value, bool(u.IsWindowVisible(W.HWND(h)))))
        return True
    u.EnumWindows(CB(en), 0)
    return found


def start_in(d, *args):
    pr = subprocess.Popen([exe, '/include', INC, script, d] + list(args), env=dict(os.environ, QI_TEST_OUT=LOG))
    procs.append(pr)
    return pr


def start(*args): return start_in(D, *args)


def gone(pr, limit=8):
    t0 = time.time()
    while time.time() - t0 < limit:
        if pr.poll() is not None: return True
        time.sleep(.1)
    return False


def main_window(pr, limit=8):
    t0 = time.time()
    while time.time() - t0 < limit:
        for h, c, t, v in windows(pr.pid):
            if c == 'AutoHotkey': return h
        time.sleep(.1)
    return 0


def entry_shown(pr, limit=8):
    t0 = time.time()
    while time.time() - t0 < limit:
        if any(c == 'AutoHotkeyGUI' and t == 'Keystamp' and v for h, c, t, v in windows(pr.pid)): return True
        time.sleep(.1)
    return False


def state(pr):
    """[단축키가 꺼져 있는가, 넣어 둔 키 수, 누르고 있을 키]"""
    h = main_window(pr)
    n = len(read(LOG)); u.PostMessageW(W.HWND(h), 0x8002, 2, None); time.sleep(.5)
    got = [x for x in read(LOG)[n:] if x.startswith('State|')]
    return got[-1].split('|')[1:] if got else None


def cmd(pr, n, tag=None):
    """시험용 알림을 보내고, tag 로 시작하는 줄이 새로 적혔으면 그 뒤의 값들을 돌려준다"""
    h = main_window(pr)
    k = len(read(LOG)); u.PostMessageW(W.HWND(h), 0x8002, n, None); time.sleep(.5)
    got = [x for x in read(LOG)[k:] if tag and x.startswith(tag + '|')]
    return got[-1].split('|')[1:] if got else None


def kill(pr):
    try: pr.kill(); pr.wait(5)
    except OSError: pass
    time.sleep(.3)


try:
    if os.path.exists(LOG): os.remove(LOG)
    shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
    open(INI, 'w', encoding='utf-16').write('[General]\nKey=vk14sc03A\nAutoStart=0\nLang=ko\n')

    # --- 이미 켜져 있을 때
    a = start('/background')
    ck('처음 켠 것이 켜져 있음 (자동으로 켠 것이라 창은 뜨지 않음)', main_window(a) and a.poll() is None and not entry_shown(a, 1.5), windows(a.pid))
    b = start('/background')
    ck('자동으로 한 번 더 켜지면 나중 것이 스스로 끝남', gone(b), b.poll())
    ck('먼저 켜져 있던 것은 그대로 켜져 있음', a.poll() is None and (state(a) or [''])[0] == '0', (a.poll(), state(a)))
    c = start()
    ck('직접 켜면 먼저 켜져 있던 것이 끝남', gone(a), a.poll())
    ck('직접 켠 것이 켜져 있고 설정 창이 뜸', c.poll() is None and entry_shown(c), windows(c.pid))
    d = start('/background')
    ck('설정 창이 떠 있을 때 자동으로 또 켜져도 나중 것이 끝나고 창은 그대로', gone(d) and c.poll() is None and entry_shown(c, 1), (d.poll(), c.poll()))

    # --- 잠시 꺼 둔 상태
    ck('켜진 상태에서는 설정에 잠시 끔 = 0 또는 없음', ini('Paused') in (None, '0'), ini('Paused'))
    u.PostMessageW(W.HWND(main_window(c)), 0x8002, 5, None); time.sleep(.5)
    ck('잠시 끄면 단축키가 꺼지고 설정에 적힘', (state(c) or [''])[0] == '1' and ini('Paused') == '1', (state(c), ini('Paused')))
    c2 = start()
    ck('잠시 꺼 둔 채 직접 다시 켜도 (바로 가기를 누른 것) 꺼 둔 상태가 이어지고 설정 창이 뜸',
       gone(c) and entry_shown(c2) and (state(c2) or [''])[0] == '1' and ini('Paused') == '1', (c.poll(), windows(c2.pid), state(c2), ini('Paused')))
    kill(c2)                                   # 업데이트가 프로그램을 끈 것처럼
    e = start('/background', '/resume')
    ck('업데이트 뒤 다시 켜지면 (/resume) 잠시 꺼 둔 상태를 되살림', (state(e) or [''])[0] == '1' and ini('Paused') == '1', (state(e), ini('Paused')))
    kill(e)
    f = start('/background')
    ck('보통으로 켜면 켜진 상태로 시작하고 설정의 표시를 지움', (state(f) or [''])[0] == '0' and ini('Paused') == '0', (state(f), ini('Paused')))
    kill(f)
    g = start('/background', '/resume')
    ck('꺼 두지 않았으면 /resume 으로 켜도 켜진 상태', (state(g) or [''])[0] == '0' and ini('Paused') == '0', (state(g), ini('Paused')))
    kill(g)

    # --- 설정 파일이 서로 다른 것(설치한 것과 Store 것)끼리 자리를 이을 때: 자기 설정 파일이 아니라 끄는 쪽의 지금 상태를 잇는다
    D2 = D + '2'; INI2 = os.path.join(D2, 'settings.ini')
    shutil.rmtree(D2, ignore_errors=True); os.makedirs(D2)
    open(INI2, 'w', encoding='utf-16').write('[General]\nKey=vk14sc03A\nAutoStart=0\nLang=ko\n')
    p = start()
    entry_shown(p)                             # 켜지기를 마친 뒤에 끈다 (켜지는 중에 끄면 시작할 때의 정리가 그것을 덮는다)
    cmd(p, 5)                                  # 잠시 끔. 이쪽 설정 파일에 적힌다
    q = start_in(D2)                           # 설정 창이 뜬 뒤(켜지기를 마친 뒤)의 상태를 본다. 켜지는 중에는 먼저 것을 끄며 기다리는 동안에도 알림을 받는다
    ck('설정 파일이 다른 쪽이 자리를 이어도 꺼 둔 상태가 이어지고, 그쪽 설정에 적힘',
       gone(p) and entry_shown(q) and (state(q) or [''])[0] == '1' and ini('Paused', INI2) == '1', (p.poll(), state(q), ini('Paused', INI2)))
    cmd(q, 5)                                  # 다시 켬. 먼저 것의 설정 파일에는 꺼 둔 표시가 남아 있다
    ck('(준비) 먼저 것의 설정에만 꺼 둔 표시가 남아 있음', ini('Paused') == '1' and ini('Paused', INI2) == '0', (ini('Paused'), ini('Paused', INI2)))
    r = start()
    ck('켜져 있는 것의 자리를 이으면, 자기 설정에 남은 표시와 상관없이 켜진 상태로 시작하고 표시를 지움',
       gone(q) and entry_shown(r) and (state(r) or [''])[0] == '0' and ini('Paused') == '0', (q.poll(), state(r), ini('Paused')))
    cmd(r, 5); cmd(r, 13)                      # 잠시 끄고, 상태를 적어 두지 않는 0.1.2 까지의 것처럼 만든다
    s = start()
    ck('상태를 적어 두지 않은 것(0.1.2 까지)의 자리를 이으면 전처럼 설정 파일을 따름',
       gone(r) and entry_shown(s) and (state(s) or [''])[0] == '1' and ini('Paused') == '1', (r.poll(), state(s), ini('Paused')))
    # 잠시 꺼 둔 것의 자리를 설정 파일이 다른 둘이 잇달아 이을 때: 먼저 온 쪽이 아직 켜지는 중이어도 나중 쪽이 꺼 둔 상태를 잇는다
    D3 = D + '3'; INI3 = os.path.join(D3, 'settings.ini')
    shutil.rmtree(D3, ignore_errors=True); os.makedirs(D3)
    for f in (INI2, INI3): open(f, 'w', encoding='utf-16').write('[General]\nKey=vk14sc03A\nAutoStart=0\nLang=ko\n')
    t1 = start_in(D2); t2 = start_in(D3)
    time.sleep(7)
    alive = [x for x in (t1, t2) if x.poll() is None]
    ck('잠시 꺼 둔 것의 자리를 둘이 잇달아 이어도 하나만 남고 꺼 둔 상태가 이어짐',
       gone(s) and len(alive) == 1 and (state(alive[0]) or [''])[0] == '1', (s.poll(), t1.poll(), t2.poll(), [state(x) for x in alive]))
    s = start()                                # 그 자리를 한 번 더 이어, 잠시 꺼 둔 채로 켜진 것을 아래 시험에 쓴다
    entry_shown(s)
    for x in alive: gone(x)
    shutil.rmtree(D2, ignore_errors=True); shutil.rmtree(D3, ignore_errors=True)

    # --- 잠시 꺼 둔 채로 켜진 뒤에도 새 스레드는 Critical 로 시작하지 않는다
    ck('잠시 꺼 둔 상태를 이어 켜진 뒤 새 스레드가 Critical 이 아님', cmd(s, 11, 'Crit') == ['0'], cmd(s, 11, 'Crit'))
    kill(s)
    e2 = start('/background', '/resume')
    ck('업데이트 뒤 잠시 꺼 둔 채 켜진 것도 새 스레드가 Critical 이 아님', (state(e2) or [''])[0] == '1' and cmd(e2, 11, 'Crit') == ['0'], (state(e2), cmd(e2, 11, 'Crit')))

    # --- 트레이 메뉴의 끝내기는 꺼 둔 표시를 지운다
    cmd(e2, 12)
    ck('잠시 꺼 둔 채 트레이 메뉴로 끝내면 설정의 표시를 지움', gone(e2) and ini('Paused') == '0', (e2.poll(), ini('Paused')))

    # --- 둘이 거의 동시에 켜질 때: 서로 물러나거나 서로 꺼서 둘 다 없어지지 않고, 둘 다 남지도 않는다
    for n in range(3):
        x = start('/background'); y = start('/background')
        time.sleep(5)
        alive = [p for p in (x, y) if p.poll() is None]
        ck('자동으로 둘이 동시에 켜지면 하나만 남음 (%d번째)' % (n + 1), len(alive) == 1 and main_window(alive[0]), (x.poll(), y.poll()))
        for p in alive: kill(p)
    x = start(); y = start()
    time.sleep(7)
    alive = [p for p in (x, y) if p.poll() is None]
    ck('직접 둘을 동시에 켜면 하나만 남고 설정 창이 뜸', len(alive) == 1 and entry_shown(alive[0], 2), (x.poll(), y.poll()))
    for p in alive: kill(p)
    err = [x for x in read(LOG) if x.startswith('ERROR')]
    ck('오류 없음', not err, err)
except Exception:
    say(traceback.format_exc()); res.append(False)
finally:
    for pr in procs:
        if pr.poll() is None: kill(pr)
    shutil.rmtree(D, ignore_errors=True); shutil.rmtree(D + '2', ignore_errors=True); shutil.rmtree(D + '3', ignore_errors=True)
    if os.path.exists(LOG): os.remove(LOG)
say('결과: %d/%d' % (sum(res), len(res)))
out.close()
sys.exit(0 if all(res) else 1)
