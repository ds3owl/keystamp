; Keystamp 0.1.0 — 키마다 넣어 둔 내용을 두 가지 방법으로 써 넣는다. (MIT License, https://opensource.org/license/mit)
;  1) 고른 키를 누른 채, 내용을 넣어 둔 키를 누른다.
;  2) 글자를 치다 멈춘 뒤(IdleMs) 내용을 넣어 둔 키만 살짝 길게(HoldMs) 누른다. 짧게 치면 그 키의 평소 기능이다.
;
; 어느 키에 무엇을 넣을지, 누르고 있을 키가 무엇인지는 쓰는 사람이 설정 창에서 그 키를 직접 눌러 정한다.
; 글자, 숫자, 기호 키와 스페이스는 누르고 있을 키로 고를 수 없다.
; Fn 키는 고를 수 없다. Fn 은 키보드 안에서만 처리되어 윈도우에 신호가 오지 않는다.
; 내용은 윈도우 계정에 묶인 암호화(DPAPI)로만 저장하고, 클립보드를 쓰지 않는다.
; 키는 키 위치 번호(sc)로 잡으므로 한글 상태에서도 똑같이 작동한다.
#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
SetStoreCapsLockMode false
SendMode "Event"          ; 기본 방식은 보내는 동안 키 감시가 꺼져, 그때 뗀 키를 놓친다
SetKeyDelay 0, -1         ; 글자 사이를 아주 잠깐 쉰다. 전혀 쉬지 않으면 글자를 빠뜨리는 프로그램이 있다
A_MaxHotkeysPerInterval := 1000    ; 키를 누르고 있으면 반복 신호가 계속 오므로 경고 한도를 넉넉히 둔다

AppId := "Keystamp"   ; 프로그램 이름. 저장 폴더, 바로 가기, 그림 파일의 이름이기도 하다
IdleMs := 700       ; 마지막 글자를 친 뒤 이만큼 지나야 길게 누르기를 받는다 (평소 타자와 구분)
TapMs := 500        ; 고른 키를 이보다 짧게 눌렀다 떼면 그 키의 원래 기능을 한다
StaleMs := 5000     ; 고른 키를 뗀 신호를 놓쳤을 때, 이 시간 뒤에는 누르지 않은 것으로 본다
GoneMs := 2500      ; 누르고 있던 키의 신호가 이만큼 끊기면 뗀 것으로 본다 (뗀 신호를 놓쳤을 때)
Times := [200, 250, 300, 350, 400, 500, 600, 800, 1000]    ; 고를 수 있는 길게 누르는 시간
Games := "i)steamapps|Epic Games|Riot Games|mGBA|RetroArch|Dolphin|melonDS|EmuHawk|Ryujinx"    ; 길게 누르기를 받지 않을 프로그램

DataDir := EnvGet("LOCALAPPDATA") "\" AppId
Background := false ; 윈도우를 켤 때 자동으로 켜진 것인가. 그때는 설정 창을 띄우지 않는다
Custom := false     ; 저장 폴더를 따로 받았는가 (시험할 때). 그때는 진짜 시작프로그램 폴더를 건드리지 않는다
for arg in A_Args {
    if arg = "/background"
        Background := true
    else
        DataDir := arg, Custom := true
}
Packaged := IsPackaged()    ; Microsoft Store 판(MSIX 꾸러미)인가. 그때는 자동 시작을 꾸러미의 시작 작업으로 한다
if Packaged && StartedByWindows()
    Background := true
DirCreate DataDir
IniPath := DataDir "\settings.ini"
StartLink := (Custom ? DataDir : A_Startup) "\" AppId ".lnk"    ; 윈도우를 켤 때 자동으로 켜는 바로 가기
IconPath := A_ScriptDir "\" AppId ".ico"
; 윈도우의 '시작 앱' 설정이나 작업 관리자에서 꺼 둔 표시가 있는 곳
StartApproved := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder"
Conf(key, default := "") => IniRead(IniPath, "General", key, default)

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
    "lock", ["Windows 키 + L은 윈도우가 화면 잠금에 쓰므로, L은 길게 누르기로만 써집니다.",
        "Windows + L locks the screen, so L only works with long press."],
    "dropped", ["전에 고른 키는 이제 누르고 있을 키로 쓸 수 없어 풀었습니다. 다시 골라 주세요.",
        "The key chosen before can no longer be the key to hold. Please choose again."],
    "noItemKey", ["이 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.", "This key cannot hold text. Choose another key."],
    "modItem", ["Ctrl, Shift, Alt, Windows 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.",
        "Ctrl, Shift, Alt and Windows keys cannot hold text. Choose another key."],
    "trigItem", ["누르고 있을 키에는 넣을 수 없습니다. 다른 키를 골라 주세요.", "The key to hold cannot hold text. Choose another key."],
    "exists", ["{1}에는 이미 넣어 둔 내용이 있습니다. 저장하면 바뀝니다.", "{1} already has text. Saving will replace it."],
    "repeatItem", ["{1} 키는 원래 길게 누르면 반복되는 키입니다. 내용을 넣으면 길게 누를 때 반복 대신 내용이 써집니다.",
        "{1} normally repeats while held. With text on it, a long press types the text instead."],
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
TrigSeen := 0       ; 그 키의 신호를 마지막으로 받은 때
TrigUsed := false   ; 누르고 있는 동안 내용을 썼는가
KeyDropped := false ; 저장돼 있던 누르고 있을 키를 이제 쓸 수 없어 풀었는가
Holding := Map()    ; 내용을 쓴 뒤 아직 떼지 않은 키 → 그 키의 신호를 마지막으로 받은 때
Pending := ""       ; 길게 누르는지 기다리는 중인 키
PendSeen := 0       ; 그 키의 신호를 마지막으로 받은 때
Waiter := 0         ; 기다리는 중에 그 키를 떼면 부를 함수
Passing := Map()    ; 가로채지 않고 통과시킨 뒤 아직 눌려 있는 키 → 그 키의 신호를 마지막으로 받은 때
LastChar := 0       ; 마지막으로 글자를 친 때
Paused := false     ; 잠시 꺼 두었는가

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
A_TrayMenu.Add T("trayExit"), (*) => ExitApp()
A_TrayMenu.Default := T("traySet")
A_TrayMenu.ClickCount := 1             ; 트레이 그림을 한 번만 눌러도 설정 창이 열린다

if !Background      ; 직접 켰으면 설정 창을 연다. 이미 켜져 있을 때 다시 켜도 설정 창이 열린다
    ShowEntry()

; 잠시 끄기와 다시 켜기
TogglePause(*) {
    global Paused, TrigDown
    Paused := !Paused
    Suspend Paused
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
        IniWrite done ? "1" : "0", IniPath, "General", "AutoStart"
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
    IniWrite done ? "1" : "0", IniPath, "General", "AutoStart"
    return done
}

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
        IniWrite "0", IniPath, "General", "AutoStart"
        return
    }
    want := StartTarget(), target := "", args := ""
    try FileGetShortcut StartLink, &target, , &args
    if target != want[1] || args != want[2] {
        off := StartDisabled()         ; 바로 가기만 새 위치로 고치고, 윈도우 쪽에서 꺼 둔 것은 그대로 둔다
        saved := off ? RegRead(StartApproved, AppId ".lnk") : ""
        SetAutoStart(true)
        if off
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

; 시작 작업이 켜져 있는가 (2 = 켜짐, 4 = 조직 정책으로 켜짐)
TaskOn() {
    try {
        ComCall(8, StartTask(), "Int*", &state := 0)
        return state = 2 || state = 4
    }
    return false
}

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
    || (vk >= 0xBA && vk <= 0xC0) || (vk >= 0xDB && vk <= 0xDF) || vk = 0xE2 || (sc >= 0x47 && sc <= 0x53) || sc = 0x37

IsModifier(vk) => (vk >= 0x10 && vk <= 0x12) || (vk >= 0xA0 && vk <= 0xA5) || vk = 0x5B || vk = 0x5C

; Backspace, Tab, Enter, 스페이스, Delete, 이동 키, 소리 크기 키처럼 원래 길게 눌러 반복해 쓰는 키인가
Repeats(vk) => vk = 0x08 || vk = 0x09 || vk = 0x0D || vk = 0x20 || vk = 0x2E || (vk >= 0x21 && vk <= 0x28) || vk = 0xAE || vk = 0xAF

; 내용을 넣어 둔(또는 넣으려는) 키 하나
NewItem(vk, sc, name := "") => {id: Format("vk{:02X}sc{:03X}", vk, sc), sc: Format("SC{:03X}", sc), vk: vk, scn: sc,
    key: KeyName(vk, sc), name: name}

; 저장해 둔 키들을 읽어 지켜보기 시작한다
LoadItems() {
    loop files DataDir "\*.dat" {
        if !RegExMatch(A_LoopFileName, "i)^vk([0-9a-f]{2})sc([0-9a-f]{3})\.dat$", &m)
            continue
        item := NewItem(Integer("0x" m[1]), Integer("0x" m[2]))
        if !item.scn
            continue
        data := LoadData(item.id)
        item.name := data ? data.name : ""
        Items[item.sc] := item
        Watch(item.sc)
    }
}

; 키 하나를 지켜보기 시작하거나(on) 그만둔다.
; 누름에는 두 조건을 걸며, 먼저 만든 쪽(고른 키+이 키)이 앞선다.
; 뗌은 조건 없이 늘 지켜본다. 누름을 가로챈 뒤에 뗌을 지켜보기 시작하면, 그 사이에 뗀 신호를 놓친다.
; 뗌 쪽은 ~ 를 붙여 그 키의 평소 기능을 막지 않는다.
Watch(sc, on := true) {
    static made := Map()
    if !on && !made.Has(sc)
        return
    HotIf Ready
    if made.Has(sc)
        Hotkey "*" sc, on ? "On" : "Off"
    else
        Hotkey "*" sc, OnCombo.Bind(sc)
    HotIf CanHold
    if made.Has(sc)
        Hotkey "*" sc, on ? "On" : "Off"
    else
        Hotkey "*" sc, OnLetter.Bind(sc)
    HotIf
    if made.Has(sc)
        Hotkey "~*" sc " up", on ? "On" : "Off"
    else
        Hotkey "~*" sc " up", KeyUp.Bind(sc)
    made[sc] := true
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
    global Trigger, TrigHot, TrigVK, TrigSC, TrigKeys, TrigMod, TrigName, TrigMask, TrigDown, KeyDropped
    static mods := Map(0xA0, "LShift", 0xA1, "RShift", 0xA2, "LControl", 0xA3, "RControl",
        0xA4, "LAlt", 0xA5, "RAlt", 0x5B, "LWin", 0x5C, "RWin")
    if !RegExMatch(spec, "i)^vk([0-9a-f]{1,2})sc([0-9a-f]{1,3})$", &m)
        return false
    vk := Integer("0x" m[1]), sc := Integer("0x" m[2])
    if TriggerProblem(vk, sc) != ""
        return false
    hot := sc ? Format("SC{:03X}", sc) : Format("vk{:02X}", vk)
    HotIf
    for name in TrigKeys
        Hotkey name, "Off"
    Trigger := Format("vk{:02X}sc{:03X}", vk, sc), TrigHot := hot, TrigVK := vk, TrigSC := sc, TrigDown := false
    TrigMod := mods.Has(vk), TrigName := TrigMod ? mods[vk] : ""
    TrigMask := vk = 0x5B || vk = 0x5C || vk = 0xA4 || vk = 0xA5
    ; Ctrl 같은 키는 원래 기능을 살려 둔 채(~) 누름과 뗌만 지켜본다. 그 밖의 키는 직접 잡아 둔다.
    key := TrigMod ? "~*" TrigName : "*" hot
    TrigKeys := [key, key " up"]
    Hotkey key, TriggerDown, "On"
    Hotkey key " up", TriggerUp, "On"
    KeyDropped := false
    if save
        IniWrite Trigger, IniPath, "General", "Key"
    return true
}

KeyLabel() => KeyName(TrigVK, TrigSC)

; Windows 키 + L 은 윈도우가 화면 잠금으로 먼저 가져가서 가로챌 수 없다. 그 조합이 되는 키(vk)인가.
LockClash(vk) => vk = 0x4C && (TrigVK = 0x5B || TrigVK = 0x5C)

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
    global TrigDown, TrigAt, TrigSeen, TrigUsed
    fresh := !TrigDown || A_TickCount - TrigSeen > StaleMs
    TrigSeen := A_TickCount
    if fresh
        TrigDown := true, TrigAt := A_TickCount, TrigUsed := false
}

TriggerUp(*) {
    global TrigDown
    if !TrigDown
        return
    TrigDown := false
    if !TrigMod && !TrigUsed && A_TickCount - TrigAt < TapMs
        Send "{Blind}{" Trigger "}"    ; 짧게 눌렀다 뗀 것 → 그 키의 원래 기능
}

TriggerHeld() {
    global TrigDown, TrigSeen
    if TrigDown && A_TickCount - TrigSeen > StaleMs {
        ; 신호가 오래 없었다. Ctrl 같은 키는 다른 키를 눌렀다 떼면 반복 신호가 끊기므로, 실제로 누르고 있는지 본다.
        ; 키보드에서 받은 상태와 윈도우가 아는 상태가 둘 다 '눌림'일 때만 누르는 중으로 본다.
        ; (화면 잠금이나 관리자 창에서 뗀 신호는 한쪽에만 남는다.) 그 밖에는 뗀 신호를 놓친 것으로 본다.
        if TrigMod && GetKeyState(TrigName, "P") && GetKeyState(TrigName)
            TrigSeen := A_TickCount
        else
            TrigDown := false
    }
    return TrigDown
}

; 내용을 넣어 둔 키를 가로챌 때: 고른 키를 누르고 있거나, 내용을 쓴 그 키를 아직 떼지 않았을 때
Ready(name) {
    sc := SubStr(name, 2)
    if Holding.Has(sc) {
        Holding[sc] := A_TickCount     ; 누르고 있는 동안 오는 반복 신호. 계속 막아 둔다
        return true
    }
    return TriggerHeld() && sc != Pending
}

OnCombo(sc, *) {
    global TrigUsed, TrigSeen
    if Holding.Has(sc) || !Items.Has(sc)
        return                         ; 누르고 있는 동안 오는 반복 신호는 버린다
    Holding[sc] := A_TickCount
    TrigUsed := true, TrigSeen := A_TickCount
    SetTimer Sweep, 300
    Mask()
    lift := TrigMod && GetKeyState(TrigName)
    if lift                            ; Ctrl 을 누른 채 치던 한글을 확정하면 그 글자를 버리는 프로그램이 있어, 먼저 뗀 상태로 만든다
        Send "{Blind}{" TrigName " up}"
    TypeItem(Items[sc])
    if lift && GetKeyState(TrigName, "P")
        Send "{Blind}{" TrigName " down}"
    Mask()
}

; 내용을 넣어 둔 키를 뗌
KeyUp(sc, *) {
    if Holding.Has(sc)
        Holding.Delete(sc)
    if Pending = sc && Waiter
        Waiter()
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
    if vk = 0x20 || (vk >= 0x30 && vk <= 0x5A) || (vk >= 0x60 && vk <= 0x6F) || (vk >= 0xBA && vk <= 0xE2)
        LastChar := A_TickCount
}

NoteUp(hook, vk, sc) {
    key := Format("SC{:03X}", sc)
    if Passing.Has(key)
        Passing.Delete(key)
}

; 길게 누르기를 받을 때: 켜 두었고, 타자 중이 아니고, Ctrl 같은 키를 누르지 않았고, 빼 둔 프로그램이 아닐 때
CanHold(name) {
    global PendSeen
    sc := SubStr(name, 2)
    if Pending != "" {
        if sc != Pending
            return false               ; 다른 키는 그대로 둔다
        PendSeen := A_TickCount        ; 기다리는 키의 반복 신호. 계속 막아 둔다
        return true
    }
    if !LongPress
        return false
    if Passing.Has(sc) && A_TickCount - Passing[sc] < GoneMs
        return false                   ; 타자 중이라 통과시킨 키를 계속 누르고 있을 때 오는 반복 신호
    for key in ["Shift", "Ctrl", "Alt", "LWin", "RWin"]
        if GetKeyState(key)
            return false
    return A_TickCount - LastChar >= IdleMs && !Excluded()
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
        if WinGetStyle(hwnd) & 0xC00000 || WinGetClass(hwnd) ~= "^(Progman|WorkerW)$"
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

OnLetter(sc, *) {
    global Pending, PendSeen, Waiter, LastChar
    released := false
    wait := InputHook("L0 I1 T" HoldMs / 1000)
    wait.KeyOpt("{All}", "ES")
    wait.KeyOpt("{LShift}{RShift}{LCtrl}{RCtrl}{LAlt}{RAlt}{LWin}{RWin}{CapsLock}", "-E -S")
    Pending := sc, PendSeen := A_TickCount, Waiter := Up
    wait.Start()
    wait.Wait()
    if wait.EndReason = "Timeout" && !released && Items.Has(sc) {
        TypeItem(Items[sc])
        PendSeen := A_TickCount
        while !released && A_TickCount - PendSeen < GoneMs    ; 뗄 때까지 막아 둔다. 뗀 신호를 놓쳐도 반복 신호가 끊기면 푼다
            Sleep 10
    } else {
        TapKey(sc)                      ; 짧게 친 것 → 그 키의 원래 기능
        if wait.EndReason = "EndKey"    ; 그 사이 누른 다음 키를 순서대로 잇는다
            Send "{Blind}{" Format("vk{:x}sc{:x}", GetKeyVK(wait.EndKey), GetKeySC(wait.EndKey)) "}"
        LastChar := A_TickCount
    }
    Waiter := 0, Pending := ""

    Up(*) {
        released := true
        wait.Stop()
    }
}

; 짧게 친 키를 원래대로 보낸다. 숫자판은 같은 자리가 NumLock 에 따라 두 키로 갈리므로 맞는 쪽을 고른다.
TapKey(sc, numLock := GetKeyState("NumLock", "T")) {
    static pad := Map(0x47, 0x67, 0x48, 0x68, 0x49, 0x69, 0x4B, 0x64, 0x4C, 0x65, 0x4D, 0x66,
        0x4F, 0x61, 0x50, 0x62, 0x51, 0x63, 0x52, 0x60, 0x53, 0x6E)
    n := Integer("0x" SubStr(sc, 3))
    if pad.Has(n) && numLock
        Send "{" Format("vk{:02X}", pad[n]) sc "}"
    else
        Send "{" sc "}"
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
}

; 치던 한글이 내용 뒤로 밀리지 않게 먼저 확정한다 (한글 모드를 잠깐 껐다가 되돌림)
FinishHangul() {
    try {
        ime := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", WinExist("A"), "Ptr")
        mode := ime ? SendMessage(0x283, 1, 0, , ime) : 0
        if mode & 1 {
            SendMessage 0x283, 2, mode & ~1, , ime
            SendMessage 0x283, 2, mode, , ime
            Sleep 40
        }
    }
}

; 설정 창을 연다. 이미 만들어 둔 창이 있으면 그대로 다시 보여 준다 (치던 내용을 지우지 않는다).
; unread 는 저장된 내용을 읽지 못해 다시 넣어야 하는 키.
ShowEntry(unread := 0) {
    if !Entry
        BuildEntry()
    if unread
        Api["unread"](unread)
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
    note := Entry.AddText("xs w340 h34 y+6", T(KeyDropped ? "dropped" : "fn"))
    Entry.SetFont("s10 c1A1A1A w600")
    Entry.AddText("xs w340 y+14", T("itemsTitle"))
    Entry.SetFont("s9 c767676 w400")
    tip := Entry.AddText("xs w340 h34 y+2", Hint())
    Entry.SetFont("s10 c1A1A1A w400")
    list := Entry.AddListView("xs w340 r4 y+6 -Multi NoSortHdr", [T("colKey"), T("colName")])
    list.ModifyCol(1, 100), list.ModifyCol(2, 218)
    list.OnEvent("ItemSelect", (lv, row, on) => on && row <= rows.Length && Choose(rows[row]))
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+12", T("itemKey"))
    Entry.SetFont("s11 c1A1A1A w400")
    curText := Entry.AddText("xs w220 h30 y+4 +0x200", T("none"))
    Entry.SetFont("s10 w400")
    itemBtn := Entry.AddButton("x+10 yp w110 h30", T("pick"))
    itemBtn.OnEvent("Click", PickItem)
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+8", T("name"))
    Entry.SetFont("s11 c1A1A1A w400")
    nameBox := Entry.AddEdit("xs w340 y+4")
    SendMessage 0x1501, 1, StrPtr(T("namePh")), nameBox
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+10", T("text"))
    Entry.SetFont("s11 c1A1A1A w400")
    box := Entry.AddEdit("xs w340 y+4")
    Entry.SetFont("s10 w400")
    Entry.AddButton("xs w225 h36 y+16 Default", T("save")).OnEvent("Click", Save)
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
    auto.Value := Packaged ? TaskOn() : Conf("AutoStart") = "1" && !!FileExist(StartLink) && !StartDisabled()
    auto.OnEvent("Click", AutoClick)
    AutoClick(*) {
        want := auto.Value
        auto.Value := SetAutoStart(want)
        Say(T(auto.Value ? "autoOn" : Packaged && want ? "autoWin" : "autoOff"))
    }
    Entry.AddText("xs w340 h1 y+12 BackgroundE5E5EA")
    Entry.SetFont("s9 c767676 w400")
    Entry.AddText("xs w340 y+10", T("noteAdmin"))
    Entry.AddText("xs w340 y+6", T("noteAccount"))

    tabs.UseTab()
    tabs.GetPos(&tx, &ty, &tw, &th)
    status := Entry.AddText("x" tx " y" ty + th + 8 " w" tw " h34", "")
    ; 창을 닫으면 치다 만 내용을 창에 남기지 않는다 (내리기만 하면 그대로 둔다)
    Entry.OnEvent("Close", (*) => (Reset(), Say("")))
    Entry.OnEvent("Escape", (g) => (Reset(), Say(""), g.Hide()))
    Fill()
    ShowEx()
    Api := Map("unread", Unread, "refresh", Refresh)

    Say(msg) => status.Text := msg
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
        name := Trim(nameBox.Value), text := Trim(box.Value)
        if !cur
            return Say(T("needKey"))
        if cur.sc = TrigHot
            return Say(T("trigSave"))
        old := Saved()
        if text = "" {                 ; 내용을 비워 두면 이름만 바꾼다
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
        if old && old.id != item.id    ; 같은 자리의 키가 다른 번호로 저장돼 있었으면 옛 파일을 치운다
            try FileDelete DataDir "\" old.id ".dat"
        Items[item.sc] := item
        Watch(item.sc)
        Reset()
        Say(T("saved", item.key) (LockClash(item.vk) ? " " T("lock") : ""))
    }

    Remove(*) {
        item := Saved()
        if !item
            return
        Entry.Opt("+OwnDialogs")
        if MsgBox(T("askDelete", item.key), AppId, "YesNo Icon? Default2") != "Yes"
            return
        try FileDelete DataDir "\" item.id ".dat"
        if FileExist(DataDir "\" item.id ".dat")
            return Say(T("delFail", item.key))
        Items.Delete(item.sc)
        Watch(item.sc, false)
        Reset()
        Say(T("deleted", item.key))
    }

    ; 눌렀다 뗀 키 하나를 받는다. 받으면 [키 번호, 위치 번호], 그만두면 "quit", 두 키를 함께 누르면 "combo",
    ; 10초 동안 신호가 없으면 "none". 뗄 때 정하므로 Alt+Tab 처럼 함께 누르는 키는 고른 키가 되지 않는다.
    Capture(btn) {
        capturing := true
        first := 0, quit := false, combo := false, hwnd := Entry.Hwnd
        skip := Map()                  ; 고르기를 시작할 때 이미 눌려 있던 키 (단추를 누른 Enter 등)
        for sc, seen in Passing
            if A_TickCount - seen < GoneMs
                skip[sc] := true
        btn.Enabled := false, btn.Text := T("pickBusy")
        Suspend true                   ; 지금 쓰는 키도 다시 고를 수 있게 단축키를 잠시 끈다
        ih := InputHook("L0 T10")
        ih.KeyOpt("{All}", "NS")
        ih.OnKeyDown := Down
        ih.OnKeyUp := Up
        ih.Start()
        SetTimer Away, 100
        ih.Wait()
        SetTimer Away, 0
        Suspend Paused
        capturing := false
        try btn.Text := T("pick"), btn.Enabled := true
        return quit ? "quit" : combo ? "combo" : first ? first : "none"

        Down(hook, vk, sc) {
            if sc = 0x21D || skip.Has(Format("SC{:03X}", sc))    ; 0x21D 는 AltGr 을 누를 때 윈도우가 끼워 넣는 가짜 Ctrl
                return
            if vk = 0x1B
                quit := true, hook.Stop()
            else if !first
                first := [vk, sc]
            else if first[1] != vk || first[2] != sc
                combo := true, hook.Stop()
        }

        Up(hook, vk, sc) {
            key := Format("SC{:03X}", sc)
            if skip.Has(key)
                skip.Delete(key)
            else if first && first[1] = vk && first[2] = sc
                hook.Stop()
        }

        ; 창을 닫거나 내리거나 다른 창으로 넘어가면 그만둔다.
        ; 안 그러면 그 뒤 다른 곳에서 처음 누른 키가 삼켜지고 고른 키가 된다.
        Away() {
            if !WinActive(hwnd)
                quit := true, ih.Stop()
        }
    }

    ; 누르고 있을 키를 고른다
    PickKey(*) {
        if capturing
            return
        note.Text := T("pickHold")
        got := Capture(pick)
        msg := T("fn")
        if !IsObject(got)
            msg := got = "none" ? T("noSignal") " " T("fn") : got = "combo" ? T("oneKey") : T("fn")
        else if (msg := TriggerProblem(got[1], got[2])) = "" {
            if !SetTrigger(Format("vk{:02X}sc{:03X}", got[1], got[2]))
                msg := T("badKey")
            else {
                msg := Repeats(got[1]) ? T("holdRepeat", KeyLabel()) : T("fn")
                for sc, item in Items
                    if LockClash(item.vk)
                        msg := T("lock")
            }
        }
        try {
            note.Text := msg
            Refresh()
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
            if !IsObject(got)
                return Say(got = "none" ? T("noSignal") " " T("fn") : got = "combo" ? T("oneKey") : "")
            vk := got[1], sc := got[2]
            if !sc
                return Say(T("noItemKey"))
            if IsModifier(vk)
                return Say(T("modItem"))
            if Format("SC{:03X}", sc) = TrigHot
                return Say(T("trigItem"))
            Choose(Items.Get(Format("SC{:03X}", sc), NewItem(vk, sc)))
            Say(Saved() ? T("exists", cur.key) : LongPress && Repeats(vk) ? T("repeatItem", cur.key) : "")
            nameBox.Focus()
        }
    }

    ; 넣어 둔 키만 길게 눌러서 쓰기를 켜거나 끈다
    SetLong(*) {
        global LongPress
        LongPress := !!long.Value
        IniWrite LongPress ? "1" : "0", IniPath, "General", "LongPress"
        time.Enabled := LongPress
        Refresh()
        Say(T(LongPress ? "longOn" : "longOff"))
    }

    SetTime(*) {
        global HoldMs
        HoldMs := Times[time.Value]
        IniWrite HoldMs, IniPath, "General", "HoldMs"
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
        IniWrite joined, IniPath, "General", "Exclude"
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
        SplitPath Trim(exBox.Text), &exe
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
        f := FileOpen(temp, "w")
        f.RawWrite(blob)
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
