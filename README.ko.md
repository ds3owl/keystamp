# Keystamp

저장해 둔 글을 키 하나로 써 넣는 윈도우용 빠른 입력 도구입니다.

키마다 글을 넣어 둡니다. 예를 들어 P에는 통관번호, A에는 계좌번호, F9에는 메일 주소를 넣습니다. 그 키를 누르면 커서 자리에 글이 써집니다. 목록을 열어 고를 필요가 없습니다.

[English](README.md)

![Keystamp 설정 창](docs/keys.ko.png)

## 쓰는 방법 두 가지

1. **키 하나를 누른 채 다른 키를 누릅니다.** 누르고 있을 키는 직접 고릅니다. 예를 들면 Caps Lock이나 왼쪽 Windows 키입니다. 그 키를 누른 채 P를 누르면 P에 넣어 둔 글이 써집니다.
2. **길게 누릅니다.** P만 살짝 길게 누릅니다. 기본 시간은 0.35초입니다. 짧게 치면 평소처럼 `p`가 써집니다.

두 방법은 함께 쓸 수 있습니다. 길게 누르기는 끌 수 있고, 시간도 바꿀 수 있습니다.

## 설치

1. [Releases](../../releases/latest)에서 `Keystamp-x.y.z.zip`을 받아 원하는 곳에 풉니다.
2. `Keystamp.exe`를 실행합니다. 설정 창이 열립니다.

64비트 윈도우 10 또는 11이 필요합니다. 설치 프로그램이 없고, 관리자 권한도 필요하지 않습니다.

내려받는 파일에는 코드 서명이 없습니다. 처음 실행할 때 Windows SmartScreen이나 백신이 경고를 보일 수 있습니다.

## 처음 설정

1. **키와 내용** 탭의 *누르고 있을 키* 아래에서 **키 고르기**를 누릅니다. 그다음 쓰려는 키를 한 번 눌렀다 뗍니다.
   - 글자, 숫자, 기호 키와 스페이스는 고를 수 없습니다.
   - Fn 키는 고를 수 없습니다. Fn은 키보드 안에서만 처리되어 윈도우에 신호가 오지 않습니다.
2. 두 번째 **키 고르기**를 누르고, 글을 넣을 키를 누릅니다. 이름과 써 넣을 내용을 적고 **저장**을 누릅니다.

Keystamp는 트레이에 남아 있습니다. 트레이 그림을 누르면 설정 창이 다시 열립니다. 창을 닫아도 Keystamp는 꺼지지 않습니다. 끄려면 트레이 메뉴에서 **끝내기**를 누릅니다.

## 설정

- **넣어 둔 키만 길게 눌러서 쓰기**: 길게 누르기를 켜거나 끕니다. 시간은 0.2초부터 1초까지 고를 수 있습니다.
- **길게 누르기를 받지 않을 프로그램**: 게임이나 그림 도구처럼 키를 길게 누르는 프로그램을 넣습니다. 전체 화면 프로그램과 Steam, Epic, Riot 게임은 넣지 않아도 길게 누르기를 받지 않습니다.
- **윈도우를 켤 때 자동으로 켜기**: 처음에는 켜져 있습니다. 시작프로그램 폴더에 바로 가기를 만듭니다.
- 트레이 메뉴의 **잠시 끄기**: 다시 켤 때까지 Keystamp를 꺼 둡니다.

## 길게 누르기가 타자를 방해하지 않는 이유

- 마지막 글자를 치고 0.7초가 지나야 길게 누르기를 받습니다. 그래서 평소 타자는 늦어지지 않습니다.
- Ctrl, Shift, Alt, Windows 키를 누르고 있을 때는 길게 누르기를 받지 않습니다.
- Backspace, 화살표, Enter처럼 원래 길게 누르면 반복되는 키에도 글을 넣을 수 있습니다. 그러면 그 키를 길게 누를 때 반복 대신 글이 써집니다. 그런 키를 고르면 Keystamp가 이 점을 알려 줍니다.

키는 키보드의 자리로 구분합니다. 그래서 한글 상태에서도 똑같이 작동합니다. 한글을 치던 중이면 그 글자를 먼저 확정한 뒤에 씁니다.

## 글이 저장되는 곳

- 글은 `%LOCALAPPDATA%\Keystamp`에 키마다 파일 하나로 저장됩니다. 파일은 Windows DPAPI로 암호화되며, 지금 윈도우 계정에서만 풀립니다.
- 저장한 글은 설정 창에 다시 보이지 않습니다. 바꾸려면 새 글을 적고 저장합니다.
- 클립보드를 쓰지 않습니다. 네트워크에 연결하지 않습니다.
- PC를 바꾸거나 윈도우를 다시 설치하면 파일을 읽을 수 없습니다. 글을 다시 넣어야 합니다.

Keystamp는 편하게 쓰려는 도구이며 비밀번호 관리자가 아닙니다. 잠기지 않은 내 윈도우 화면을 쓸 수 있는 사람은 저장한 글을 써 넣을 수 있습니다. 내 계정으로 실행되는 다른 프로그램도 윈도우에 요청해 파일을 풀 수 있습니다. 이 점을 생각해 넣을 글을 정하시기 바랍니다.

## 제한

- 관리자 권한으로 켠 프로그램 안에서는 써지지 않습니다. 윈도우가 막기 때문입니다.
- 누르고 있을 키가 Windows 키이면 Windows + L은 그대로 화면을 잠급니다. 그때 L에 넣은 글은 길게 누르기로만 써집니다.
- 키 하나에 넣는 글은 한 줄입니다.
- 글은 지금 포커스가 있는 창에 키 입력으로 써집니다.

## 지우기

1. 설정 창의 **설정** 탭에서 **윈도우를 켤 때 자동으로 켜기**를 끕니다.
2. 트레이 메뉴에서 **끝내기**를 누릅니다.
3. Keystamp 폴더를 지웁니다. 저장한 글까지 지우려면 `%LOCALAPPDATA%\Keystamp`도 지웁니다.

## 만들기와 시험

```
powershell -ExecutionPolicy Bypass -File build.ps1
```

공식 AutoHotkey v2 압축 파일을 받아 SHA-256을 확인하고 `dist\Keystamp-x.y.z.zip`을 만듭니다.

시험에는 윈도우의 Python 3이 필요합니다. 시험은 지어낸 글과 따로 만든 저장 폴더만 씁니다.

```
python tests\desk.py tests\gui_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\desk.py tests\logic_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\desk.py tests\pick_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\drive_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
python tests\capture_test.py dist\Keystamp\Keystamp.exe dist\Keystamp\Keystamp.ahk
```

- `gui_test`, `logic_test`, `pick_test`는 보이지 않는 데스크톱에서 창 메시지만으로 돕니다. 키를 읽거나 보내지 않으므로 컴퓨터를 쓰는 중에도 돌릴 수 있습니다.
- `drive_test`와 `capture_test`는 실제 키보드에 없는 자리로 진짜 키 신호를 보냅니다. 보조 스크립트가 그 신호를 다른 프로그램에 닿기 전에 막습니다. `capture_test`는 잠깐씩 모든 키 입력을 받아 가므로, 10분 넘게 입력이 없을 때만 돕니다.

## 라이선스

Keystamp는 MIT 라이선스를 따릅니다. [LICENSE](LICENSE)를 보십시오.

배포 압축 파일의 `Keystamp.exe`는 AutoHotkey v2 프로그램을 고치지 않고 이름만 바꾼 것입니다. AutoHotkey는 GNU GPL v2를 따릅니다. [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)를 보십시오.
