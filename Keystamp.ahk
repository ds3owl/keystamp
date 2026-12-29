; Keystamp 0.1.5 — 키마다 넣어 둔 내용을 두 가지 방법으로 써 넣는다. (MIT License, https://opensource.org/license/mit)
;  1) 고른 키를 누른 채, 내용을 넣어 둔 키를 누른다.
;  2) 글자를 치다 멈춘 뒤(IdleMs) 내용을 넣어 둔 키만 살짝 길게(HoldMs) 누른다. 짧게 치면 그 키의 평소 기능이다.
;
; 어느 키에 무엇을 넣을지, 누르고 있을 키가 무엇인지는 쓰는 사람이 설정 창에서 그 키를 직접 눌러 정한다.
; 글자, 숫자, 기호 키와 스페이스는 누르고 있을 키로 고를 수 없다.
; Fn 키는 고를 수 없다. Fn 은 키보드 안에서만 처리되어 윈도우에 신호가 오지 않는다.
; 내용은 윈도우 계정에 묶인 암호화(DPAPI)로만 저장하고, 클립보드를 쓰지 않는다.
; 키는 키 위치 번호(sc)로 잡으므로 한글 상태에서도 똑같이 작동한다.
#Requires AutoHotkey v2.0
#SingleInstance Off       ; 이미 켜져 있는 것은 아래에서 직접 살핀다 (다른 폴더에 설치된 것도 하나로 보려고)
Persistent
KeyHistory 0              ; 누른 키와 써 넣은 글자의 기록을 메모리에 남기지 않는다
ListLines 0
SetStoreCapsLockMode false
SendMode "Event"          ; 기본 방식은 보내는 동안 키 감시가 꺼져, 그때 뗀 키를 놓친다
SetKeyDelay 0, -1         ; 글자 사이를 아주 잠깐 쉰다. 전혀 쉬지 않으면 글자를 빠뜨리는 프로그램이 있다
A_MaxHotkeysPerInterval := 1000    ; 키를 누르고 있으면 반복 신호가 계속 오므로 경고 한도를 넉넉히 둔다

AppId := "Keystamp"   ; 프로그램 이름. 저장 폴더, 바로 가기, 그림 파일의 이름이기도 하다
IdleMs := 700       ; 마지막 글자를 친 뒤 이만큼 지나야 길게 누르기를 받는다 (평소 타자와 구분)
TapMs := 500        ; 고른 키를 이보다 짧게 눌렀다 떼면 그 키의 원래 기능을 한다
StaleMs := 5000     ; 고른 키를 뗀 신호를 놓쳤을 때, 이 시간 뒤에는 누르지 않은 것으로 본다
GoneMs := 2500      ; 누르고 있던 키의 신호가 이만큼 끊기면 뗀 것으로 본다 (뗀 신호를 놓쳤을 때)
RepeatMs := 1100    ; 누르고 있는 키의 반복 신호가 시작되기까지 걸릴 수 있는 가장 긴 시간 (윈도우 설정에서 길어야 1초쯤)
GraceMs := 100      ; Ctrl 같은 키를 누른 뒤 이만큼은 윈도우가 아는 상태와 맞춰 보지 않는다 (아직 반영되지 않았을 수 있다)
BurstMs := 20       ; 다른 프로그램이 보낸 '고른 키'와 '넣어 둔 키'가 이보다 가까이 붙어 오면, 단축키 하나를 한꺼번에 보낸 것으로 본다
BurstKeyMs := 10    ; 키보드가 보낸 두 키일 때의 같은 값. 손으로 잇달아 누를 수 있는 가장 짧은 틈보다 짧게 둔다
QuietMs := 30       ; 길게 누르는지 기다리다 받아 둔 키를 다시 보낸 뒤, 키 신호가 이만큼 끊기면 받아 두기를 끝낸다
Times := [200, 250, 300, 350, 400, 500, 600, 800, 1000]    ; 고를 수 있는 길게 누르는 시간
Games := "i)steamapps|Epic Games|Riot Games|mGBA|RetroArch|Dolphin|melonDS|EmuHawk|Ryujinx"    ; 길게 누르기를 받지 않을 프로그램

DataDir := EnvGet("LOCALAPPDATA") "\" AppId
Background := false ; 윈도우를 켤 때 자동으로 켜진 것인가. 그때는 설정 창을 띄우지 않는다
Custom := false     ; 저장 폴더를 따로 받았는가 (시험할 때). 그때는 진짜 시작프로그램 폴더를 건드리지 않는다
Resume := false     ; 켜져 있던 것의 자리를 잇는가 (업데이트 때문에 다시 켜졌거나, 켜져 있는데 다시 켰거나). 그때는 잠시 꺼 둔 상태를 되살린다
for arg in A_Args {
    if arg = "/background"
        Background := true
    else if arg = "/resume"
        Resume := true
    else
        DataDir := arg, Custom := true
}
Packaged := IsPackaged()    ; Microsoft Store 판(MSIX 꾸러미)인가. 그때는 자동 시작을 꾸러미의 시작 작업으로 한다
if Packaged {
    if StartedByWindows()
        Background := true
    ; Store 는 업데이트할 때 켜져 있는 프로그램을 끄고, 다시 켜 달라고 해 둔 프로그램만 다시 켠다.
    ; 다시 켤 때 붙일 말은 AutoHotkey 가 아는 /restart 만 쓴다 (모르는 말은 스크립트 파일 이름으로 읽어 버린다).
    if InStr(DllCall("GetCommandLineW", "Str"), " /restart")
        Background := true, Resume := true
    try DllCall("RegisterApplicationRestart", "WStr", "/restart", "UInt", 11)    ; 11 = 오류로 꺼졌을 때와 PC 를 다시 켰을 때는 빼고
}
; 먼저 켜져 있는 Keystamp 가 있을 때: 자동으로 켜진 쪽은 조용히 물러난다 (먼저 켜진 쪽의 창에 치던 내용을 지우지 않는다).
; 직접 켠 쪽은 먼저 켜져 있던 것을 끄고 그 자리를 잇는다. 나보다 늦게 켜진 것은 세지 않는다: 둘이 거의 동시에 켜져도
; (설치한 것과 Store 것이 함께 자동으로 켜질 때, 바로 가기를 잇달아 두 번 눌렀을 때) 서로 물러나거나 서로 꺼서 둘 다 없어지지 않고 하나가 남는다.
Took := 0               ; 자리를 이은 Keystamp 의 상태: 2 = 잠시 꺼 둠, 1 = 켜짐, 0 = 이은 것이 없거나 알 수 없음
if (Others := OlderCopies()).Length {
    if Background
        ExitApp
    Took := CopiesState(Others)
    if Took
        ShowState(Took) ; 먼저 것을 끄며 기다리는 동안 또 하나가 자리를 이으러 오면, 이어받은 상태를 그쪽이 본다
    CloseCopies(Others)
    Resume := true      ; 잠시 꺼 둔 채로 설정 창을 열려고 다시 켠 것일 수 있다. 꺼 둔 상태를 그대로 잇는다
}
SetTimer SecondLook, -1500

; 거의 동시에 켜지면 먼저 켜진 쪽의 창이 아직 만들어지지 않아 못 보고 지나칠 수 있다. 조금 뒤에 한 번 더 본다.
SecondLook() {
    if !(older := OlderCopies()).Length
        return
    if Background
        ExitApp
    CloseCopies(older)
}
try DirCreate DataDir
IniPath := DataDir "\settings.ini"
StartLink := (Custom ? DataDir : A_Startup) "\" AppId ".lnk"    ; 윈도우를 켤 때 자동으로 켜는 바로 가기
IconPath := A_ScriptDir "\" AppId ".ico"
; 윈도우의 '시작 앱' 설정이나 작업 관리자에서 꺼 둔 표시가 있는 곳
StartApproved := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder"
Conf(key, default := "") => IniRead(IniPath, "General", key, default)

; 설정 파일에 적는다. 적지 못해도(읽기 전용이거나 권한이 없을 때) 프로그램은 그대로 돈다. 적었으면 true.
SetConf(key, value) {
    try {
        DirCreate DataDir              ; 켜져 있는 동안 폴더가 지워졌으면 다시 만든다 (있으면 아무 일도 하지 않는다)
        IniWrite value, IniPath, "General", key
    } catch {
        return false
    }
    return true
}

; 스크립트의 주 창 제목("스크립트 경로 - AutoHotkey v2...")이 Keystamp 의 것인가.
; 시험할 때(custom)는 같은 경로의 것만 같은 프로그램으로 본다. 그래서 시험이 쓰는 사람이 켜 둔 Keystamp 를 건드리지 않는다.
IsCopy(title, custom, path) => custom ? InStr(title, path " - ") = 1 : title ~= "i)\\\Q" AppId ".ahk\E - AutoHotkey"

; 프로세스가 켜진 때 (윈도우의 시각 값). 알 수 없으면 0
StartedAt(pid) {
    made := 0
    try if handle := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", pid, "Ptr") {
        DllCall("GetProcessTimes", "Ptr", handle, "Int64*", &made, "Int64*", 0, "Int64*", 0, "Int64*", 0)
        DllCall("CloseHandle", "Ptr", handle)
    }
    return made
}

; 나보다 먼저 켜진 프로세스인가. mine 과 other 는 켜진 때이고, 알 수 없으면(0) 먼저 켜진 것으로 본다. 같으면 번호가 작은 쪽이 먼저다.
IsOlder(mine, me, other, pid) => !mine || !other || other < mine || (other = mine && pid < me)

; 나보다 먼저 켜져 있는 다른 Keystamp 들의 주 창
OlderCopies() {
    found := []
    me := DllCall("GetCurrentProcessId", "UInt"), mine := StartedAt(me)
    hidden := A_DetectHiddenWindows
    DetectHiddenWindows true
    try for hwnd in WinGetList("ahk_class AutoHotkey")
        try if hwnd != A_ScriptHwnd && IsCopy(WinGetTitle(hwnd), Custom, A_ScriptFullPath) {
            pid := WinGetPID(hwnd)
            if pid != me && IsOlder(mine, me, StartedAt(pid), pid)
                found.Push(hwnd)
        }
    DetectHiddenWindows hidden
    return found
}

; 다른 Keystamp 가 물어볼 수 있게, 잠시 꺼 두었는지를 주 창에 적어 둔다 (1 = 켜짐, 2 = 잠시 꺼 둠).
; 설치한 것과 Store 것은 설정 파일이 따로여서, 자리를 이을 때는 자기 설정 파일이 아니라 끄는 쪽의 지금 상태를 본다.
ShowState(state := 0) => DllCall("SetProp", "Ptr", A_ScriptHwnd, "Str", AppId "State", "Ptr", state || (Paused ? 2 : 1))

; 끄려는 Keystamp 들의 상태: 하나라도 잠시 꺼 두었으면 2, 아니고 켜져 있다고 적어 둔 것이 있으면 1,
; 적어 둔 것이 없으면 0 (0.1.2 까지는 적어 두지 않는다. 그때는 전처럼 설정 파일을 본다).
CopiesState(list) {
    state := 0
    for hwnd in list
        try {
            s := DllCall("GetProp", "Ptr", hwnd, "Str", AppId "State", "Ptr")
            if s = 2
                return 2
            if s = 1
                state := 1
        }
    return state
}

; 다른 Keystamp 를 끈다. 주 창에 닫으라고 알리면 그 스크립트가 스스로 끝난다. 3초 안에 끝나지 않으면 그대로 둔다.
CloseCopies(list) {
    hidden := A_DetectHiddenWindows
    DetectHiddenWindows true
    for hwnd in list
        try {
            pid := WinGetPID(hwnd)
            PostMessage 0x10, 0, 0, , hwnd
            ProcessWaitClose pid, 3
        }
    DetectHiddenWindows hidden
}

; 화면 언어. 윈도우 표시 언어가 한국어이면 한국어, 아니면 영어. 설정 파일에 Lang=ko 나 Lang=en 을 적으면 그쪽을 따른다.
Lang := Conf("Lang")
if Lang != "ko" && Lang != "en"
    Lang := (DllCall("GetUserDefaultUILanguage", "UShort") & 0x3FF) = 0x12 ? "ko" : "en"
Texts := Map(
    "tipPaused", ["{1} (잠시 꺼짐)", "{1} (paused)"],
    "traySet", ["설정", "Settings"],
    "trayPause", ["잠시 끄기", "Pause"],
    "trayExit", ["끝내기", "Exit"],
    "tabKeys", ["키와 내용", "Keys"],
    "tabSet", ["설정", "Settings"],
    "fn", ["Fn 키는 고를 수 없습니다. Fn은 키보드 안에서만 처리되어 윈도우에 신호가 오지 않습니다.",
        "The Fn key cannot be chosen. Fn is handled inside the keyboard and Windows never sees it."],
    "none", ["아직 고르지 않음", "Not chosen yet"],
    "holdTitle", ["누르고 있을 키", "Key to hold"],
    "pick", ["키 고르기", "Choose key"],
    "pickBusy", ["키를 누르세요", "Press a key"],
    "itemsTitle", ["키마다 넣을 내용", "Text for each key"],
    "colKey", ["키", "Key"],
    "colName", ["이름", "Name"],
    "itemKey", ["넣을 키", "Key"],
    "name", ["이름", "Name"],
    "namePh", ["예: 통관번호", "e.g. Email"],
    "text", ["써 넣을 내용", "Text to type"],
    "textSaved", ["저장됨 (바꿀 때만 입력)", "Saved (type only to change it)"],
    "save", ["저장", "Save"],
    "delete", ["지우기", "Delete"],
    "hintBoth", ["{1} + 넣어 둔 키, 또는 넣어 둔 키만 살짝 길게 누르면 써집니다.",
        "Hold {1} and press a key that has text, or just press that key a little longer."],
    "hintCombo", ["{1} + 넣어 둔 키를 누르면 써집니다.", "Hold {1} and press a key that has text."],
    "hintLong", ["넣어 둔 키를 살짝 길게 누르면 써집니다. 누르고 있을 키를 고르면 그 키와 함께 눌러도 써집니다.",
        "Press a key that has text a little longer. Or choose a key to hold and press the two together."],
    "hintNone", ["누르고 있을 키를 고르거나 길게 누르기를 켜야 써집니다.",
        "Choose a key to hold, or turn on long press, to type your text."],
    "paused", ["잠시 꺼 둔 상태입니다. 트레이 메뉴에서 다시 켤 수 있습니다.", "Paused. Turn it back on from the tray menu."],
    "pickHold", ["누르고 있을 키를 한 번 눌렀다 떼 주세요. Esc 키를 누르면 취소합니다.",
        "Press and release the key you want to hold. Press Esc to cancel."],
    "pickItem", ["내용을 넣을 키를 한 번 눌렀다 떼 주세요. Esc 키를 누르면 취소합니다.",
        "Press and release the key that will hold the text. Press Esc to cancel."],
    "noSignal", ["키 신호를 받지 못했습니다.", "No key signal was received."],
    "oneKey", ["키를 하나만 눌렀다 떼 주세요. 고르기를 그만두었습니다.", "Press and release just one key. Choosing was cancelled."],
    "textKey", ["글자, 숫자, 기호 키와 스페이스는 누르고 있을 키로 고를 수 없습니다. 다른 키를 골라 주세요.",
        "Letter, number and symbol keys and Space cannot be the key to hold. Choose another key."],
    "usedKey", ["내용을 넣어 둔 키는 누르고 있을 키로 고를 수 없습니다. 다른 키를 골라 주세요.",
        "A key that has text cannot be the key to hold. Choose another key."],
    "badKey", ["이 키는 고를 수 없습니다. 다른 키를 골라 주세요.", "This key cannot be chosen. Choose another key."],
    "holdRepeat", ["{1} 키를 누르고 있을 키로 쓰면, 길게 눌러 반복하는 원래 기능은 쓸 수 없습니다.",
        "With {1} as the key to hold, its usual press-and-hold repeat no longer works."],
    "willLose", ["저장하면 {1} + {2}의 원래 기능({3})이 사라지고 내용이 써집니다.",
        "Once saved, {1} + {2} types your text. Its usual job ({3}) no longer works."],
    "lost", ["{1} + {2}의 원래 기능({3}) 대신 내용이 써집니다.", "{1} + {2} types your text instead of its usual job ({3})."],
    "fixed", ["{1} + {2}의 원래 기능({3})은 바꾸지 못합니다.", "{1} + {2} always does its usual job ({3}). This cannot be changed."],
    "fixedLong", ["{1}에 넣은 내용은 길게 눌러서 써 주세요.", "Long-press {1} to type its text."],
    "fixedNoLong", ["다른 키를 고르거나 길게 누르기를 켜 주세요.", "Choose another key, or turn on long press."],
    "holdLost", ["{1}의 원래 단축키 대신 내용이 써집니다.", "Text replaces the shortcut on {1}."],
    "holdFixed", ["{1}의 원래 기능은 못 바꾸니 길게 눌러 주세요.", "{1} cannot change: use long press."],
    "holdFixedOff", ["{1}의 원래 기능은 바꾸지 못합니다.", "{1} cannot change."],
    "more", [" 외 {1}개", " and {1} more"],
    "dropped", ["전에 고른 키는 이제 누르고 있을 키로 쓸 수 없어 풀었습니다. 다시 골라 주세요.",
        "The key chosen before can no longer be the key to hold. Please choose again."],
    "noItemKey", ["이 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.", "This key cannot hold text. Choose another key."],
    "modItem", ["Ctrl, Shift, Alt, Windows 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.",
        "Ctrl, Shift, Alt and Windows keys cannot hold text. Choose another key."],
    "trigItem", ["누르고 있을 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.", "The key to hold cannot hold text. Choose another key."],
    "exists", ["{1}에는 이미 넣어 둔 내용이 있습니다. 저장하면 바뀝니다.", "{1} already has text. Saving will replace it."],
    "existsToo", ["이미 넣어 둔 내용은 저장하면 바뀝니다.", "Saving replaces the text it already has."],
    "repeatItem", ["{1} 키는 원래 길게 누르면 반복되는 키입니다. 내용을 넣으면 길게 누를 때 반복 대신 내용이 써집니다.",
        "{1} normally repeats while held. With text on it, a long press types the text instead."],
    "repeatToo", ["길게 누를 때도 반복 대신 내용이 써집니다.", "A long press also types it instead of repeating."],
    "needKey", ["넣을 키를 먼저 골라 주세요.", "Choose a key first."],
    "trigSave", ["누르고 있을 키에는 넣을 수 없습니다.", "The key to hold cannot hold text."],
    "unread", ["저장된 내용을 읽지 못했습니다. 내용을 다시 넣어 주세요.", "The saved text could not be read. Please enter it again."],
    "needText", ["써 넣을 내용을 넣어 주세요.", "Enter the text to type."],
    "saveFail", ["{1}에 저장하지 못했습니다.", "Could not save to {1}."],
    "saved", ["{1}에 저장했습니다.", "Saved to {1}."],
    "askDelete", ["{1}에 넣은 내용을 지울까요?", "Delete the text on {1}?"],
    "delFail", ["{1}에 넣은 내용을 지우지 못했습니다.", "Could not delete the text on {1}."],
    "deleted", ["{1}에 넣은 내용을 지웠습니다.", "Deleted the text on {1}."],
    "longCheck", ["넣어 둔 키만 길게 눌러서 쓰기", "Type by long-pressing a key that has text"],
    "longTime", ["길게 누르는 시간", "Long-press time"],
    "sec", ["{1}초", "{1} s"],
    "longOn", ["길게 누르기를 켰습니다.", "Long press is on."],
    "longOff", ["길게 누르기를 껐습니다.", "Long press is off."],
    "longSet", ["길게 누르는 시간을 {1}초로 바꿨습니다.", "Long-press time is now {1} s."],
    "exTitle", ["길게 누르기를 받지 않을 프로그램", "Programs where long press is off"],
    "exNote", ["전체 화면 프로그램과 Steam, Epic, Riot 게임은 넣지 않아도 길게 누르기를 받지 않습니다.",
        "Full-screen programs and Steam, Epic and Riot games are skipped without adding them."],
    "exAdd", ["추가", "Add"],
    "exRemove", ["빼기", "Remove"],
    "exNeed", ["켜져 있는 프로그램에서 고르거나 실행 파일 이름을 적어 주세요. 예: notepad.exe",
        "Pick a running program or type its file name, e.g. notepad.exe"],
    "exAdded", ["{1}에서는 길게 누르기를 받지 않습니다.", "Long press is now off in {1}."],
    "exRemoved", ["목록에서 뺐습니다: {1}", "Removed from the list: {1}"],
    "auto", ["윈도우를 켤 때 자동으로 켜기", "Start when Windows starts"],
    "autoOn", ["윈도우를 켤 때 자동으로 켜집니다.", "It will start when Windows starts."],
    "autoOff", ["윈도우를 켤 때 자동으로 켜지 않습니다.", "It will not start when Windows starts."],
    "autoWin", ["윈도우 설정에서 꺼 두었습니다. 설정 > 앱 > 시작 앱에서 Keystamp를 켜 주세요.",
        "It is turned off in Windows. Turn Keystamp on in Settings > Apps > Startup."],
    "autoPolicy", ["조직 정책으로 정해져 있어 여기서 바꿀 수 없습니다.", "Your organization's policy sets this. It cannot be changed here."],
    "autoFail", ["자동으로 켜기 설정을 바꾸지 못했습니다.", "Could not change the startup setting."],
    "noteAdmin", ["관리자 권한으로 켠 프로그램 안에서는 써지지 않습니다. 윈도우가 막기 때문입니다.",
        "It cannot type into programs that run as administrator. Windows blocks this."],
    "noteAccount", ["내용은 이 윈도우 계정에서만 풀리게 암호화해 저장합니다. PC를 바꾸거나 윈도우를 다시 설치하면 다시 넣어야 합니다.",
        "Your text is encrypted so that only this Windows account can read it. On a new PC, or after reinstalling Windows, enter it again."])
T(key, args*) => Format(Texts[key][Lang = "ko" ? 1 : 2], args*)

LongPress := Conf("LongPress", "1") != "0"    ; 넣어 둔 키만 길게 눌러서 쓰기를 켰는가
HoldMs := 350       ; 넣어 둔 키만 이만큼 누르고 있으면 내용을 쓴다
if IsInteger(Conf("HoldMs"))
    HoldMs := Min(Max(Integer(Conf("HoldMs")), 150), 2000)
Exclude := []       ; 길게 누르기를 받지 않을 프로그램 (실행 파일 이름)
for exe in StrSplit(Conf("Exclude"), "|")
    if Trim(exe) != ""
        Exclude.Push(Trim(exe))

Entry := 0          ; 설정 창
Api := 0            ; 설정 창이 만들어진 뒤 밖에서 부르는 함수들
Items := Map()      ; 내용을 넣어 둔 키. 키 위치 번호(SC019 등) → NewItem 이 만드는 것. 내용은 키마다 파일 하나(vk50sc019.dat)
Trigger := ""       ; 누르고 있을 키. 실제 키 번호 둘을 함께 적는다 (예: vk14sc03A)
TrigHot := ""       ; 그 키를 잡는 이름 (예: SC03A). 같은 키에 내용을 넣지 못하게 막을 때 쓴다
TrigVK := 0         ; 윈도우가 알려 준 키 번호. 같은 자리라도 자판 설정에 따라 다르다 (오른쪽 Ctrl 자리가 한자 키인 자판 등)
TrigSC := 0         ; 키 위치 번호
TrigKeys := []      ; 그 키의 누름과 뗌을 지켜보는 단축키 이름 둘
TrigMod := false    ; Ctrl, Shift, Alt, Windows 키처럼 원래 누른 채 쓰는 키인가
TrigName := ""      ; 그런 키일 때의 이름 (예: RWin)
TrigMask := false   ; 떼는 순간 시작 메뉴나 메뉴 줄이 열리는 키인가 (Windows, Alt)
TrigDown := false   ; 그 키를 지금 누르고 있는가
TrigAt := 0         ; 그 키를 누르기 시작한 때
TrigClock := 0      ; 그 키를 누르기 시작한 때를 더 잘게 잰 것 (ClockMs)
TrigAway := true    ; Ctrl 같은 고른 키를 마지막으로 누른 뒤에 뗐는가 (SawTrig 가 다시 누른 것과 반복 신호를 가린다)
TrigTaken := false  ; Caps Lock 같은 고른 키의 마지막 누름을 우리가 막았는가 (TrigLetUp)
TrigPassed := 0     ; Caps Lock 같은 고른 키를 지나가게 둔 뒤 아직 떼지 않았으면, 그 키의 신호를 마지막으로 받은 때
TrigAsked := false  ; 지나가게 둔 누름에서 뗌의 조건(TrigLetUp)까지 물어 올 차례인가
TrigSeen := 0       ; 그 키의 신호를 마지막으로 받은 때
TrigUsed := false   ; 누르고 있는 동안 내용을 썼는가
Lifted := false     ; 내용을 쓰는 동안 Ctrl 같은 고른 키를 우리가 잠깐 뗀 상태로 만들어 두었는가
Pressed := false    ; 다른 프로그램이 눌러 준 그 키를, 내용을 쓴 뒤 우리가 다시 누른 상태로 만들어 두었는가 (그 키의 뗌을 받을 때까지)
Marked := false     ; 고른 키를 DownR 로 되돌려서, AutoHotkey 가 그 키를 눌러 둔 키로 기억하고 있을 수 있는가
KeyDropped := false ; 저장돼 있던 누르고 있을 키를 이제 쓸 수 없어 풀었는가
Holding := Map()    ; 내용을 쓴 뒤 아직 떼지 않은 키 → 그 키의 신호를 마지막으로 받은 때
Pending := ""       ; 길게 누르는지 기다리는 중인 키. 길게 눌러 내용을 쓴 뒤에는 뗄 때까지 그대로 둔다
PendSeen := 0       ; 그 키의 신호를 마지막으로 받은 때
PendLong := false   ; 길게 누른 것으로 정해져 내용을 썼는가 (아직 떼지 않음)
PendUp := false     ; 그 키를 뗀 신호가 이미 왔는가 (KeyUp 이 아직 처리하지 않았더라도)
PendId := 0         ; 기다리기를 시작할 때마다 하나씩 올라가는 번호. 같은 키를 다시 눌러 새로 기다리는 것을 가려낸다
PendKey := ""       ; 기다리기를 시작할 때 그 키가 키보드로 직접 누른 것으로 보였으면 그 이름. 다른 프로그램이 보낸 키는 그렇게 보이지 않아 ""
PendWin := 0        ; 기다리기를 시작할 때 앞에 있던 창
Grab := 0           ; 기다리는 동안과 그 직후에 다른 키를 받아 두는 InputHook. 받아 두지 않을 때는 0
GrabStop := 0       ; 받아 두기를 끝내라고 한 때. 끝났다는 알림(GrabEnd)이 오지 않는 경우를 가려낸다
Picker := 0         ; 설정 창에서 키를 고르는 중이면, 그 고르기를 그만두게 하는 함수
Held := Map()       ; 받아 둔 것을 다시 보내며 우리가 눌러 둔 Ctrl, Shift 같은 키 (키보드로 직접 누르고 있던 것만)
Caught := Map()     ; 누름을 받아 둔(막은) 키 → true. 그런 키는 뗌도 우리가 다시 보낸다
Buf := []           ; 길게 누른 것인지 정해지기 전에 받아 둔 키 신호. 정해지면 순서대로 다시 보낸다
PacketNext := false ; 방금 받은 누름이 글자를 직접 보내는 신호(VK_PACKET)여서, 곧 이어 올 글자를 기다리는가
DownSC := ""        ; 방금 물어본 신호가 넣어 둔 키의 누름이고 가로채지 않았으면 그 키 (SawUp)
Passing := Map()    ; 가로채지 않고 통과시킨 뒤 아직 눌려 있는 키 → 그 키의 신호를 마지막으로 받은 때
LastChar := 0       ; 마지막으로 글자를 친 때
Paused := false     ; 잠시 꺼 두었는가
MenuKey := "SC15D"  ; 메뉴 키의 자리
MenuTaken := Map()  ; 메뉴 키 → 그 키의 마지막 누름을 우리가 막았는가 (MenuUp)
ModNames := Map(0xA0, "LShift", 0xA1, "RShift", 0xA2, "LControl", 0xA3, "RControl",
    0xA4, "LAlt", 0xA5, "RAlt", 0x5B, "LWin", 0x5C, "RWin")    ; 원래 누른 채 쓰는 키들
AltGrSeen := Map()  ; 자판 → 그 자판에 AltGr 이 있는가 (HasAltGr 이 한 번 알아본 것)

Typing := InputHook("V L0 I1")
Typing.KeyOpt("{All}", "N")
Typing.OnKeyDown := NoteDown
Typing.OnKeyUp := NoteUp
Typing.Start()
LoadItems()
lastKey := Conf("Key")
if lastKey != "" && !SetTrigger(lastKey, false) && lastKey ~= "i)^vk[0-9a-f]{1,2}sc[0-9a-f]{1,3}$"
    KeyDropped := true
KeepStartLink()

if FileExist(IconPath)
    TraySetIcon IconPath, , true       ; 트레이와 창에 쓰는 그림. 잠시 끄거나 키를 고르는 동안에도 바꾸지 않는다
A_IconTip := AppId
A_TrayMenu.Delete()
A_TrayMenu.Add T("traySet"), (*) => ShowEntry()
A_TrayMenu.Add T("trayPause"), TogglePause
A_TrayMenu.Add T("trayExit"), QuitApp
A_TrayMenu.Default := T("traySet")
A_TrayMenu.ClickCount := 1             ; 트레이 그림을 한 번만 눌러도 설정 창이 열린다
OnMessage 0x211, MenuOpens             ; 이 프로그램의 메뉴가 열리기 시작할 때 (WM_ENTERMENULOOP)

; 잠시 꺼 둔 상태는 켜져 있던 것의 자리를 이을 때만 되살린다. 끝낸 뒤 다시 켜거나 윈도우를 켤 때는 늘 켜진 상태로 시작한다.
; 자리를 이은 것이 제 상태를 적어 두었으면 그것을 따르고(Took), 아니면 설정 파일을 본다 (업데이트 뒤 다시 켜질 때와 0.1.2 까지의 것을 이을 때).
if Took = 2 || (Took = 0 && Resume && Conf("Paused") = "1") {
    TogglePause()
    Critical "Off"      ; TogglePause 가 켠 Critical 이 시작 스레드에 남으면, 그 뒤에 생기는 스레드가 모두 Critical 로 시작한다
} else if Conf("Paused") = "1"
    SetConf("Paused", "0")
ShowState()

if !Background      ; 직접 켰으면 설정 창을 연다. 이미 켜져 있을 때 다시 켜도 설정 창이 열린다
    ShowEntry()

; 트레이 메뉴의 끝내기. 잠시 꺼 둔 표시를 지우고 끝낸다 (끝낸 뒤 다시 켜면 늘 켜진 상태로 시작한다).
; 다른 Keystamp 가 자리를 이으려고 끌 때(CloseCopies)와 업데이트가 끌 때는 여기를 거치지 않으므로 표시가 남는다.
QuitApp(*) {
    if Paused
        SetConf("Paused", "0")
    ExitApp
}

; 잠시 끄기와 다시 켜기
TogglePause(*) {
    global Paused, TrigDown
    Critical
    if Pending != "" && !PendLong      ; 길게 누르는지 기다리던 키가 있으면 짧게 친 것으로 마무리한다
        Decide(false)
    EndHold()
    Paused := !Paused
    Suspend Paused
    SetConf("Paused", Paused ? "1" : "0")
    ShowState()
    TrigDown := false
    Holding.Clear()
    if Paused
        A_TrayMenu.Check(T("trayPause"))
    else
        A_TrayMenu.Uncheck(T("trayPause"))
    A_IconTip := Paused ? T("tipPaused", AppId) : AppId
    if Api
        Api["refresh"]()
}

; 자동으로 켜는 바로 가기가 가리켜야 할 곳: [대상, 인수]
StartTarget() => A_IsCompiled ? [A_ScriptFullPath, "/background"] : [A_AhkPath, '"' A_ScriptFullPath '" /background']

; 윈도우 쪽에서 꺼 두었는가 (첫 바이트가 홀수이면 꺼 둔 것)
StartDisabled() {
    if Custom || Packaged
        return false
    try return Integer("0x" SubStr(RegRead(StartApproved, AppId ".lnk"), 1, 2)) & 1
    return false
}

; 윈도우를 켤 때 자동으로 켜기를 켜거나 끈다. 실제로 된 상태(true/false)를 돌려준다.
SetAutoStart(on) {
    if Packaged {
        done := SetTask(on)
        SetConf("AutoStart", done ? "1" : "0")
        return done
    }
    try FileDelete StartLink
    if on {
        want := StartTarget()
        try FileCreateShortcut want[1], StartLink, A_ScriptDir, want[2], AppId, FileExist(IconPath) ? IconPath : ""
        if !Custom
            try RegDelete StartApproved, AppId ".lnk"    ; 윈도우 쪽에서 꺼 둔 표시가 있으면 지운다
    }
    done := !!FileExist(StartLink)
    SetConf("AutoStart", done ? "1" : "0")
    return done
}

; 설정 창의 체크 칸에 보여 줄 지금 상태: 윈도우를 켤 때 실제로 켜지는가
AutoStartOn() => Packaged ? TaskOn() : Conf("AutoStart") = "1" && !!FileExist(StartLink) && !StartDisabled()

; 처음 켰을 때는 자동으로 켜기를 켜 둔다. 켜 둔 뒤 프로그램을 옮겼으면 바로 가기를 새 위치로 고친다.
; 쓰는 사람이 바로 가기를 직접 지웠으면 끈 것으로 본다.
KeepStartLink() {
    if Packaged     ; Store 판은 꾸러미의 시작 작업이 맡는다. 설치하면 켜져 있다
        return
    state := Conf("AutoStart")
    if state = ""
        return SetAutoStart(true)
    if state != "1"
        return
    if !FileExist(StartLink) {
        SetConf("AutoStart", "0")
        return
    }
    want := StartTarget(), target := "", args := ""
    try FileGetShortcut StartLink, &target, , &args
    if target != want[1] || args != want[2] {
        off := StartDisabled()         ; 바로 가기만 새 위치로 고치고, 윈도우 쪽에서 꺼 둔 것은 그대로 둔다
        saved := ""
        if off
            try saved := RegRead(StartApproved, AppId ".lnk")
        SetAutoStart(true)
        if saved != ""
            try RegWrite saved, "REG_BINARY", StartApproved, AppId ".lnk"
    }
}

; ── Microsoft Store 판(MSIX 꾸러미)에서만 쓰는 것 ──
; 꾸러미 안에서는 시작프로그램 폴더가 꾸러미 전용 자리로 돌려져서 바로 가기를 두어도 윈도우가 보지 못한다.
; 그래서 자동 시작은 꾸러미에 적어 둔 시작 작업(KeystampStartup)으로 하고, 윈도우가 그 작업으로 켰을 때는 설정 창을 띄우지 않는다.
IsPackaged() {
    try return DllCall("GetCurrentPackageFullName", "UInt*", &len := 0, "Ptr", 0, "Int") != 15700    ; 15700 = 꾸러미가 아님
    return false
}

; WinRT 클래스의 정적 인터페이스를 얻는다
RtStatics(name, iid) {
    DllCall("ole32\IIDFromString", "WStr", iid, "Ptr", guid := Buffer(16), "HRESULT")
    DllCall("combase\WindowsCreateString", "WStr", name, "UInt", StrLen(name), "Ptr*", &str := 0, "HRESULT")
    try DllCall("combase\RoGetActivationFactory", "Ptr", str, "Ptr", guid, "Ptr*", &ptr := 0, "HRESULT")
    finally DllCall("combase\WindowsDeleteString", "Ptr", str)
    return ComValue(13, ptr)
}

; WinRT 의 비동기 작업이 끝나기를 기다렸다가 결과를 받는다 (kind 가 "Ptr" 이면 인터페이스, "Int" 이면 숫자)
RtWait(op, kind) {
    op := ComValue(13, op)
    info := ComObjQuery(op, "{00000036-0000-0000-C000-000000000046}")    ; IAsyncInfo
    status := 0
    loop 300 {
        ComCall(7, info, "Int*", &status)       ; 0 = 아직, 1 = 끝남
        if status
            break
        Sleep 10
    }
    if status != 1
        throw Error("WinRT")
    ComCall(8, op, kind "*", &result := 0)
    return kind = "Ptr" ? ComValue(13, result) : result
}

; 윈도우가 시작 작업으로 켠 것인가 (시작 메뉴에서 직접 켠 것이 아닌가)
StartedByWindows() {
    try {
        app := RtStatics("Windows.ApplicationModel.AppInstance", "{9D11E77F-9EA6-47AF-A6EC-46784C5BA254}")
        ComCall(7, app, "Ptr*", &ptr := 0)      ; GetActivatedEventArgs
        if !ptr
            return false
        args := ComValue(13, ptr)
        ComCall(6, args, "Int*", &kind := 0)    ; Kind
        return kind = 1020                      ; ActivationKind.StartupTask
    }
    return false
}

; 꾸러미의 시작 작업
StartTask() {
    static id := "KeystampStartup"
    tasks := RtStatics("Windows.ApplicationModel.StartupTask", "{EE5B60BD-A148-41A7-B26E-E8B88A1E62F8}")
    DllCall("combase\WindowsCreateString", "WStr", id, "UInt", StrLen(id), "Ptr*", &str := 0, "HRESULT")
    try ComCall(7, tasks, "Ptr", str, "Ptr*", &op := 0)     ; GetAsync
    finally DllCall("combase\WindowsDeleteString", "Ptr", str)
    return RtWait(op, "Ptr")
}

; 시작 작업의 상태 (0 = 꺼짐, 1 = 윈도우 설정에서 끔, 2 = 켜짐, 3 = 조직 정책으로 꺼짐, 4 = 조직 정책으로 켜짐). 알 수 없으면 -1
TaskState() {
    try {
        ComCall(8, StartTask(), "Int*", &state := 0)
        return state
    }
    return -1
}

; 시작 작업이 켜져 있는가
TaskOn() => (state := TaskState()) = 2 || state = 4

; 시작 작업을 켜거나 끈다. 실제로 된 상태(true/false)를 돌려준다.
; 윈도우 설정의 '시작 앱'에서 꺼 둔 것은 프로그램이 다시 켤 수 없다. 그때는 false 가 돌아온다.
SetTask(on) {
    try {
        task := StartTask()
        if on {
            ComCall(6, task, "Ptr*", &op := 0)      ; RequestEnableAsync
            RtWait(op, "Int")
        } else
            ComCall(7, task)                        ; Disable
    }
    return TaskOn()
}

; 키 이름. 자주 쓰는 키는 화면 언어로, 나머지는 윈도우가 알려 주는 이름으로 적는다.
KeyName(vk, sc) {
    static ko := Map(0x5B, "왼쪽 Windows 키", 0x5C, "오른쪽 Windows 키", 0xA0, "왼쪽 Shift", 0xA1, "오른쪽 Shift",
        0xA2, "왼쪽 Ctrl", 0xA3, "오른쪽 Ctrl", 0xA4, "왼쪽 Alt", 0xA5, "오른쪽 Alt", 0x14, "Caps Lock",
        0x15, "한/영", 0x19, "한자", 0x5D, "메뉴 키", 0x20, "스페이스", 0x09, "Tab", 0x0D, "Enter", 0x08, "Backspace")
    static en := Map(0x5B, "Left Windows", 0x5C, "Right Windows", 0xA0, "Left Shift", 0xA1, "Right Shift",
        0xA2, "Left Ctrl", 0xA3, "Right Ctrl", 0xA4, "Left Alt", 0xA5, "Right Alt", 0x14, "Caps Lock",
        0x15, "Han/Eng", 0x19, "Hanja", 0x5D, "Menu key", 0x20, "Space", 0x09, "Tab", 0x0D, "Enter", 0x08, "Backspace")
    names := Lang = "ko" ? ko : en
    if names.Has(vk)
        return names[vk]
    id := Format("vk{:02X}sc{:03X}", vk, sc)
    name := GetKeyName(id)
    if name = ""
        return id
    return StrLen(name) = 1 ? StrUpper(name) : RegExReplace(name, "^Numpad", Lang = "ko" ? "숫자판 " : "Numpad ")
}

; 글자, 숫자, 기호, 스페이스처럼 글을 치는 키인가 (숫자판 포함). 이런 키는 누르고 있을 키로 쓰지 못한다.
TypesText(vk, sc) => vk = 0x20 || (vk >= 0x30 && vk <= 0x39) || (vk >= 0x41 && vk <= 0x5A) || (vk >= 0x60 && vk <= 0x6F)
    || (vk >= 0xBA && vk <= 0xC2) || (vk >= 0xDB && vk <= 0xDF) || vk = 0xE2 || (sc >= 0x47 && sc <= 0x53) || sc = 0x37

IsModifier(vk) => (vk >= 0x10 && vk <= 0x12) || (vk >= 0xA0 && vk <= 0xA5) || vk = 0x5B || vk = 0x5C

; Backspace, Tab, Enter, 스페이스, Delete, 이동 키, 소리 크기 키처럼 원래 길게 눌러 반복해 쓰는 키인가
Repeats(vk) => vk = 0x08 || vk = 0x09 || vk = 0x0D || vk = 0x20 || vk = 0x2E || (vk >= 0x21 && vk <= 0x28) || vk = 0xAE || vk = 0xAF

; 내용을 넣어 둔(또는 넣으려는) 키 하나
NewItem(vk, sc, name := "") => {id: Format("vk{:02X}sc{:03X}", vk, sc), sc: Format("SC{:03X}", sc), vk: vk, scn: sc,
    key: KeyName(vk, sc), name: name}

; 저장해 둔 키들을 읽어 지켜보기 시작한다
; 같은 자리의 파일이 둘이면 (키 번호가 바뀌어 다시 저장했는데 옛 파일을 지우지 못했을 때) 나중에 저장한 것을 쓴다.
; 옛 파일은 여기서 지우지 않는다. 그 키를 다시 저장하거나 지울 때 치운다 (DropFiles)
LoadItems() {
    newest := Map()
    loop files DataDir "\*.dat" {
        if !RegExMatch(A_LoopFileName, "i)^vk([0-9a-f]{2})sc([0-9a-f]{3})\.dat$", &m)
            continue
        item := NewItem(Integer("0x" m[1]), Integer("0x" m[2]))
        if !item.scn || newest.Get(item.sc, 0) >= A_LoopFileTimeModified
            continue
        newest[item.sc] := A_LoopFileTimeModified
        data := LoadData(item.id)
        item.name := data ? data.name : ""
        Items[item.sc] := item
        Watch(item.sc)
    }
}

; 키 하나를 지켜보기 시작하거나(on) 그만둔다.
; 누름에는 두 조건을 걸며, 먼저 만든 쪽(고른 키+이 키)이 앞선다.
; 뗌은 조건 없이 늘 지켜본다. 누름을 가로챈 뒤에 뗌을 지켜보기 시작하면, 그 사이에 뗀 신호를 놓친다.
; 뗌 쪽은 ~ 를 붙여 그 키의 평소 기능을 막지 않는다. ~ 를 빼면 안 된다: ~ 없는 뗌 단축키가 받아지는 동안에는
; AutoHotkey 가 우리가 가로채지 않은 누름까지 막아서, 그 키를 평소처럼 칠 수 없다.
; 메뉴 키만은 누름을 막았을 때 뗌도 막아야 해서, 그때만 받아지는 ~ 없는 쪽(MenuUp)을 앞에 하나 더 둔다.
; 조건은 보통 키의 것과 메뉴 키의 것을 모든 키에 늘 같은 순서로 만들어 두고, 지금 맞는 쪽만 켠다.
; AutoHotkey 는 만든 순서대로 물어보고 꺼 둔 것은 건너뛴다. 그래서 같은 자리가 보통 키였다가 메뉴 키가 되어도
; (다른 프로그램이 그 키를 메뉴 키로 바꿔 보내기 시작한 뒤 다시 저장했을 때) MenuUp 이 SawUp 보다 먼저 물어진다.
; 부를 함수와 켬/끔을 매번 함께 준다. 이 키가 전에 누르고 있을 키였으면 같은 이름의 단축키가 꺼진 채 남아 있고
; 부를 함수도 그때 것이어서, 하나라도 빼면 뗀 신호를 받지 못한다.
Watch(sc, on := true) {
    asMenu := on && IsMenuKey(sc), asPlain := on && !asMenu
    HotIf Ready
    Hotkey "*" sc, OnCombo.Bind(sc), (asPlain ? "On" : "Off") " T2"  ; T2: 써 넣는 중에 같은 키를 한 번 더 누른 것도 받는다 (Restore 가 줄에 선 알림을 처리할 때)
    HotIf CanHold
    Hotkey "*" sc, OnLetter.Bind(sc), asPlain ? "On" : "Off"
    HotIf MenuReady
    Hotkey "*" sc, OnCombo.Bind(sc), (asMenu ? "On" : "Off") " T2"
    HotIf MenuCanHold
    Hotkey "*" sc, OnLetter.Bind(sc), asMenu ? "On" : "Off"
    HotIf MenuUp
    Hotkey "*" sc " up", KeyUp.Bind(sc), asMenu ? "On" : "Off"
    HotIf SawUp
    Hotkey "~*" sc " up", KeyUp.Bind(sc), on ? "On" : "Off"
    HotIf
    if !asMenu && MenuTaken.Has(sc)
        MenuTaken.Delete(sc)
}

; 이 키를 누르고 있을 키로 쓸 수 없는 까닭. 쓸 수 있으면 빈 글.
TriggerProblem(vk, sc) {
    if TypesText(vk, sc)
        return T("textKey")
    if Items.Has(Format("SC{:03X}", sc))
        return T("usedKey")
    return ""
}

; 누르고 있을 키를 정한다. 쓸 수 없는 값이면 아무것도 바꾸지 않고 false 를 돌려준다.
SetTrigger(spec, save := true) {
    global Trigger, TrigHot, TrigVK, TrigSC, TrigKeys, TrigMod, TrigName, TrigMask, TrigDown, TrigTaken, TrigAway, TrigPassed, TrigAsked, KeyDropped, Pressed, Marked
    if !RegExMatch(spec, "i)^vk([0-9a-f]{1,2})sc([0-9a-f]{1,3})$", &m)
        return false
    vk := Integer("0x" m[1]), sc := Integer("0x" m[2])
    if TriggerProblem(vk, sc) != ""
        return false
    hot := sc ? Format("SC{:03X}", sc) : Format("vk{:02X}", vk)
    if TrigKeys.Length
        WatchTrigger("Off")
    Trigger := Format("vk{:02X}sc{:03X}", vk, sc), TrigHot := hot, TrigVK := vk, TrigSC := sc, TrigDown := false
    Pressed := false, Marked := false
    TrigMod := ModNames.Has(vk), TrigName := TrigMod ? ModNames[vk] : ""
    TrigMask := vk = 0x5B || vk = 0x5C || vk = 0xA4 || vk = 0xA5
    ; Ctrl 같은 키는 원래 기능을 살려 둔 채(~) 누름과 뗌만 지켜본다. 그 밖의 키는 직접 잡아 둔다.
    key := TrigMod ? "~*" TrigName : "*" hot
    TrigKeys := [key, key " up"]
    TrigTaken := false, TrigAway := true, TrigPassed := 0, TrigAsked := false
    WatchTrigger("On")
    KeyDropped := false
    if save
        SetConf("Key", Trigger)
    return true
}

; 고른 키의 누름과 뗌을 지켜보기 시작하거나("On") 그만둔다("Off"). 조건은 켤 때와 끌 때 같은 것을 걸어야 같은 단축키를 가리킨다.
WatchTrigger(how) {
    HotIf TrigMod ? SawTrig : TrigTake
    Hotkey TrigKeys[1], TriggerDown, how
    HotIf TrigMod ? SawTrigUp : TrigLetUp
    Hotkey TrigKeys[2], TriggerUp, how
    HotIf
}

; Ctrl 같은 고른 키의 누름을 받을 때마다 불린다 (누름 단축키의 조건 자리). 늘 받되, 새로 누른 것이면 그 시각을 적는다.
; TriggerDown 은 줄을 서서 불리므로 거기서 재면, 내용을 써 넣는 중이거나 이 프로그램이 바쁠 때 시각이 틀린다.
; 윈도우는 여기를 지난 뒤에 그 키를 누른 것으로 고치므로, 이미 눌린 것으로 되어 있으면 누르고 있어서 오는 반복 신호이다.
SawTrig(*) {
    global TrigClock, TrigAway
    if TrigAway || !(DllCall("GetAsyncKeyState", "Int", TrigVK, "Short") & 0x8000 || TrigCaught())
        TrigClock := ClockMs(), TrigAway := false
    return true
}

; 그 키의 뗌을 받을 때마다 불린다. 받아 둔 뗌은 줄을 서서 처리되므로, 뗐다는 것을 여기서 먼저 적는다.
SawTrigUp(*) {
    global TrigAway := true
    return true
}

; Caps Lock 같은 고른 키의 누름을 가로챌 때. Tab 을 골랐을 때의 Alt+Tab, F4 를 골랐을 때의 Alt+F4 같은 단축키는 지나가게 둔다.
; 가로채면 그 키를 뗄 때 다시 보내게 되는데, 단추나 다른 프로그램이 한꺼번에 보낸 단축키라면 그때는 Alt 를 이미 뗀 뒤이다.
TrigTake(*) {
    global TrigTaken, TrigAsked
    if TrigTaken && TrigDown && A_TickCount - TrigSeen < GoneMs
        return true                    ; 막아 둔 채 누르고 있어서 오는 반복 신호
    TrigAsked := false
    ; 지나가게 둔 채 누르고 있어서 오는 반복 신호. 함께 누른 Alt 를 먼저 떼어도 뗄 때까지 그대로 둔다.
    ; 이 키를 우리 다음에 다른 프로그램이 막으면 윈도우는 눌린 것을 모르므로, 우리가 적어 둔 것(TrigPassed)도 본다
    if (TrigPassed && A_TickCount - TrigPassed < RepeatMs) || DllCall("GetAsyncKeyState", "Int", TrigVK, "Short") & 0x8000
        return TrigPass()
    for vk, name in ModNames
        ; 잠금 키와 한/영 키는 글을 치며 누르던 Shift 가 덜 떼어진 채 누르기 쉽고 Shift 와 함께 쓰는 단축키도 드물다. Shift 만으로는 놓치지 않는다
        if ModDown(vk, name) && !((vk = 0xA0 || vk = 0xA1) && LockKey(TrigVK))
            return TrigPass()
    return TrigTaken := true
}

TrigPass() {
    global TrigPassed, TrigAsked, TrigTaken
    TrigPassed := A_TickCount, TrigAsked := true
    return TrigTaken := false
}

; 그 뗌을 가로챌 때: 누름을 막았을 때만. 누름을 지나가게 뒀으면 뗌도 지나가야 그 키가 눌린 채로 남지 않는다.
TrigLetUp(*) {
    global TrigTaken, TrigDown, TrigPassed, TrigAsked
    if TrigAsked {                     ; 가로채지 않은 누름에서는 AutoHotkey 가 뗌의 조건까지 물어 온다. 뗀 것이 아니다
        TrigAsked := false
        return false
    }
    TrigPassed := 0
    taken := TrigTaken, TrigTaken := false
    if taken && InMenu()
        TrigDown := false              ; 메뉴가 열려 있는 동안에는 TriggerUp 이 불리지 않는다
    return taken
}

; Caps Lock, 한/영, 한자, Num Lock, Scroll Lock
LockKey(vk) => vk = 0x14 || vk = 0x15 || vk = 0x19 || vk = 0x90 || vk = 0x91

KeyLabel() => KeyName(TrigVK, TrigSC)

; 고른 키와 이 키(vk)를 함께 누르면 원래 하는 일의 이름. 없으면 빈 글.
; 이름은 마이크로소프트의 단축키 목록(support.microsoft.com 의 Keyboard shortcuts in Windows)을 따른다. 그 기능이 있는 PC에서만 되는 것
; (Windows+J 의 리콜, Windows+Y 의 혼합 현실)과 돋보기가 켜져 있을 때만 되는 것은 넣지 않는다.
UsualJob(vk) {
    static new := VerCompare(A_OSVersion, "10.0.22000") >= 0     ; 윈도우 11
    static win := Map("A", new ? ["빠른 설정", "Quick settings"] : ["알림 센터", "Action center"], "B", ["알림 영역 선택", "Notification area"],
        "C", new ? ["Copilot", "Copilot"] : ["Cortana", "Cortana"], "D", ["바탕 화면 보기", "Show desktop"], "E", ["파일 탐색기", "File Explorer"],
        "F", ["피드백 허브", "Feedback Hub"], "G", ["게임 바", "Game Bar"], "H", ["음성 받아쓰기", "Voice typing"], "I", ["설정", "Settings"],
        "K", new ? ["캐스트", "Cast"] : ["연결", "Connect"], "L", ["화면 잠금", "Lock"], "M", ["모든 창 최소화", "Minimize all windows"],
        "N", new ? ["알림 센터", "Notification center"] : 0, "O", ["화면 방향 잠금", "Lock orientation"], "P", ["화면 표시 모드", "Project"],
        "Q", ["검색", "Search"], "R", ["실행", "Run"], "S", ["검색", "Search"], "T", ["작업 표시줄 앱 선택", "Taskbar apps"],
        "U", ["접근성 설정", "Accessibility settings"], "V", ["클립보드 기록", "Clipboard history"],
        "W", new ? ["위젯", "Widgets"] : ["Windows Ink 작업 영역", "Windows Ink Workspace"], "X", ["빠른 링크 메뉴", "Quick Link menu"],
        "Z", new ? ["스냅 레이아웃", "Snap layouts"] : 0, 0x09, ["작업 보기", "Task view"], 0x20, ["입력 언어 전환", "Switch input language"],
        0x25, ["창을 왼쪽에 맞추기", "Snap window left"], 0x26, ["창 최대화", "Maximize window"], 0x27, ["창을 오른쪽에 맞추기", "Snap window right"],
        0x28, ["창 최소화", "Minimize window"], 0x24, ["다른 창 최소화", "Minimize other windows"], 0x2C, ["화면 캡처 저장", "Save a screenshot"],
        0x13, ["시스템 정보", "System information"], 0xBC, ["바탕 화면 미리 보기", "Peek at desktop"], 0xBE, ["이모지 패널", "Emoji panel"],
        0xBA, ["이모지 패널", "Emoji panel"], 0xBB, ["돋보기", "Magnifier"], 0x6B, ["돋보기", "Magnifier"])
    static ctrl := Map("A", ["모두 선택", "Select all"], "C", ["복사", "Copy"], "F", ["찾기", "Find"], "N", ["새 창", "New window"], "O", ["열기", "Open"],
        "P", ["인쇄", "Print"], "R", ["새로 고침", "Refresh"], "S", ["저장", "Save"], "T", ["새 탭", "New tab"], "V", ["붙여넣기", "Paste"],
        "W", ["탭 닫기", "Close tab"], "X", ["잘라내기", "Cut"], "Y", ["다시 실행", "Redo"], "Z", ["실행 취소", "Undo"], 0x09, ["다음 탭", "Next tab"],
        "B", ["굵게", "Bold"], "I", ["기울임꼴", "Italic"], "U", ["밑줄", "Underline"], 0x73, ["탭 닫기", "Close tab"], 0xBB, ["확대", "Zoom in"], 0xBD, ["축소", "Zoom out"],
        0x25, ["단어 단위로 이동", "Move by word"], 0x27, ["단어 단위로 이동", "Move by word"], 0x26, ["문단 단위로 이동", "Move by paragraph"], 0x28, ["문단 단위로 이동", "Move by paragraph"],
        0x24, ["맨 처음으로 이동", "Go to the start"], 0x23, ["맨 끝으로 이동", "Go to the end"], 0x08, ["단어 지우기", "Delete a word"], 0x2E, ["단어 지우기", "Delete a word"])
    static alt := Map(0x09, ["창 전환", "Switch windows"], 0x73, ["창 닫기", "Close window"], 0x20, ["창 메뉴", "Window menu"], 0x0D, ["속성", "Properties"],
        0x25, ["뒤로", "Back"], 0x27, ["앞으로", "Forward"])        ; Alt+Print Screen 은 넣지 않는다. Alt 를 누르고 있으면 그 키가 다른 위치 번호로 와서 원래대로 된다
    static pick := ["글자 선택", "Select text"]
    static shift := Map(0x09, ["이전 칸으로 이동", "Previous field"], 0x0D, ["줄 바꿈", "Line break"], 0x79, ["바로 가기 메뉴", "Context menu"], 0x2E, ["완전히 삭제", "Delete permanently"],
        0x25, pick, 0x26, pick, 0x27, pick, 0x28, pick, 0x24, pick, 0x23, pick, 0x21, pick, 0x22, pick)
    letter := vk >= 0x41 && vk <= 0x5A, digit := vk >= 0x30 && vk <= 0x39
    key := letter ? Chr(vk) : vk, job := 0
    switch TrigVK {
        case 0x5B, 0x5C: job := digit ? ["작업 표시줄 앱 열기", "Open a taskbar app"] : win.Get(key, 0)
        case 0xA2, 0xA3: job := ctrl.Get(key, 0)
        case 0xA5: job := HasAltGr() ? AltGrJob(vk) : alt.Get(key, 0)
        case 0xA4: job := alt.Get(key, 0)
        case 0xA0, 0xA1: job := letter ? ["대문자", "Capital letter"] : digit || (vk >= 0xBA && vk <= 0xDF) || vk = 0xE2 ? ["기호", "Symbol"] : shift.Get(key, 0)
    }
    return job ? job[Lang = "ko" ? 1 : 2] : ""
}

; 지금 자판에서 AltGr 과 이 키로 치는 글자. 없으면 0
AltGrJob(vk) {
    layout := ActiveLayout()
    loop 0x161 {
        ch := A_Index = 1 ? 0x20AC : 0x1E + A_Index     ; HasAltGr 이 보는 글자들
        key := DllCall("VkKeyScanExW", "UShort", ch, "Ptr", layout, "Short")
        if key != -1 && (key & 0xFF) = vk && (key >> 8) = 6     ; Shift 까지 눌러야 하는 대문자는 빼고
            return ["글자 " Chr(ch), "character " Chr(ch)]
    }
    return 0
}

; 그 일을 우리가 바꾸지 못하는가. Windows+L(화면 잠금)은 윈도우가 먼저 가져가고, Windows+G(게임 바)는 우리가 키를 막아도 게임 바가 열린다.
; 게임 바가 입력을 가져가면 내용이 써지지 않는다 (12-30 에 확인). 게임 바가 없는 PC 에서는 써지므로 가로채는 것은 그대로 둔다.
JobStays(vk) => (TrigVK = 0x5B || TrigVK = 0x5C) && (vk = 0x4C || vk = 0x47)

; 고른 키와 겹치는 것을 알리는 글. 겹치지 않으면 빈 글. saved: 이미 넣어 둔 키인가
ClashText(item, saved) {
    if (job := UsualJob(item.vk)) = ""
        return ""
    if JobStays(item.vk)
        return T("fixed", KeyLabel(), item.key, job) " " (LongPress ? T("fixedLong", item.key) : T("fixedNoLong"))
    return T(saved ? "lost" : "willLose", KeyLabel(), item.key, job)
}

; 넣어 둔 키 가운데 누르고 있을 키와 겹치는 것들을 알리는 글. 없으면 빈 글. 두 줄에 들어가게 짧게 적는다.
HoldClash() {
    lost := [], stays := []
    for sc, item in Items
        if UsualJob(item.vk) != ""
            (JobStays(item.vk) ? stays : lost).Push(item.key)
    return Trim((lost.Length ? T("holdLost", KeyList(lost, stays.Length > 1 ? 8 : stays.Length ? 11 : 22)) : "") " " HoldStays(stays))
}

HoldStays(stays) => stays.Length ? T(LongPress ? "holdFixed" : "holdFixedOff", KeyList(stays, 14)) : ""

; 키 이름을 wide 글자까지 적고 나머지는 수만 적는다. 하나는 길어도 적는다.
KeyList(keys, wide) {
    text := "", n := 0
    for key in keys {
        if n && StrLen(text ", " key) > wide
            break
        text .= (n ? ", " : "") key, n++
    }
    return text (keys.Length > n ? T("more", keys.Length - n) : "")
}

; 설정 창에 보여 주는 쓰는 방법 한 줄
Hint() {
    if Paused
        return T("paused")
    if Trigger = ""
        return T(LongPress ? "hintLong" : "hintNone")
    return T(LongPress ? "hintBoth" : "hintCombo", KeyLabel())
}

; 고른 키의 누름과 뗌. Ctrl 같은 키가 아니면 누르고 있는 동안 그 키의 원래 기능이 나가지 않는다.
TriggerDown(*) {
    global TrigDown, TrigAt, TrigSeen, TrigUsed, Pressed
    ; 길게 누르는지 기다리던 키가 있으면 먼저 누른 그 키부터 짧게 친 것으로 보낸다. Ctrl 같은 키가 아닌 고른 키는
    ; 우리가 직접 잡아 두어서 받아 두는 쪽(Grab)에 보이지 않으므로, 여기서 챙기지 않으면 순서가 뒤바뀐다.
    if !TrigMod && Pending != "" && !PendLong {
        Critical
        Decide(false)
    }
    fresh := !TrigDown || A_TickCount - TrigSeen > StaleMs
    TrigSeen := A_TickCount
    if fresh
        TrigDown := true, TrigAt := A_TickCount, TrigUsed := false, Pressed := false
}

TriggerUp(*) {
    global TrigDown, Pressed
    if Pressed || Marked {
        Pressed := false
        SetTimer Unstick, -60          ; 윈도우가 아는 키 상태는 뗀 직후에 아직 바뀌지 않았을 수 있다. 조금 뒤에 본다
    }
    if !TrigDown
        return
    TrigDown := false
    if !TrigMod && !TrigUsed && A_TickCount - TrigAt < TapMs
        Send "{Blind}{" Trigger "}"    ; 짧게 눌렀다 뗀 것 → 그 키의 원래 기능
}

TriggerHeld() {
    global TrigDown, TrigSeen
    if !TrigDown
        return false
    if A_TickCount - TrigSeen > StaleMs {
        ; 신호가 오래 없었다. Ctrl 같은 키는 다른 키를 눌렀다 떼면 반복 신호가 끊기므로, 실제로 누르고 있는지 본다.
        ; 키보드에서 받은 상태와 윈도우가 아는 상태가 둘 다 '눌림'일 때만 누르는 중으로 본다. 그 밖에는 뗀 신호를 놓친 것으로 본다.
        if TrigMod && GetKeyState(TrigName, "P") && (GetKeyState(TrigName) || TrigCaught())
            TrigSeen := A_TickCount
        else
            TrigDown := false
    }
    if !TrigDown
        return false
    ; Ctrl 같은 키는 윈도우가 아는 상태도 본다. 관리자 창이나 잠금 화면에서 떼면 뗀 신호가 오지 않는데, 윈도우는 뗀 것으로 안다.
    ; 그때 넣어 둔 키만 눌러도 내용이 써지는 일을 막는다. 방금(GraceMs 안에) 누른 것은 윈도우에 아직 반영되지 않았을 수 있어 그대로 믿고,
    ; 내용을 쓰느라 우리가 잠깐 떼어 둔 동안도 빼고 본다. 다른 프로그램이 잠깐 떼어 둔 것일 수도 있으므로 누름 표시는 지우지 않는다.
    ; 길게 누르는지 기다리는 동안 받아 둔(막아 둔) 것이면 윈도우가 아직 모르는 것이 맞다.
    if TrigMod && !Lifted && A_TickCount - TrigSeen > GraceMs && !GetKeyState(TrigName) && !TrigCaught()
        return false
    ; AltGr 을 누르면 윈도우가 왼쪽 Ctrl 누름을 끼워 넣는다. 그것은 왼쪽 Ctrl 을 누르고 있는 것이 아니다.
    if TrigVK = 0xA2 && GetKeyState("RAlt", "P") && HasAltGr()
        return false
    return true
}

; Ctrl 같은 고른 키의 누름을 받아 두었는가 (아직 다시 보내지 않았거나, 다시 보낸 뒤 떼지 않았다)
TrigCaught() {
    for key in Caught
        if InStr(key, TrigVK "|") = 1
            return true
    return false
}

; 지금 앞에 있는 창이 쓰는 자판. 알 수 없으면(콘솔 창 등) 이 프로그램의 자판
ActiveLayout() {
    layout := 0
    try {
        thread := DllCall("GetWindowThreadProcessId", "Ptr", WinExist("A"), "Ptr", 0, "UInt")
        layout := DllCall("GetKeyboardLayout", "UInt", thread, "Ptr")
    }
    return layout || DllCall("GetKeyboardLayout", "UInt", 0, "Ptr")
}

; 지금 앞에 있는 창의 자판에 AltGr 이 있는가 (독일어, 프랑스어, 미국 국제 자판 등).
; Ctrl+Alt 로만 칠 수 있는 글자가 하나라도 있으면 AltGr 이 있는 자판이다. 자판마다 한 번만 알아본다 (AltGrSeen).
HasAltGr() {
    layout := ActiveLayout()
    if AltGrSeen.Has(layout)
        return AltGrSeen[layout]
    found := false
    try loop 0x161 {
        ch := A_Index = 1 ? 0x20AC : 0x1E + A_Index     ; 유로 기호, 그리고 0x20 부터 0x17F 까지
        key := DllCall("VkKeyScanExW", "UShort", ch, "Ptr", layout, "Short")
        if key != -1 && ((key >> 8) & 6) = 6 {
            found := true
            break
        }
    }
    return AltGrSeen[layout] := found
}

; 내용을 넣어 둔 키를 가로챌 때: 고른 키를 누르고 있거나, 내용을 쓴 그 키를 아직 떼지 않았을 때
; 누름이 올 때마다 가장 먼저 불린다. 가로채지 않은 누름에서는 뗌의 조건(SawUp)까지 물어 오므로, 누름이었다는 것을 적어 둔다 (DownSC).
Ready(name) {
    global DownSC
    sc := SubStr(name, 2), take := WithTrigger(sc)
    DownSC := take ? "" : sc
    return take
}

WithTrigger(sc) {
    if Holding.Has(sc) {
        Holding[sc] := A_TickCount     ; 누르고 있는 동안 오는 반복 신호. 계속 막아 둔다
        return true
    }
    if InMenu() || !TriggerHeld()
        return false
    if sc = Pending && !PendUp
        return false                   ; 기다리는 키의 반복 신호는 길게 누르기 쪽에 둔다. 뗐다가 다시 누른 것은 새 누름이다
    if Repeating(sc)
        return false                   ; 단축키로 지나가게 둔 키를 계속 누르고 있을 때. 함께 누른 Shift 를 먼저 떼어도 내용을 쓰지 않는다
    return !OtherShortcut(sc)
}

; 통과시킨 뒤 아직 떼지 않은 키인가. 그런 키의 신호는 누르고 있어서 오는 반복 신호이다.
Repeating(sc) => Passing.Has(sc) && A_TickCount - Passing[sc] < GoneMs

; 고른 키와 넣어 둔 키가 함께 눌렸지만, 쓰는 사람이 그 둘만 누른 것이 아니라 다른 단축키인가. 그러면 가로채지 않는다.
;  - 고른 키 말고 Ctrl, Shift, Alt, Windows 키가 더 눌려 있다. 왼쪽 Windows 키를 골랐을 때의 Windows+Shift+S(화면 캡처) 등.
;  - 두 키가 손으로 누를 수 없을 만큼 붙어서 왔다 (고른 키의 시각은 SawTrig 가 잰다). 키보드의 캡처, 검색, 바탕 화면 단추나 마우스 단추, 다른 프로그램은
;    Windows+S 나 Ctrl+C 같은 단축키를 한꺼번에 보낸다. 원격 조작 프로그램이 전해 주는 사람의 누름에는 틈이 있어서 전처럼 써진다.
; Caps Lock 처럼 원래 누른 채 쓰지 않는 키를 골랐으면 여기서 볼 것이 없다. 그 키가 든 단축키는 TrigTake 가 가려낸다.
OtherShortcut(sc) {
    if !TrigMod
        return false
    for vk, name in ModNames {
        if vk = TrigVK || !ModDown(vk, name, sc)
            continue
        if vk = 0xA2 && TrigVK = 0xA5 && HasAltGr()
            continue                   ; AltGr 을 누르면 윈도우가 끼워 넣는 왼쪽 Ctrl. 쓰는 사람이 누른 것이 아니다
        return true
    }
    sent := !GetKeyState(TrigName, "P") && PhysName(sc) = ""     ; 두 키 모두 키보드가 아니라 다른 프로그램이 보냈다
    return ClockMs() - TrigClock < (sent ? BurstMs : BurstKeyMs)
}

; 윈도우가 이 키를 눌린 것으로 아는가. 잇달아 온 신호에서는 GetKeyState 가 아직 옛 상태일 수 있어, 윈도우가 신호마다 바로 고치는 상태도 함께 본다.
KeyDown(vk, name) => GetKeyState(name) || DllCall("GetAsyncKeyState", "Int", vk, "Short") & 0x8000

; Ctrl, Shift, Alt, Windows 키 하나(vk, name)가 지금 눌려 있는가. sc 는 지금 누른 넣어 둔 키 (없으면 "").
ModDown(vk, name, sc := "") {
    if KeyDown(vk, name)
        return true
    for key in Caught                  ; 길게 누르는지 기다리는 동안 받아 둔(막아 둔) 누름은 윈도우가 모른다
        if InStr(key, vk "|") = 1
            return true
    ; NumLock 이 켜져 있을 때 Shift 를 누른 채 숫자판을 누르면, 윈도우가 그동안 Shift 를 뗀 것으로 해 둔다. 그때는 키보드에서 받은 상태를 본다
    return (vk = 0xA0 || vk = 0xA1) && sc ~= "i)^SC0(4[7-9BCDF]|5[0-3])$" && GetKeyState(name, "P")
}

; 잘게 잰 지금 시각 (밀리초). A_TickCount 는 15밀리초쯤씩 건너뛴다.
ClockMs() {
    static freq := 0
    if !freq
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    DllCall("QueryPerformanceCounter", "Int64*", &count := 0)
    return count * 1000 / freq
}

; 이 프로그램의 메뉴가 열린다. 메뉴가 열려 있는 동안에는 AutoHotkey 가 키 알림과 타이머를 처리하지 않는다.
; 길게 누르는지 기다리던 키는 쓰지도 보내지도 않고 뗄 때까지 막아만 둔다 (보내면 메뉴의 항목을 고르는 글자가 된다).
; 받아 두기는 끝낸다 (안 그러면 메뉴가 닫힐 때까지 자판이 막힌다).
MenuOpens(*) {
    global PendLong, PendSeen, Buf
    Critical
    if Pending != "" && !PendLong {
        SetTimer HoldDue, 0
        PendLong := true, PendSeen := A_TickCount, Buf := []
        SetTimer HoldGone, 100
    }
    if hook := Grab {
        StopGrab()
        hook.Stop()
    }
    if Held.Count
        SetTimer Settle, -1            ; 받아 둔 뗌 신호는 버려졌다. 눌러 둔 Shift 같은 키를 메뉴가 닫히는 대로 바로잡는다
    if Picker
        Picker()                       ; 키를 고르는 중이었으면 그만둔다 (안 그러면 메뉴에서 키가 듣지 않는다)
}

; 이 프로그램의 메뉴(트레이 메뉴, 설정 창의 창 메뉴)가 열려 있는가. 그동안에는 AutoHotkey 가 키 알림과 타이머를 처리하지 않아서,
; 키를 가로채면 뗌도 다른 키도 받지 못한 채 메뉴가 닫힐 때까지 자판이 막힌다. 그래서 그동안에는 가로채지 않는다.
InMenu() {
    static info := Buffer(72, 0)       ; GUITHREADINFO
    NumPut("UInt", 72, info)
    return DllCall("GetGUIThreadInfo", "UInt", DllCall("GetCurrentThreadId", "UInt"), "Ptr", info)
        && (NumGet(info, 4, "UInt") & 0x1C) != 0   ; 메뉴, 창 메뉴, 팝업 메뉴
}

OnCombo(sc, *) {
    global TrigUsed, TrigSeen, Lifted, Pressed
    Critical                           ; 써 넣는 동안 오는 다음 키는 줄 세워 둔다 (먼저 누른 키의 내용이 먼저 나간다)
    if Holding.Has(sc) || !Items.Has(sc)
        return                         ; 누르고 있는 동안 오는 반복 신호는 버린다
    if Pending != "" && !PendLong      ; 길게 누르는지 기다리던 다른 키가 있으면, 먼저 누른 그 키부터 짧게 친 것으로 보낸다
        Decide(false)
    Holding[sc] := A_TickCount
    TrigUsed := true, TrigSeen := A_TickCount
    SetTimer Sweep, 300
    Mask()
    lift := TrigMod && KeyDown(TrigVK, TrigName)
    real := lift && GetKeyState(TrigName, "P")     ; 키보드로 직접 누르고 있는가. 다른 프로그램이 대신 눌러 준 키는 그렇게 보이지 않는다
    was := Lifted                      ; 써 넣는 중에 줄에 서 있던 다른 누름이 그 안에서 불릴 수 있다 (Restore). 바깥에서 떼어 둔 표시를 지우지 않게 적어 둔다
    if lift {                          ; Ctrl 을 누른 채 치던 한글을 확정하면 그 글자를 버리는 프로그램이 있어, 먼저 뗀 상태로 만든다
        Lifted := true
        Send "{Blind}{" TrigName " up}"
    }
    try
        TypeItem(Items[sc])
    finally {
        ; 긴 글을 쓰는 동안에는 반복 신호를 처리하지 못해, 누르고 있는 키의 표시가 오래된 것으로 보인다. 지금 것으로 고쳐 둔다.
        ; 안 그러면 Sweep 이 그 표시를 지우고, 줄에 서 있던 반복 신호가 새로 누른 것으로 읽혀 내용이 한 번 더 써진다.
        for key in Holding.Clone()
            Holding[key] := A_TickCount
        if lift
            Restore(real)
        Lifted := was
        Mask()
    }
}

; 내용을 쓰느라 떼어 둔 고른 키를, 아직 누르고 있으면 누른 상태로 되돌린다. DownR 은 '쓰는 사람이 누르고 있는 것'으로
; 되돌리는 방식이다 (그냥 down 으로 보내면 AutoHotkey 가 스크립트가 일부러 눌러 둔 키로 기억한다).
Restore(real) {
    global Pressed, Marked
    if real {
        ; 키보드로 직접 누른 키: 지금 누르고 있는지를 본다. 되돌리는 바로 그 순간에 손을 뗐다면 뗀 신호가 먼저 가서
        ; 누른 채로 남으므로, 되돌린 뒤에 한 번 더 보고 뗀다.
        if !GetKeyState(TrigName, "P")
            return
        Send "{Blind}{" TrigName " DownR}"
        if !GetKeyState(TrigName, "P")
            Send "{Blind}{" TrigName " up}"
        else
            Marked := true             ; AutoHotkey 가 이 키를 '눌러 둔 키'로 기억한다. 뗀 뒤에 그 기억을 지운다 (Unstick)
        return
    }
    ; 다른 프로그램이 눌러 준 키: 뗀 신호를 받았는지로 본다. 써 넣는 동안 온 뗀 신호는 아직 줄에 서 있으므로 먼저 처리하게 한다.
    Critical "Off"
    Sleep -1
    Critical
    if !TrigDown
        return
    Send "{Blind}{" TrigName " DownR}"
    Pressed := true                    ; 되돌리는 순간에 뗐을 수도 있다. 이 뒤에 오는 뗌에서 한 번 더 확인한다 (TriggerUp, Unstick)
    Marked := true
}

; 고른 키(Ctrl 같은 키)를 뗀 조금 뒤에 불린다. 두 가지를 바로잡는다.
;  - 다른 프로그램이 눌러 준 키를 우리가 되돌린 바로 그 순간에 그 프로그램이 뗐다면 누른 채로 남는다. 그때 뗀다.
;  - AutoHotkey 는 DownR 로 누른 키를 '눌러 둔 키'로 기억했다가, 글을 써 넣은 뒤 그 키를 다시 눌러 놓는다. 손을 뗀 뒤에도
;    그 기억이 남아 있으면, 나중에 길게 눌러 내용을 쓰는 동안 뗀 키가 눌린 채로 남는다. 그래서 뗀 뒤에 그 기억을 지운다.
Unstick() {
    global Marked
    ; 줄에 서 있는 누름 신호가 있으면 먼저 처리한다 (다시 누른 것이면 건드리지 않는다). 갓 시작한 타이머는 잠깐 동안 다른 알림을
    ; 받지 않으므로, Critical 을 껐다가 처리하게 한다. 그 뒤로는 끝까지 끼어들지 못하게 한다 (확인과 뒷정리 사이에 새 누름이 끼면 안 된다).
    Critical "Off"
    Sleep -1
    Critical
    if !TrigMod || TrigDown || GetKeyState(TrigName, "P")
        return                         ; 다시 눌렀다. 다음에 뗄 때 본다
    if DllCall("GetAsyncKeyState", "Int", TrigVK, "Short") & 0x8000
        Send "{Blind}{" TrigName " up}" ; 뗌을 보내면 기억도 함께 지워진다
    else if Marked
        Send "{Blind}"                 ; 보내는 키는 없다. AutoHotkey 가 보낼 때마다 그 기억을 지금 눌린 키에 맞춰 지운다
    Marked := false
    if Held.Has(mod := Format("vk{:02X}", TrigVK))
        Held.Delete(mod)
}

; 내용을 넣어 둔 키를 뗌
KeyUp(sc, *) {
    Critical
    if Holding.Has(sc)
        Holding.Delete(sc)
    if Passing.Has(sc)                 ; 메뉴 키는 뗌을 막으므로 NoteUp 이 불리지 않는다
        Passing.Delete(sc)
    if Pending = sc {
        if PendLong
            EndHold()
        else
            Decide(false)
    }
}

; 뗀 신호를 놓친 키를 푼다. 누르고 있는 키는 반복 신호가 계속 오므로, 신호가 끊긴 키만 풀린다.
Sweep() {
    for sc, seen in Holding.Clone()
        if A_TickCount - seen > GoneMs
            Holding.Delete(sc)
    if !Holding.Count
        SetTimer Sweep, 0
}

; 가로채지 않은 키의 누름과 뗌. 글자, 숫자, 기호, 스페이스만 '타자'로 본다 (Tab, Enter, 마우스는 칸을 옮기는 동작).
NoteDown(hook, vk, sc) {
    global LastChar
    Passing[Format("SC{:03X}", sc)] := A_TickCount
    if IsTyping(vk)
        LastChar := A_TickCount
}

IsTyping(vk) => vk = 0x20 || (vk >= 0x30 && vk <= 0x5A) || (vk >= 0x60 && vk <= 0x6F) || (vk >= 0xBA && vk <= 0xE2)

NoteUp(hook, vk, sc) {
    key := Format("SC{:03X}", sc)
    if Passing.Has(key)
        Passing.Delete(key)
}

; 길게 누르기를 받을 때: 켜 두었고, 타자 중이 아니고, Ctrl 같은 키를 누르지 않았고, 빼 둔 프로그램이 아닐 때
CanHold(name) {
    global DownSC
    take := Alone(sc := SubStr(name, 2))
    if take
        DownSC := ""
    return take
}

Alone(sc) {
    global PendSeen
    if Pending != "" {
        ; 다른 키는 여기서 막지 않는다 (받아 두는 쪽으로 간다). 같은 키라도 뗐다가 다시 누른 것이면 새로 누른 키이다.
        ; 틈 없이 잇달아 오는 신호에서는 뗀 것을 KeyUp 이 처리하기 전에 다음 누름이 올 수 있어, 뗀 신호가 왔는지(PendUp)로 가린다.
        if sc != Pending || PendUp
            return false
        PendSeen := A_TickCount        ; 기다리는 키의 반복 신호. 계속 막아 둔다
        return true
    }
    if Grab {
        if Grab.InProgress || A_TickCount - GrabStop < 1000
            return false               ; 방금 받아 둔 키를 다시 보내는 중이면 타자 중이다
        StopGrab()                     ; 받아 두기는 끝났는데 끝났다는 알림이 오지 않았다 (그때 메뉴가 열려 있었던 경우 등)
    }
    if !LongPress || InMenu()
        return false
    if Repeating(sc)
        return false                   ; 타자 중이라 통과시킨 키를 계속 누르고 있을 때 오는 반복 신호
    for vk, key in ModNames
        if ModDown(vk, key)
            return false
    if A_TickCount - LastChar < IdleMs || Excluded()
        return false
    BeginHold(sc)
    return true
}

; ── 길게 누르기 ──
; 넣어 둔 키를 누르면 그 누름을 막아 두고, 길게 누르는지(HoldMs) 기다린다.
;  - 그 전에 떼거나 다른 키를 누르면 짧게 친 것이다. 막아 둔 키를 보내고, 그 사이에 받아 둔 키를 온 순서대로 다시 보낸다.
;  - 끝까지 누르고 있으면 내용을 쓰고, 뗄 때까지 그 키의 반복 신호를 막는다.
; 기다리는 동안의 다른 키는 Ctrl, Shift 같은 키까지 모두 받아 두었다가(막았다가) 누름과 뗌을 그대로 다시 보낸다.
; Ctrl 같은 고른 키도 받아 둔다. 그것만 먼저 지나가면, 그 사이에 단추가 한꺼번에 보낸 단축키의 순서가 깨진다.
; 다시 보내기를 마친 뒤에도 키 신호가 잠깐(QuietMs) 끊길 때까지는 계속 받아서 보낸다. 다른 프로그램이나 바코드 스캐너가
; 틈 없이 보내는 글자들이 받아 둔 글자를 앞질러 순서가 바뀌는 일을 막으려는 것이다.

; 기다리기를 시작한다. 그 키의 누름을 막을지 정하는 바로 그 순간(CanHold)에 불려서, 다음 키가 오기 전에 받아 둘 준비가 끝난다.
BeginHold(sc) {
    global Pending, PendSeen, PendLong, PendUp, PendId, PendKey, PendWin, Grab, Buf, PacketNext
    Pending := sc, PendSeen := A_TickCount, PendLong := false, PendUp := false, Buf := [], PacketNext := false
    PendId += 1, PendKey := PhysName(sc), PendWin := WinExist("A")
    Caught.Clear()
    Grab := InputHook("L0 I1")         ; 번마다 새로 만든다. 다시 쓰면 지난번에 막아 둔 키의 표시가 남아 있다
    Grab.KeyOpt("{All}", "NS")
    Grab.OnKeyDown := GrabDown
    Grab.OnKeyUp := GrabUp
    Grab.OnChar := GrabChar
    Grab.OnEnd := GrabEnd
    Grab.Start()
    SetTimer HoldDue, -HoldMs
}

; 단축키가 부르는 자리. 할 일은 CanHold 가 이미 시작해 두었다 (누름을 막는 것만 이 단축키의 몫이다).
OnLetter(sc, *) {
}

; 넣어 둔 키의 뗌을 받을 때마다 불린다 (뗌 단축키의 조건 자리). 키 신호가 온 바로 그 순간에 불리므로,
; 기다리는 키를 뗐다는 것을 여기서 먼저 적어 둔다. 뗌을 실제로 처리하는 KeyUp 은 그 뒤에 차례가 온다.
; 가로채지 않은 누름에서도 불린다 (AutoHotkey 가 뗌 단축키도 물어본다). 그때는 뗀 것이 아니다 (DownSC).
SawUp(name) {
    global PendUp, DownSC
    key := SubStr(LTrim(name, "~*"), 1, 5), down := DownSC = key, DownSC := ""
    if down
        return true
    if Pending != "" && InStr(name, Pending)
        PendUp := true
    ; 통과시킨 키를 뗐다는 것도 바로 적는다. NoteUp 은 줄을 서서 오므로, 곧바로 다시 누른 것이 반복 신호로 읽힐 수 있다.
    if Passing.Has(key)
        Passing.Delete(key)
    ; 메뉴가 열려 있는 동안에는 KeyUp 이 불리지 않는다. 내용을 쓴 키를 그때 뗐으면 여기서 바로 푼다.
    if Holding.Count && InMenu()
        for sc in Holding.Clone()
            if InStr(name, sc)
                Holding.Delete(sc)
    return true
}

; 메뉴 키(스페이스 오른쪽의 바로 가기 메뉴 키)의 조건들. 윈도우는 이 키를 뗀 신호만 받아도 바로 가기 메뉴를 연다.
; 그래서 이 키는 마지막 누름을 우리가 막았는지 적어 두고, 막았으면 뗌도 막는다. 누름이 올 때마다 Ready, CanHold 순서로 물어보고
; 둘 다 아니라고 하면 누름은 지나가므로, 마지막 답이 곧 '막았는가'이다.
; 메뉴 키인가는 자리(SC15D)와 키 번호(vk5D) 둘로 본다. 다른 프로그램이 다른 키를 메뉴 키로 바꿔 보내면 자리 번호가 다를 수 있다.
IsMenuKey(sc) => sc = MenuKey || (Items.Has(sc) && Items[sc].vk = 0x5D)
MenuReady(name) => MenuTaken[SubStr(name, 2)] := Ready(name)
MenuCanHold(name) => MenuTaken[SubStr(name, 2)] := CanHold(name)
MenuUp(name) => MenuTaken.Get(SubStr(LTrim(name, "~*"), 1, 5), false) && SawUp(name)    ; name 은 "*SC15D up" 꼴

; 그 자리의 키가 지금 키보드로 직접 누르고 있는 것으로 보이면, 그렇게 보이는 이름. 아니면 "".
; AutoHotkey 는 누른 상태를 키 번호로 적어 두는데, 같은 자리라도 자판과 NumLock 에 따라 키 번호가 달라서 몇 가지 이름으로 물어본다.
PhysName(sc) {
    names := [sc]
    if vk := LayoutVK(Integer("0x" SubStr(sc, 3)))
        names.Push(Format("vk{:02X}", vk))
    if Items.Has(sc)
        names.Push(Format("vk{:02X}", Items[sc].vk))
    for name in names
        try if GetKeyState(name, "P")
            return name
    return ""
}

; 길게 누르는 시간이 다 됐다. 끝까지 누르고 있었을 때만 내용을 쓴다.
HoldDue() {
    Critical
    if Pending = "" || PendLong
        return
    sc := Pending, id := PendId
    ; 이 프로그램이 다른 일로 밀려 있었다면, 그 사이에 온 뗌이나 다른 키의 알림이 아직 줄에 서 있다 (타이머가 그보다 먼저 불린다).
    ; 그 알림들을 먼저 처리하게 한다. 그러고도 같은 기다림이 남아 있을 때만 여기서 정한다.
    Critical "Off"
    Sleep -1
    Critical
    if Pending != sc || PendId != id || PendLong
        return
    ; 뗀 신호가 이미 왔으면 짧게 친 것이다. 뗀 신호를 놓쳤더라도, 키보드로 직접 누른 키가 지금 눌려 있지 않으면 뗀 것이다.
    ; 그 사이에 앞에 있는 창이 바뀌었으면 내용을 쓰지 않는다 (누르기 시작한 창이 아닌 곳에 써 넣게 된다).
    up := PendUp || (PendKey != "" && !GetKeyState(PendKey, "P"))
    if up || WinExist("A") != PendWin {
        if !up
            Passing[sc] := A_TickCount  ; 창만 바뀌었고 키는 아직 누르고 있다. 이어서 오는 반복 신호를 새로 길게 누른 것으로 받지 않는다
        Decide(false)
    } else
        Decide(true)
}

; 길게 누른 것인지(long) 짧게 친 것인지 정하고 그대로 한다
Decide(long) {
    global Pending, PendSeen, PendLong, LastChar, Buf
    Critical                            ; 정해서 보내는 동안에는 다음 신호를 줄 세워 둔다
    if Pending = "" || PendLong
        return
    SetTimer HoldDue, 0
    sc := Pending
    if long && Items.Has(sc) {
        PendLong := true
        TypeItem(Items[sc])
        PendSeen := A_TickCount
        SetTimer HoldGone, 100          ; 뗄 때까지 막아 둔다. 뗀 신호를 놓쳐도 반복 신호가 끊기면 푼다
    } else {
        Pending := ""
        TapKey(sc)                      ; 짧게 친 것 → 그 키의 원래 기능
        LastChar := A_TickCount
    }
    held := Buf, Buf := []
    for ev in held                      ; 그 사이 받아 둔 키를 순서대로 잇는다
        Replay(ev)
    if Marked                           ; 받아 두었던 고른 키를 이제 누른 것으로 보냈다. 이대로 떼면 그 키만 눌렀다 뗀 것이 되어 시작 메뉴가 열린다
        Mask()
    SetTimer GrabQuiet, -QuietMs
}

; 길게 눌러 내용을 쓴 키를 뗐다 (또는 뗀 신호를 놓친 채 반복 신호가 끊겼다)
EndHold() {
    global Pending, PendLong
    SetTimer HoldGone, 0
    if PendLong
        Pending := "", PendLong := false
}

HoldGone() {
    Critical
    ; 뗀 신호가 왔는데 KeyUp 이 불리지 않은 경우도 여기서 푼다 (메뉴가 열려 있는 동안 뗀 경우)
    if !PendLong || PendUp || A_TickCount - PendSeen >= GoneMs
        EndHold()
}

; 받아 둔 키 신호 하나: {vk, sc, down} 또는 글자를 직접 보내는 신호 {text}
GrabDown(hook, vk, sc) {
    global PacketNext
    Critical
    if vk = 0xE7 {                      ; 글자를 직접 보내는 신호. 무슨 글자인지는 바로 이어서 GrabChar 로 온다
        PacketNext := true
        return
    }
    PacketNext := false
    Caught[vk "|" sc] := true
    Feed({vk: vk, sc: sc, down: true})
}

GrabChar(hook, char) {
    global PacketNext
    Critical
    if !PacketNext
        return                          ; 보통 키가 만든 글자. 그 키의 누름으로 이미 받았다
    PacketNext := false
    Feed({text: char, down: true})
}

GrabUp(hook, vk, sc) {
    Critical
    key := vk "|" sc
    if !Caught.Has(key)
        return                          ; 누름을 우리가 막지 않은 키의 뗌은 그대로 지나갔다
    Caught.Delete(key)
    Feed({vk: vk, sc: sc, down: false})
}

Feed(ev) {
    if Pending != "" && !PendLong {     ; 아직 정해지지 않았다
        Buf.Push(ev)
        if ev.down && (ev.HasProp("text") || !IsModifier(ev.vk))
            Decide(false)               ; 다른 키를 눌렀다 → 먼저 누른 키는 짧게 친 것
        return
    }
    Replay(ev)
    SetTimer GrabQuiet, -QuietMs
}

; 받아 둔 키 신호를 그대로 다시 보낸다. Ctrl 같은 키의 누름은 '쓰는 사람이 누르고 있는 것'으로 보낸다 (DownR).
Replay(ev) {
    global LastChar, Marked
    if ev.HasProp("text") {
        SendText ev.text
        LastChar := A_TickCount
        return
    }
    key := Format("vk{:02X}sc{:03X}", ev.vk, ev.sc)
    Send "{Blind}{" key (!ev.down ? " up" : IsModifier(ev.vk) ? " DownR" : " down") "}"
    if TrigMod && ev.vk = TrigVK
        Marked := ev.down              ; 고른 키: AutoHotkey 가 눌러 둔 키로 기억한 것은 뗀 뒤 Unstick 이 지운다. 뗌을 보내면 함께 지워진다
    if IsModifier(ev.vk) {        ; 키보드로 직접 누르고 있던 것은 적어 둔다 (Settle 이 본다)
        mod := Format("vk{:02X}", ev.vk)
        if !ev.down
            Held.Has(mod) ? Held.Delete(mod) : 0
        else if GetKeyState(mod, "P")
            Held[mod] := true
    }
    ; 다시 보낸 키도 '통과시킨 뒤 아직 눌려 있는 키'이다. 계속 누르고 있어서 오는 반복 신호를 길게 누르기로 받지 않는다.
    name := Format("SC{:03X}", ev.sc)
    if ev.down
        Passing[name] := A_TickCount
    else if Passing.Has(name)
        Passing.Delete(name)
    if ev.down && IsTyping(ev.vk)
        LastChar := A_TickCount
}

; 키 신호가 잠깐 끊겼다. 받아 두기를 끝낸다. 끝내기 전에 받은 신호는 모두 처리된 뒤에 GrabEnd 가 불린다.
GrabQuiet() {
    global GrabStop
    Critical
    if Grab && !(Pending != "" && !PendLong) {
        GrabStop := A_TickCount
        Grab.Stop()
    }
}

GrabEnd(hook) {
    Critical
    if hook != Grab
        return
    StopGrab()
    if Pending != "" && !PendLong       ; 정해지기 전에 받아 두기가 끝났다 (일어나지 않아야 하지만, 막아 둔 키는 보내 준다)
        Decide(false)
}

; 받아 두기가 끝났다고 적는다
StopGrab() {
    global Grab
    Grab := 0
    Caught.Clear()
}

; 지금 앞에 있는 프로그램이 길게 누르기를 받지 않을 프로그램인가 (직접 넣어 둔 것, 게임, 전체 화면)
Excluded() {
    try {
        hwnd := WinExist("A")
        exe := WinGetProcessName(hwnd)
        for name in Exclude
            if name = exe
                return true
        if RegExMatch(WinGetProcessPath(hwnd), Games)
            return true
        ; 제목 줄이 있는 창은 전체 화면이 아니다. 제목 줄은 두 비트가 모두 켜져 있을 때이다
        ; (테두리만 있는 전체 화면 게임 창은 한 비트만 켜져 있다).
        if (WinGetStyle(hwnd) & 0xC00000) = 0xC00000 || WinGetClass(hwnd) ~= "^(Progman|WorkerW)$"
            return false
        WinGetPos &x, &y, &w, &h, hwnd
        loop MonitorGetCount() {
            MonitorGet A_Index, &left, &top, &right, &bottom
            if x = left && y = top && w = right - left && h = bottom - top
                return true
        }
    }
    return false
}

; 짧게 친 키를 원래대로 보낸다. 숫자판은 같은 자리가 NumLock 에 따라 두 키로 갈리므로 맞는 쪽을 고른다.
; 그 밖의 키는 지금 앞에 있는 창의 자판으로 그 자리가 무슨 키인지 알아내 함께 보낸다. 자리 번호만 보내면
; AutoHotkey 가 이 프로그램의 자판으로 키를 정해서, 창마다 자판이 다를 때(쿼티와 아제르티 등) 다른 글자가 나온다.
TapKey(sc, numLock := GetKeyState("NumLock", "T")) {
    static pad := Map(0x47, 0x67, 0x48, 0x68, 0x49, 0x69, 0x4B, 0x64, 0x4C, 0x65, 0x4D, 0x66,
        0x4F, 0x61, 0x50, 0x62, 0x51, 0x63, 0x52, 0x60, 0x53, 0x6E)
    n := Integer("0x" SubStr(sc, 3))
    if sc != MenuKey && IsMenuKey(sc)
        Send "{vk5D" sc "}"            ; 다른 자리로 온 메뉴 키. 자리 번호만 보내면 AutoHotkey 가 그 자리의 원래 키로 보낸다 (숫자판 자리여도 같다)
    else if pad.Has(n) && numLock
        Send "{" Format("vk{:02X}", pad[n]) sc "}"
    else if (vk := LayoutVK(n)) && IsTyping(vk) && !(vk >= 0x60 && vk <= 0x6F)
        Send "{" Format("vk{:02X}", vk) sc "}"
    else
        Send "{" sc "}"                ; 글자 키가 아니면 자판에 따라 달라지지 않는다. 자리 번호만 보낸다 (Pause 처럼 자리 번호가 특별한 키도 AutoHotkey 가 맞춘다)
}

; 지금 앞에 있는 창의 자판에서 이 자리(sc)의 키 번호. 알 수 없으면 0
LayoutVK(n) {
    try return DllCall("MapVirtualKeyExW", "UInt", n & 0x100 ? 0xE000 | (n & 0xFF) : n, "UInt", 3, "Ptr", ActiveLayout(), "UInt")
    return 0
}

; Windows 키나 Alt 를 뗄 때 시작 메뉴나 메뉴 줄이 열리지 않게 한다
Mask() {
    if TrigMask
        Send "{Blind}{vkE8}"
}

TypeItem(item) {
    data := LoadData(item.id)
    if !data || data.text = ""
        return ShowEntry(item)
    FinishHangul()
    SendText data.text
    Settle()
}

; 받아 둔 것을 다시 보내며 눌러 둔 Ctrl, Shift 같은 키 가운데, 손을 뗐는데도 눌린 채로 남은 것을 뗀다.
; AutoHotkey 는 DownR 로 누른 키를 글을 써 넣은 뒤 다시 눌러 놓는다. 글자를 한 자씩 천천히 보내는 경우
; (다른 AutoHotkey 스크립트가 함께 켜져 있을 때)에는 써 넣는 동안 뗀 키까지 다시 눌러 놓으므로, 여기서 바로잡는다.
Settle() {
    if Grab || !Held.Count
        return                         ; 받아 두는 중이면 뗌도 받아 두었다가 순서대로 다시 보낸다
    for mod in Held.Clone()
        if !GetKeyState(mod, "P") {
            Held.Delete(mod)
            Send "{Blind}{" mod " up}"   ; 이미 떼어져 있어도 뗌을 한 번 더 보내는 것은 아무 일도 하지 않는다
        }
}

; 치던 한글이 내용 뒤로 밀리지 않게 먼저 확정한다 (한글 모드를 잠깐 껐다가 되돌림)
FinishHangul() {
    try {
        ime := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", WinExist("A"), "Ptr")
        ; 대답이 없는 프로그램을 오래 기다리지 않는다 (기다리는 동안에는 받아 둔 키가 나가지 못한다). 대답이 없으면 그대로 써 넣는다.
        mode := ime ? SendMessage(0x283, 1, 0, , ime, , , , 300) : 0
        if mode & 1 {
            ; 끄라는 메시지의 대답을 기다리다 그만두더라도, 되돌리는 메시지는 꼭 보낸다 (끄라는 메시지는 늦게라도 처리될 수 있다)
            try
                SendMessage 0x283, 2, mode & ~1, , ime, , , , 300
            finally
                SendMessage 0x283, 2, mode, , ime, , , , 300
            Sleep 40
        }
    }
}

; 설정 창을 연다. 이미 만들어 둔 창이 있으면 그대로 다시 보여 준다 (치던 내용을 지우지 않는다).
; unread 는 저장된 내용을 읽지 못해 다시 넣어야 하는 키.
ShowEntry(unread := 0) {
    if !Entry
        BuildEntry()
    if !Api
        return                         ; 창을 만드는 중이다 (만드는 도중에 트레이 그림을 누른 경우). 다 만들어지면 뜬다
    if unread
        Api["unread"](unread)
    Api["auto"]()                      ; 윈도우 설정에서 바꿨을 수 있으므로 보여 줄 때마다 지금 상태로 맞춘다
    Entry.Show()
}

BuildEntry() {
    global Entry, Api
    cur := 0                           ; 지금 내용을 넣으려고 고른 키 (NewItem 이 만드는 것). 아직 고르지 않았으면 0
    rows := []                         ; 목록의 줄마다 그 키
    filled := ""                       ; 고른 키에 저장돼 있어서 이름 칸에 채워 준 이름
    capturing := false                 ; 키 누르기를 기다리는 중인가
    Entry := Gui("-MaximizeBox", AppId)
    Entry.BackColor := "FFFFFF"
    Entry.MarginX := 14, Entry.MarginY := 12
    Entry.SetFont("s10 c1A1A1A w400", Lang = "ko" ? "맑은 고딕" : "Segoe UI")
    tabs := Entry.AddTab3("", [T("tabKeys"), T("tabSet")])

    tabs.UseTab(1)
    Entry.SetFont("s10 c1A1A1A w600")
    Entry.AddText("w340 Section", T("holdTitle"))
    Entry.SetFont("s11 c1A1A1A w400")
    keyText := Entry.AddText("xs w220 h30 y+6 +0x200", Trigger = "" ? T("none") : KeyLabel())
    Entry.SetFont("s10 w400")
    pick := Entry.AddButton("x+10 yp w110 h30", T("pick"))
    pick.OnEvent("Click", PickKey)
    Entry.SetFont("s9 c767676 w400")
    note := Entry.AddText("xs w340 h34 y+6 +0x80", T(KeyDropped ? "dropped" : "fn"))
    Entry.SetFont("s10 c1A1A1A w600")
    Entry.AddText("xs w340 y+12", T("itemsTitle"))
    Entry.SetFont("s9 c767676 w400")
    tip := Entry.AddText("xs w340 h34 y+2", Hint())
    Entry.SetFont("s10 c1A1A1A w400")
    list := Entry.AddListView("xs w340 r4 y+6 -Multi NoSortHdr", [T("colKey"), T("colName")])
    list.ModifyCol(1, 100), list.ModifyCol(2, 218)
    list.OnEvent("ItemSelect", (lv, row, on) => on && row <= rows.Length && (Choose(rows[row]), ShowClash()))
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+10", T("itemKey"))
    Entry.SetFont("s11 c1A1A1A w400")
    curText := Entry.AddText("xs w220 h30 y+4 +0x280", T("none"))
    Entry.SetFont("s10 w400")
    itemBtn := Entry.AddButton("x+10 yp w110 h30", T("pick"))
    itemBtn.OnEvent("Click", PickItem)
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+8", T("name"))
    Entry.SetFont("s11 c1A1A1A w400")
    nameBox := Entry.AddEdit("xs w340 y+4")
    SendMessage 0x1501, 1, StrPtr(T("namePh")), nameBox
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+8", T("text"))
    Entry.SetFont("s11 c1A1A1A w400")
    box := Entry.AddEdit("xs w340 y+4")
    Entry.SetFont("s10 w400")
    Entry.AddButton("xs w225 h36 y+12 Default", T("save")).OnEvent("Click", Save)
    del := Entry.AddButton("x+10 yp w105 h36 Disabled", T("delete"))
    del.OnEvent("Click", Remove)

    tabs.UseTab(2)
    Entry.SetFont("s10 c1A1A1A w400")
    ; 체크 칸에 글자색을 주면 테마가 빠져 옛 모양으로 그려지므로 기본 글자색으로 둔다
    long := Entry.AddCheckbox("w340 Section cDefault", T("longCheck"))
    long.Value := LongPress
    long.OnEvent("Click", SetLong)
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w220 h28 y+8 +0x200", T("longTime"))
    Entry.SetFont("s10 c1A1A1A w400")
    choices := [], near := 1
    for ms in Times {
        choices.Push(T("sec", SecText(ms)))
        if Abs(ms - HoldMs) < Abs(Times[near] - HoldMs)
            near := A_Index
    }
    time := Entry.AddDropDownList("x+10 yp w110 Choose" near, choices)
    time.Enabled := LongPress
    time.OnEvent("Change", SetTime)
    Entry.AddText("xs w340 h1 y+14 BackgroundE5E5EA")
    Entry.SetFont("s10 c1A1A1A w600")
    Entry.AddText("xs w340 y+12", T("exTitle"))
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+2", T("exNote"))
    Entry.SetFont("s10 c1A1A1A w400")
    exList := Entry.AddListBox("xs w340 r3 y+6")
    exBox := Entry.AddComboBox("xs w196 y+8")
    exBox.OnCommand(7, FillRunning)    ; 목록을 펼칠 때 지금 켜져 있는 프로그램으로 채운다
    Entry.AddButton("x+10 yp w62 h26", T("exAdd")).OnEvent("Click", AddEx)
    Entry.AddButton("x+10 yp w62 h26", T("exRemove")).OnEvent("Click", DelEx)
    Entry.AddText("xs w340 h1 y+14 BackgroundE5E5EA")
    auto := Entry.AddCheckbox("xs w340 y+12 cDefault", T("auto"))
    auto.Value := AutoStartOn()
    auto.OnEvent("Click", AutoClick)
    AutoClick(*) {
        want := auto.Value
        auto.Value := SetAutoStart(want)
        if auto.Value = want
            return Say(T(want ? "autoOn" : "autoOff"))
        ; 바뀌지 않았다. 까닭을 알면 그 까닭을 적는다
        state := Packaged ? TaskState() : -1
        Say(T(state = 1 ? "autoWin" : state = 3 || state = 4 ? "autoPolicy" : "autoFail"))
    }
    Entry.AddText("xs w340 h1 y+12 BackgroundE5E5EA")
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+10", T("noteAdmin"))
    Entry.AddText("xs w340 y+6", T("noteAccount"))

    tabs.UseTab(1)
    note.GetPos(&nx, &ny, &nw)
    noteIcon := WarnIcon(nx, ny)
    tabs.UseTab()
    tabs.GetPos(&tx, &ty, &tw, &th)
    statusIcon := WarnIcon(tx, ty + th + 8)
    status := Entry.AddText("x" tx " y" ty + th + 8 " w" tw " h52 +0x80", "")       ; 0x80: 글에 든 & 를 밑줄 표시로 바꾸지 않는다
    ; 창을 닫으면 치다 만 내용을 창에 남기지 않는다 (내리기만 하면 그대로 둔다)
    Entry.OnEvent("Close", (*) => Closed())
    Entry.OnEvent("Escape", (g) => (Closed(), g.Hide()))
    Fill()
    ShowEx()
    Api := Map("unread", Unread, "refresh", Refresh, "auto", () => auto.Value := AutoStartOn())

    Say(msg, warn := false) => Put(status, statusIcon, tx, tw, msg, warn)

    ; 글 앞에 놓을 주의 그림(윈도우의 것)을 만든다. 처음에는 숨겨 둔다.
    WarnIcon(x, y) {
        size := Round(16 * A_ScreenDPI / 96)
        DllCall("comctl32\LoadIconWithScaleDown", "Ptr", 0, "Ptr", 32515, "Int", size, "Int", size, "Ptr*", &icon := 0)     ; IDI_WARNING
        pic := Entry.AddPicture("x" x " y" y " w16 h16 Hidden", icon ? "HICON:" icon : "")
        pic.Warn := false              ; 지금 주의하라는 글이 적혀 있는가 (다른 탭을 보고 있으면 Visible 로는 알 수 없다)
        return pic
    }

    ; 글을 적는다. warn 이면 앞에 주의 그림을 보이고 글을 그만큼 옮긴다. x, w 는 그림이 없을 때 글의 자리와 너비.
    Put(text, icon, x, w, msg, warn) {
        gap := warn ? 22 : 0
        icon.Visible := icon.Warn := warn
        text.Move(x + gap, , w - gap)
        text.Text := msg
    }

    ; 지금 고른 키가 누르고 있을 키와 겹치면 알린다. 겹치지 않으면 앞서 고른 키의 것만 지운다.
    ShowClash() {
        msg := cur ? ClashText(cur, !!Saved()) : ""
        if msg != "" || statusIcon.Warn
            Say(msg, msg != "")
    }

    ; 누르고 있을 키의 안내가 겹치는 키들을 알리고 있으면 지금 상태로 고친다. 이제 겹치는 것이 없으면 원래 안내로 되돌린다.
    NoteAgain() {
        if noteIcon.Warn
            msg := HoldClash(), Put(note, noteIcon, nx, nw, msg != "" ? msg : T("fn"), msg != "")
    }

    Closed() {
        Reset(), Say("")
        if noteIcon.Warn
            Put(note, noteIcon, nx, nw, T("fn"), false)
    }

    Saved() => cur ? Items.Get(cur.sc, 0) : 0    ; 고른 키에 이미 넣어 둔 것

    ; 누르고 있을 키와 쓰는 방법 한 줄을 지금 상태로 고친다
    Refresh() {
        keyText.Text := Trigger = "" ? T("none") : KeyLabel()
        tip.Text := Hint()
    }

    ; 저장된 내용을 읽지 못한 키를 골라 두고 다시 넣으라고 알린다
    Unread(item) {
        tabs.Choose(1)
        Choose(item)
        Say(T("unread"))
        box.Focus()
    }

    Fill() {
        list.Delete()
        rows := []
        for sc, item in Items {
            list.Add(, item.key, item.name)
            rows.Push(item)
        }
    }

    Choose(item) {
        cur := item
        curText.Text := item.key
        Sync()
    }

    ; 고른 키에 이미 넣어 둔 것이 있으면 이름을 보여 주고 지우기를 켠다. 내용은 보여 주지 않는다.
    Sync(*) {
        item := Saved()
        if item
            nameBox.Value := filled := item.name
        else if nameBox.Value == filled
            nameBox.Value := filled := ""
        SendMessage 0x1501, 1, StrPtr(item ? T("textSaved") : ""), box
        del.Enabled := !!item
    }

    Reset() {
        Fill()
        cur := 0
        curText.Text := T("none")
        nameBox.Value := filled := "", box.Value := ""
        Sync()
    }

    Save(*) {
        name := Trim(nameBox.Value), text := box.Value     ; 내용은 앞뒤 빈칸까지 적은 그대로 저장한다
        if !cur
            return Say(T("needKey"))
        if cur.sc = TrigHot
            return Say(T("trigSave"))
        old := Saved()
        if Trim(text) = "" {           ; 내용을 비워 두면(빈칸뿐이어도) 이름만 바꾼다
            data := old ? LoadData(old.id) : 0
            if !data {
                box.Focus()
                return Say(T(old ? "unread" : "needText"))
            }
            text := data.text
        }
        item := NewItem(cur.vk, cur.scn, name)
        if !SaveData(item.id, name, text)
            return Say(T("saveFail", item.key))
        DropFiles(item.scn, item.id)   ; 같은 자리의 키가 다른 번호로 저장돼 있었으면 옛 파일을 치운다 (전에 지우지 못해 남은 것도)
        Items[item.sc] := item
        Watch(item.sc)
        Reset()
        NoteAgain()
        stays := JobStays(item.vk)
        Say(T("saved", item.key) (stays ? " " ClashText(item, true) : ""), stays)
    }

    Remove(*) {
        item := Saved()
        if !item
            return
        Entry.Opt("+OwnDialogs")
        if MsgBox(T("askDelete", item.key), AppId, "YesNo Icon? Default2") != "Yes"
            return
        ; 같은 자리에 옛 파일이 남아 있었으면 그것부터 지운다. 남기면 다음에 켤 때 되살아난다.
        ; 옛 파일을 지우지 못했으면 지금 것은 그대로 둔다. 지금 것만 지워지면 다음에 켤 때 옛 내용이 그 키에 써진다
        if DropFiles(item.scn, item.id) || DropFiles(item.scn)
            return Say(T("delFail", item.key))
        Items.Delete(item.sc)
        Watch(item.sc, false)
        Reset()
        NoteAgain()
        Say(T("deleted", item.key))
    }

    ; 눌렀다 뗀 키 하나를 받는다. 받으면 [키 번호, 위치 번호], 그만두면 "quit", 두 키를 함께 누르면 "combo",
    ; 10초 동안 신호가 없으면 "none". 뗄 때 정하므로 Alt+Tab 처럼 함께 누르는 키는 고른 키가 되지 않는다.
    Capture(btn) {
        global Picker
        capturing := true
        first := 0, quit := false, combo := false, altGr := false, hwnd := Entry.Hwnd
        skip := Map()                  ; 고르기를 시작할 때 이미 눌려 있던 키 (단추를 누른 Enter 등)
        for sc, seen in Passing
            if A_TickCount - seen < GoneMs
                skip[sc] := true
        if Pending != "" && !PendUp    ; 내용을 쓰느라 막아 둔 키도 아직 누르고 있을 수 있다. 그 키의 반복 신호를 고른 키로 받지 않는다
            skip[Pending] := true
        for sc in Holding
            skip[sc] := true
        btn.Enabled := false, btn.Text := T("pickBusy")
        Critical
        if Pending != "" && !PendLong  ; 길게 누르는지 기다리던 키가 있으면 짧게 친 것으로 마무리한다 (단축키를 끄면 그 키의 뗌을 받지 못한다)
            Decide(false)
        EndHold()
        Suspend true                   ; 지금 쓰는 키도 다시 고를 수 있게 단축키를 잠시 끈다. 끈 다음에야 다른 신호를 받는다 (그 사이에 새 기다림이 시작되지 않게)
        Critical "Off"
        ih := InputHook("L0 T10 I1")   ; I1: 이 프로그램이 보낸 키는 받지 않는다
        ih.KeyOpt("{All}", "NS")
        ih.OnKeyDown := Down
        ih.OnKeyUp := Up
        ih.Start()
        Picker := Cancel
        SetTimer Away, 100
        ih.Wait()
        Picker := 0
        SetTimer Away, 0
        Suspend Paused
        capturing := false
        try btn.Text := T("pick"), btn.Enabled := true
        return quit ? "quit" : combo ? "combo" : first ? first : "none"

        Down(hook, vk, sc) {
            if vk = 0xE7 || skip.Has(Format("SC{:03X}", sc))     ; 0xE7 은 글자를 직접 보내는 신호이며 키가 아니다
                return
            if vk = 0x1B
                quit := true, hook.Stop()
            else if !first
                first := [vk, sc]
            else if first[1] = 0xA2 && vk = 0xA5 && HasAltGr()
                first := [vk, sc], altGr := true     ; AltGr: 윈도우가 왼쪽 Ctrl 누름을 먼저 끼워 넣는다. 그것은 세지 않는다
            else if altGr && vk = 0xA2
                return                               ; AltGr 을 누르고 있는 동안 되풀이해 끼어드는 왼쪽 Ctrl
            else if first[1] != vk || first[2] != sc
                combo := true, hook.Stop()
        }

        Up(hook, vk, sc) {
            key := Format("SC{:03X}", sc)
            if skip.Has(key) {
                skip.Delete(key)
                if Holding.Has(key)    ; 내용을 쓴 키를 고르는 중에 뗐다. 단축키가 꺼져 있어 KeyUp 이 불리지 않으므로 여기서 푼다
                    Holding.Delete(key)
            } else if first && first[1] = vk && first[2] = sc
                hook.Stop()
        }

        ; 창을 닫거나 내리거나 다른 창으로 넘어가면 그만둔다.
        ; 안 그러면 그 뒤 다른 곳에서 처음 누른 키가 삼켜지고 고른 키가 된다.
        Away() {
            if !WinActive(hwnd)
                quit := true, ih.Stop()
        }

        ; 이 프로그램의 메뉴가 열리면 그만둔다 (MenuOpens 가 부른다)
        Cancel() {
            quit := true, ih.Stop()
        }
    }

    ; 누르고 있을 키를 고른다
    PickKey(*) {
        if capturing
            return
        again := noteIcon.Warn         ; 고르기를 그만두면 겹치는 키들의 안내를 되돌린다
        Put(note, noteIcon, nx, nw, T("pickHold"), false)
        got := Capture(pick)
        msg := T("fn"), warn := false
        if got = "quit" && again && (overlap := HoldClash()) != ""
            msg := overlap, warn := true
        else if !IsObject(got)
            msg := got = "none" ? T("noSignal") " " T("fn") : got = "combo" ? T("oneKey") : T("fn")
        else if (msg := TriggerProblem(got[1], got[2])) = "" {
            if !SetTrigger(Format("vk{:02X}sc{:03X}", got[1], got[2]))
                msg := T("badKey")
            else {
                msg := Repeats(got[1]) ? T("holdRepeat", KeyLabel()) : T("fn")
                if (overlap := HoldClash()) != ""
                    msg := overlap, warn := true
            }
        }
        try {
            Put(note, noteIcon, nx, nw, msg, warn)
            Refresh()
            ShowClash()                ; 넣을 키를 골라 둔 채, 또는 방금 저장한 키의 안내가 남아 있을 때 누르고 있을 키를 바꿨다
        }
    }

    ; 내용을 넣을 키를 고른다
    PickItem(*) {
        if capturing
            return
        list.Modify(0, "-Select")
        Say(T("pickItem"))
        got := Capture(itemBtn)
        try {
            if got = "quit"            ; 그만두면 앞서 골라 둔 키가 그대로 남는다. 그 키의 안내를 다시 보인다
                return (Say(""), ShowClash())
            if !IsObject(got)
                return got = "none" ? Failed(T("noSignal") " " T("fn"), T("noSignal")) : Failed(T("oneKey"))
            vk := got[1], sc := got[2]
            if !sc
                return Failed(T("noItemKey"))
            if IsModifier(vk)
                return Failed(T("modItem"), T("noItemKey"))
            if Format("SC{:03X}", sc) = TrigHot
                return Failed(T("trigItem"))
            had := Items.Get(Format("SC{:03X}", sc), 0)
            ; 이미 넣어 둔 키는 저장된 것을 그대로 고른다. 다만 그 자리가 메뉴 키였다가 아니게 되었거나 그 반대이면
            ; (다른 프로그램이 키를 바꿔 보내기 시작했거나 그만두었을 때) 지금 온 키 번호로 고쳐서, 저장하면 그 키에 맞게 다뤄지게 한다
            Choose(had && (had.vk = 0x5D) = (vk = 0x5D) ? had : NewItem(vk, sc, had ? had.name : ""))
            overlap := ClashText(cur, !!had)
            msg := had ? (overlap = "" ? T("exists", had.key) : T("existsToo")) : LongPress && Repeats(vk) ? (overlap = "" ? T("repeatItem", cur.key) : T("repeatToo")) : ""
            Say(Trim(overlap "`n" msg, "`n"), overlap != "")
            nameBox.Focus()
        }

        ; 고르지 못한 까닭을 알린다. 앞서 골라 둔 키가 남아 있고 겹치면 그 안내도 함께 보인다 (그때는 세 줄에 들어가게 짧은 글로).
        Failed(why, short := why) {
            overlap := cur ? ClashText(cur, !!Saved()) : ""
            Say(overlap = "" ? why : short "`n" overlap, overlap != "")
        }
    }

    ; 넣어 둔 키만 길게 눌러서 쓰기를 켜거나 끈다
    SetLong(*) {
        global LongPress
        LongPress := !!long.Value
        SetConf("LongPress", LongPress ? "1" : "0")
        time.Enabled := LongPress
        Refresh()
        NoteAgain()
        ; 골라 둔 키가 겹치면 그 안내를 그대로 보인다. 아니면, 끌 때 길게 눌러야만 쓸 수 있는 키(L, G)가 어떻게 되는지 알린다
        more := cur ? ClashText(cur, !!Saved()) : "", stays := []
        for sc, item in Items
            if JobStays(item.vk)
                stays.Push(item.key)
        if more = "" && !LongPress
            more := HoldStays(stays)
        Say(Trim(T(LongPress ? "longOn" : "longOff") " " more), more != "")
    }

    SetTime(*) {
        global HoldMs
        HoldMs := Times[time.Value]
        SetConf("HoldMs", HoldMs)
        Say(T("longSet", SecText(HoldMs)))
    }

    ; 길게 누르기를 받지 않을 프로그램 목록
    HasEx(exe) {
        for name in Exclude
            if name = exe
                return true
        return false
    }

    ShowEx() {
        exList.Delete()
        if Exclude.Length
            exList.Add(Exclude)
    }

    SaveEx() {
        joined := ""
        for name in Exclude
            joined .= (A_Index > 1 ? "|" : "") name
        SetConf("Exclude", joined)
    }

    ; 지금 창이 떠 있는 프로그램의 실행 파일 이름으로 고르는 목록을 채운다
    FillRunning(*) {
        typed := exBox.Text
        names := Map()
        names.CaseSense := false
        for hwnd in WinGetList()
            try if hwnd != Entry.Hwnd && WinGetTitle(hwnd) != "" && !HasEx(exe := WinGetProcessName(hwnd))
                names[exe] := true
        found := []
        for exe in names
            found.Push(exe)
        exBox.Delete()
        if found.Length
            exBox.Add(found)
        exBox.Text := typed
    }

    AddEx(*) {
        SplitPath Trim(exBox.Text, " `t`""), &exe      ; 경로 복사로 붙은 따옴표는 뗀다
        if exe = ""
            return Say(T("exNeed"))
        if !InStr(exe, ".")
            exe .= ".exe"
        if !HasEx(exe) {
            Exclude.Push(exe)
            SaveEx()
            ShowEx()
        }
        exBox.Text := ""
        Say(T("exAdded", exe))
    }

    DelEx(*) {
        if !exList.Value
            return
        exe := Exclude.RemoveAt(exList.Value)
        SaveEx()
        ShowEx()
        Say(T("exRemoved", exe))
    }
}

; 0.35 처럼 초로 적은 시간 (끝의 0 은 뗀다)
SecText(ms) => RTrim(RTrim(Format("{:.2f}", ms / 1000), "0"), ".")

; 키 하나의 이름과 내용을 한 파일에 암호화해 둔다 (첫 줄 이름, 그 뒤 내용). id 는 vk50sc019 같은 키 번호.
; 옆에 먼저 써서 다시 읽어 본 뒤에 바꿔 넣는다. 쓰다가 실패해도 전에 저장해 둔 내용은 남는다.
SaveData(id, name, text) {
    whole := name "`n" text
    plain := Buffer(StrPut(whole, "UTF-8"), 0)
    StrPut(whole, plain, "UTF-8")
    blob := Crypt("CryptProtectData", plain, plain.Size - 1)
    DllCall("RtlZeroMemory", "Ptr", plain, "UPtr", plain.Size)
    if !blob
        return false
    path := DataDir "\" id ".dat", temp := path ".tmp"
    try {
        DirCreate DataDir              ; 켜져 있는 동안 폴더가 지워졌으면 다시 만든다
        f := FileOpen(temp, "w")
        f.RawWrite(blob)
        DllCall("FlushFileBuffers", "Ptr", f.Handle)    ; 바꿔 넣기 전에 디스크까지 적는다. 바로 뒤에 전원이 꺼져도 빈 파일로 바뀌지 않게
        f.Close()
        data := LoadFile(temp)
        if !(data && data.name == name && data.text == text)
            throw Error("verify")
        if !DllCall("MoveFileExW", "Str", temp, "Str", path, "UInt", 0x9)    ; 있던 파일을 한 번에 바꿔 넣는다
            throw Error("replace")
    } catch {
        try FileDelete temp
        return false
    }
    return true
}

; 읽지 못하면 0, 읽으면 {name, text}
LoadData(id) => LoadFile(DataDir "\" id ".dat")

; 그 자리(scn)에 저장된 파일을 지운다. keep 은 남길 것의 이름(id). 지우지 못한 것의 수를 돌려준다
DropFiles(scn, keep := "") {
    left := 0
    loop files DataDir "\vk??sc" Format("{:03X}", scn) ".dat" {
        if A_LoopFileName = keep ".dat" || !(A_LoopFileName ~= "i)^vk[0-9a-f]{2}sc[0-9a-f]{3}\.dat$")
            continue
        try FileDelete A_LoopFileFullPath
        left += !!FileExist(A_LoopFileFullPath)
    }
    return left
}

LoadFile(path) {
    try blob := FileRead(path, "RAW")
    catch
        return 0
    plain := blob.Size ? Crypt("CryptUnprotectData", blob, blob.Size) : 0
    if !plain
        return 0
    whole := StrGet(plain, plain.Size, "UTF-8")
    DllCall("RtlZeroMemory", "Ptr", plain, "UPtr", plain.Size)
    cut := InStr(whole, "`n")
    return cut ? {name: SubStr(whole, 1, cut - 1), text: SubStr(whole, cut + 1)} : 0
}

Crypt(func, data, size) {
    src := Buffer(A_PtrSize * 2, 0), dst := Buffer(A_PtrSize * 2, 0)
    NumPut("UInt", size, src, 0), NumPut("Ptr", data.Ptr, src, A_PtrSize)
    if !DllCall("Crypt32\" func, "Ptr", src, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 1, "Ptr", dst)
        return 0
    n := NumGet(dst, 0, "UInt"), p := NumGet(dst, A_PtrSize, "Ptr")
    out := Buffer(n)
    DllCall("RtlMoveMemory", "Ptr", out, "Ptr", p, "UPtr", n)
    DllCall("RtlZeroMemory", "Ptr", p, "UPtr", n)
    DllCall("LocalFree", "Ptr", p)
    return out
}
