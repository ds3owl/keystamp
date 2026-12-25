"""키를 눌렀을 때 불리는 함수들을, 키를 실제로 보내지 않고 불러 본다 (보낼 것은 파일에 적힌다). desk.py 가 보이지 않는 데스크톱에서 돌린다.
사용: logic_test.py <exe> <ahk> <결과 파일>"""
import ctypes as C, ctypes.wintypes as W, os, shutil, subprocess, sys, traceback
exe, script, outp = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3]
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, 'td_logic'); LOG = os.path.join(HERE, 'logic_log.txt'); INC = os.path.join(HERE, 'logic_inc.ahk')
P, M = 'P123456789012', 'third.sample@example.com'
out = open(outp, 'w', encoding='utf-8')
res = []


def say(*a):
    out.write(' '.join(str(x) for x in a) + '\n'); out.flush()


class BLOB(C.Structure):
    _fields_ = [('n', W.DWORD), ('p', C.c_void_p)]


def protect(s):
    b = s.encode('utf-8'); buf = C.create_string_buffer(b, len(b)); i = BLOB(len(b), C.cast(buf, C.c_void_p)); o = BLOB()
    assert C.windll.crypt32.CryptProtectData(C.byref(i), None, None, None, None, 1, C.byref(o))
    r = C.string_at(o.p, o.n); C.windll.kernel32.LocalFree(C.c_void_p(o.p)); return r


def run(key):
    shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
    open(os.path.join(D, 'vk50sc019.dat'), 'wb').write(protect('통관번호\n' + P))
    open(os.path.join(D, 'vk31sc002.dat'), 'wb').write(protect('메일\n' + M))
    open(os.path.join(D, 'vk32sc003.dat'), 'wb').write(b'not-a-real-file')
    open(os.path.join(D, 'settings.ini'), 'w', encoding='ascii').write('[General]\nKey=%s\nAutoStart=0\nLang=ko\n' % key)
    if os.path.exists(LOG): os.remove(LOG)
    env = dict(os.environ, QI_TEST_OUT=LOG)
    pr = subprocess.Popen([exe, '/include', INC, script, D, '/background'], env=env)
    try:
        pr.wait(45)
    except subprocess.TimeoutExpired:
        pr.kill(); say('시간 안에 끝나지 않음')
    try:
        return open(LOG, encoding='utf-8-sig').read().splitlines()
    except OSError:
        return []


def expect(name, key, tap, masked):
    got = run(key)
    mask = ['Send|{Blind}{vkE8}'] if masked else []
    want = ['VAL|start|%s|3|%d|%d' % (key, masked, masked),
            'MARK|combo', 'VAL|held|1', 'VAL|ready|1'] + mask + ['SendText|' + P] + mask + ['VAL|holding|1',
            'MARK|combo-repeat', 'MARK|combo-unknown',
            'MARK|up-after-use', 'VAL|down-after-up|0', 'VAL|ready-while-holding|1', 'VAL|ready-other|0', 'VAL|ready-after-keyup|0',
            'MARK|tap'] + tap + ['MARK|stale', 'VAL|stale-held|0',
            'MARK|unreadable'] + mask + mask + ['VAL|entry-open|1',
            'MARK|canhold', 'VAL|canhold|1', 'VAL|canhold-typing|0', 'VAL|canhold-passing|0', 'VAL|canhold-off|0',
            'MARK|long', 'SendText|' + M, 'VAL|pending|',
            'MARK|short', 'Send|{SC002}', 'VAL|pending|',
            'MARK|long-no-up', 'SendText|' + M, 'VAL|gave-up|1|',
            'MARK|numpad', 'Send|{vk61SC04F}', 'Send|{SC04F}', 'Send|{SC01E}',
            'MARK|pause', 'VAL|paused|1|1|Keystamp (잠시 꺼짐)|잠시 꺼 둔 상태입니다. 트레이 메뉴에서 다시 켤 수 있습니다.', 'VAL|resumed|0|0|Keystamp',
            'MARK|text', 'VAL|sec|0.35|1|0.2', 'VAL|repeats|1100', 'VAL|startup-off|010', 'MARK|end']
    ok = got == want
    res.append(ok); say('통과' if ok else '실패', name)
    if not ok:
        for i in range(max(len(got), len(want))):
            g = got[i] if i < len(got) else '(없음)'; w = want[i] if i < len(want) else '(없음)'
            say('   ', '같음' if g == w else '다름', '| 나온 것:', g, '| 기대:', w)


try:
    # Caps Lock: 직접 잡아 두는 키. 짧게 눌렀다 떼면 원래 기능을 보낸다.
    expect('Caps Lock 을 누르고 있을 키로', 'vk14sc03A', ['Send|{Blind}{vk14sc03A}'], False)
    # 왼쪽 Windows 키: 원래 기능을 살려 두는 키. 시작 메뉴가 열리지 않게 가리는 키를 앞뒤로 보낸다.
    expect('왼쪽 Windows 키를 누르고 있을 키로', 'vk5Bsc15B', [], True)
except Exception:
    res.append(False); say('시험 도중 오류'); say(traceback.format_exc())
finally:
    shutil.rmtree(D, ignore_errors=True)
say('결과: %d/%d' % (sum(res), len(res)))
out.close()
sys.exit(0 if all(res) else 1)
