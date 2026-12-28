"""키를 눌렀을 때 불리는 함수들을, 키를 실제로 보내지 않고 불러 본다 (보낼 것은 파일에 적힌다). desk.py 가 보이지 않는 데스크톱에서 돌린다.
사용: logic_test.py <exe> <ahk> <결과 파일>"""
import concurrent.futures, ctypes as C, ctypes.wintypes as W, os, shutil, subprocess, sys, traceback
exe, script, outp = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3]
HERE = os.path.dirname(os.path.abspath(__file__))
INC = os.path.join(HERE, 'logic_inc.ahk')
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
    # 고른 키마다 따로 폴더와 스크립트 사본을 둔다. 같은 경로의 것이 여럿 켜지면 서로 먼저 것을 끄므로, 함께 돌리려면 경로가 달라야 한다
    D = os.path.join(HERE, 'td_logic_' + key); LOG = D + '.txt'; copy = os.path.join(D, 'app', 'Keystamp.ahk')
    shutil.rmtree(D, ignore_errors=True); os.makedirs(os.path.dirname(copy)); shutil.copy(script, copy)
    open(os.path.join(D, 'vk50sc019.dat'), 'wb').write(protect('통관번호\n' + P))
    open(os.path.join(D, 'vk31sc002.dat'), 'wb').write(protect('메일\n' + M))
    open(os.path.join(D, 'vk32sc003.dat'), 'wb').write(b'not-a-real-file')
    open(os.path.join(D, 'settings.ini'), 'w', encoding='ascii').write('[General]\nKey=%s\nAutoStart=0\nLang=ko\n' % key)
    if os.path.exists(LOG): os.remove(LOG)
    env = dict(os.environ, QI_TEST_OUT=LOG)
    pr = subprocess.Popen([exe, '/include', INC, copy, D, '/background'], env=env)
    try:
        pr.wait(240)
    except subprocess.TimeoutExpired:
        pr.kill(); say('시간 안에 끝나지 않음')
    try:
        return open(LOG, encoding='utf-8-sig').read().splitlines()
    except OSError:
        return []
    finally:
        shutil.rmtree(D, ignore_errors=True)
        if os.path.exists(LOG): os.remove(LOG)


def expect(name, key, tap, masked, mod=''):
    """tap: 고른 키만 짧게 눌렀다 뗐을 때 보내는 것, masked: 시작 메뉴를 가리는 키를 보내는가, mod: Ctrl 같은 키일 때 그 이름"""
    got = run(key)
    mask = ['Send|{Blind}{vkE8}'] if masked else []
    lift = ['Send|{Blind}{%s up}' % mod] if mod else []          # 내용을 쓰는 동안 고른 키를 잠깐 뗀다
    back = ['Send|{Blind}{%s DownR}' % mod] if mod else []       # 쓴 뒤 되돌린다
    typed = lambda text: mask + lift + ['SendText|' + text] + back + mask
    forget = ['Send|{Blind}'] if mod else []                    # 고른 키를 뗀 뒤, AutoHotkey 가 '눌러 둔 키'로 기억한 것을 지운다
    one, a = 'Send|{vk31SC002}', 'vk41sc01E'                       # 넣어 둔 키(1)를 짧게 쳤을 때 나가는 것, 다른 키(A)
    m = '1' if mod else '0'
    tid = key                                                       # 받아 둔 고른 키를 다시 보낼 때의 이름
    trigger = ['VAL|trigger-take|110 000 000 000 110 00', 'VAL|trigger-still-passing|0000|11', 'VAL|trigger-repeat|1|1'] + tap if not mod else [
        'VAL|trigger-clock|0|1|1', 'MARK|burst-while-waiting', 'VAL|caught|1|1|0', 'VAL|again|1', 'VAL|ready|0|0', one,
        'Send|{Blind}{%s DownR}' % tid, 'Send|{Blind}{vkA0sc02A DownR}', 'Send|{Blind}{vk50sc019 down}'] + mask + ['Send|{Blind}{vk50sc019 up}',
        'Send|{Blind}{vkA0sc02A up}', 'Send|{Blind}{%s up}' % tid, 'VAL|marked|0|0|0',
        'MARK|person-while-waiting', 'VAL|ready|1', one, 'Send|{Blind}{%s DownR}' % tid] + mask + typed(P) + ['VAL|held|1', 'Send|{Blind}{%s up}' % tid, 'VAL|clean|0|0|0|',
        'MARK|item-first', 'SendText|' + M, 'Send|{Blind}{%s DownR}' % tid] + mask + ['VAL|typed|SC002|1|1'] + forget + ['VAL|clean|0|0', 'MARK|shortcut-end']
    want = ['VAL|start|%s|3|%s|%d' % (key, m, masked),
            'MARK|combo', 'VAL|held|1', 'VAL|ready|1'] + typed(P) + ['VAL|holding|1|' + m,
            'MARK|combo-repeat', 'MARK|combo-unknown',
            'MARK|up-after-use'] + forget + ['VAL|down-after-up|0|0', 'VAL|ready-while-holding|1', 'VAL|ready-other|0', 'VAL|ready-after-keyup|0',
            'MARK|tap'] + tap + [
            'MARK|missed-up', 'VAL|held-fresh|1', 'VAL|held-later|%d' % (not mod), 'VAL|ready-later|%d' % (not mod)] + tap + [
            'MARK|altgr', 'VAL|held-altgr|%d' % (mod != 'LControl'), 'VAL|held-ralt|1'] + tap + [
            'MARK|stale', 'VAL|stale-held|0',
            'MARK|unreadable'] + mask + lift + back + mask + forget + ['VAL|entry-open|1',
            'MARK|canhold', 'VAL|canhold-typing|0', 'VAL|canhold-passing|0', 'VAL|canhold-off|0', 'VAL|canhold-shift|0', 'VAL|idle||0',
            'MARK|long', 'VAL|canhold|1', 'VAL|waiting|SC002|0|1', 'VAL|canhold-repeat|1', 'VAL|canhold-other|0',
            'SendText|' + M, 'VAL|typed|SC002|1|0', 'VAL|canhold-held|1', 'VAL|pending|',
            'MARK|short', one, 'VAL|pending||1', 'VAL|canhold-grabbing|0', 'VAL|grab-ended|0',
            'MARK|roll', one, 'Send|{Blind}{%s down}' % a, 'VAL|pending||1', 'Send|{Blind}{%s up}' % a, 'VAL|passing|0',
            'MARK|shift-letter', 'VAL|buffered|1|SC002', one, 'Send|{Blind}{vkA0sc02A DownR}', 'Send|{Blind}{%s down}' % a,
            'Send|{Blind}{%s up}' % a, 'Send|{Blind}{vkA0sc02A up}',
            'MARK|shift-long', 'SendText|' + M, 'Send|{Blind}{vkA0sc02A DownR}', 'VAL|typed|SC002|1',
            'MARK|packet', one, 'SendText|가',
            'MARK|combo-while-waiting', one] + typed(P) + ['VAL|pending|'] + forget + [
            'MARK|pause-while-waiting', one, 'VAL|paused|1|',
            'MARK|long-no-up', 'SendText|' + M, 'VAL|held|SC002|1', 'VAL|gave-up||0',
            'MARK|late-up', one, 'VAL|pending||0',
            'MARK|queued-up', one, 'VAL|pending||0',
            'MARK|lost-up', one, 'VAL|pending||0',
            'MARK|held-phys', 'SendText|' + M, 'VAL|typed|SC002|1',
            'MARK|window-changed', one, 'VAL|pending||0', 'VAL|repeat-after-change|1|0',
            'MARK|up-seen-only', 'SendText|' + M, 'VAL|released||0',
            'MARK|trigger-while-waiting'] + (['VAL|pending|SC002', one] if mod else [one, 'VAL|pending|'] + tap) + [
            'MARK|ready-after-up', 'VAL|ready-same-key|0|1', 'VAL|ready-after-up|1', one,
            'MARK|settle', one, 'Send|{Blind}{vkA0sc02A DownR}', 'VAL|held|1|0'] + mask + lift + [
            'SendText|' + P, 'Send|{Blind}{vkA0 up}'] + back + mask + forget + ['VAL|held|0',
            'MARK|refresh'] + typed(P) + ['VAL|fresh|1'] + forget + [
            'MARK|nested'] + mask + ['SendText|' + P] + mask + ['VAL|lifted-kept|1',
            'MARK|soft-hold'] + ((typed(P) + ['VAL|pressed|1|1'] + forget + ['VAL|pressed-after-up|0|0|0'] + mask + lift + ['SendText|' + P] + mask + ['VAL|pressed|0|0']) if mod else []) + [
            'MARK|menu', 'VAL|in-menu|1|SC002|1|0', 'VAL|repeat-in-menu|1', 'Send|{Blind}{vkA0 up}', 'VAL|after-menu|SC002|1|0|0', 'VAL|released||0',
            'MARK|menu-idle', 'VAL|holding-kept|1', 'VAL|canhold-in-menu|0', 'VAL|holding-in-menu|0', 'VAL|ready-in-menu|0'] + ([] if mod else ['VAL|trigger-in-menu|1|0']) + ['VAL|canhold-after-menu|1', one,
            'MARK|menu-key', 'VAL|menu-passed|0|0|0', 'VAL|menu-taken|0|1|1|1', 'Send|{SC15D}', 'VAL|menu-combo|1|1', 'VAL|menu-forgotten|0', 'VAL|menu-watched|1|0',
            'VAL|menu-by-vk|1|0', 'VAL|menu-vk-taken|0|1|0|1|1', 'Send|{vk5DSC06B}', 'VAL|menu-role|0|0|0', 'VAL|plain-taken|0|1|0', 'Send|{SC06B}',
            'MARK|numpad', 'Send|{vk61SC04F}', 'Send|{SC04F}', 'Send|{vk41SC01E}', 'Send|{SC045}', 'Send|{vk5DSC04F}',
            'VAL|twin-newer-first|vk5Dsc043|apps|1', 'VAL|twin-newer-last|vk78sc043|f9|0', 'VAL|twin-keep|0|1|0', 'VAL|twin-drop|0|0|0',
            'MARK|shortcut', 'VAL|extra-mod|%s|1' % ('0000000' if mod else '11111111'), 'VAL|extra-caught|%d' % (not mod),
            'VAL|extra-numpad|%s' % ('000000' if not mod else '111000'), 'VAL|burst|' + ('|0011|0011|0001' if mod else '|1111|1111|1111'),
            'VAL|repeat-after-pass|0', 'VAL|still-passing|1|0', 'VAL|again-after-pass|0|1'] + tap + ['VAL|hold-with-ctrl|0'] + trigger + (['VAL|altgr-ctrl|1|0'] if mod == 'RAlt' else []) + [
            'MARK|pause', 'VAL|paused|1|1|Keystamp (잠시 꺼짐)|잠시 꺼 둔 상태입니다. 트레이 메뉴에서 다시 켤 수 있습니다.|1', 'VAL|resumed|0|0|Keystamp|0',
            'MARK|text', 'VAL|sec|0.35|1|0.2', 'VAL|repeats|1100', 'VAL|older|111010', 'VAL|startup-off|010', 'MARK|end']
    ok = got == want
    res.append(ok); lines = [('통과 ' if ok else '실패 ') + name]
    if not ok:
        for i in range(max(len(got), len(want))):
            g = got[i] if i < len(got) else '(없음)'; w = want[i] if i < len(want) else '(없음)'
            if g != w: lines.append('    %d번째 줄 | 나온 것: %s | 기대: %s' % (i + 1, g, w))
    say('\n'.join(lines[:40]))


CASES = [
    # Caps Lock: 직접 잡아 두는 키. 짧게 눌렀다 떼면 원래 기능을 보낸다.
    ('Caps Lock 을 누르고 있을 키로', 'vk14sc03A', ['Send|{Blind}{vk14sc03A}'], False),
    # 왼쪽 Windows 키: 원래 기능을 살려 두는 키. 시작 메뉴가 열리지 않게 가리는 키를 앞뒤로 보낸다.
    ('왼쪽 Windows 키를 누르고 있을 키로', 'vk5Bsc15B', [], True, 'LWin'),
    # 왼쪽 Ctrl: AltGr 이 있는 자판에서는 AltGr 을 누를 때 끼어드는 왼쪽 Ctrl 과 가려야 한다.
    ('왼쪽 Ctrl 을 누르고 있을 키로', 'vkA2sc01D', [], False, 'LControl'),
    # 오른쪽 Alt: AltGr 이 있는 자판에서는 AltGr 을 누를 때 왼쪽 Ctrl 이 끼어든다.
    ('오른쪽 Alt 를 누르고 있을 키로', 'vkA5sc138', [], True, 'RAlt')]
try:
    with concurrent.futures.ThreadPoolExecutor(len(CASES)) as pool:      # 기다리는 시간이 대부분이라 함께 돌린다
        for job in [pool.submit(expect, *case) for case in CASES]: job.result()
except Exception:
    res.append(False); say('시험 도중 오류'); say(traceback.format_exc())
say('결과: %d/%d' % (sum(res), len(res)))
out.close()
sys.exit(0 if all(res) else 1)
