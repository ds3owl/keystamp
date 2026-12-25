"""그림을 뽑을 때 쓸 가짜 저장 폴더를 만든다. 사용: mkdata.py <폴더> <ko 또는 en>"""
import ctypes as C, ctypes.wintypes as W, os, shutil, sys
d, lang = sys.argv[1], sys.argv[2]


class BLOB(C.Structure): _fields_ = [('n', W.DWORD), ('p', C.c_void_p)]


def protect(s):
    b = s.encode('utf-8'); buf = C.create_string_buffer(b, len(b)); i = BLOB(len(b), C.cast(buf, C.c_void_p)); o = BLOB()
    assert C.windll.crypt32.CryptProtectData(C.byref(i), None, None, None, None, 1, C.byref(o))
    r = C.string_at(o.p, o.n); C.windll.kernel32.LocalFree(C.c_void_p(o.p)); return r


shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
names = {'ko': ('통관번호', '계좌번호', '메일 주소'), 'en': ('Customs number', 'Bank account', 'Email')}[lang]
for f, n, t in (('vk50sc019', names[0], 'P123456789012'), ('vk41sc01E', names[1], 'fake-bank 110-222-333444'), ('vk78sc043', names[2], 'third.sample@example.com')):
    open(os.path.join(d, f + '.dat'), 'wb').write(protect(n + '\n' + t))
open(os.path.join(d, 'settings.ini'), 'w', encoding='utf-16').write('[General]\nKey=vk14sc03A\nAutoStart=0\nLang=%s\nExclude=EXCEL.EXE|Photoshop.exe\n' % lang)
