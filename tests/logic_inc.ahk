; 시험용. /include 로 본 스크립트 앞에 끼운다.
; 키를 실제로 보내지 않고 보낼 것을 파일에 적은 뒤, 키를 눌렀을 때 불리는 함수들을 직접 불러 본다.
T_Out := EnvGet("QI_TEST_OUT")
T_Reg := "HKCU\Software\KeystampTest" DllCall("GetCurrentProcessId", "UInt")    ; 여럿을 함께 돌려도 겹치지 않는 시험용 레지스트리 자리
Send(keys) => T_Log("Send|" keys)
SendText(text) => T_Log("SendText|" text)
; 키가 눌려 있는지는 시험이 정해 둔 값으로 답한다. "LWin" = 윈도우가 아는 상태, "LWin|P" = 키보드에서 받은 상태. 정해 두지 않은 키는 뗀 것.
T_Keys := Map()
GetKeyState(key, mode := "") => T_Keys.Get(mode = "" ? key : key "|" mode, 0)
OnError T_Error
OnMessage 0x5555, (*) => T_Up("SC002")      ; 줄에 서 있는 '뗀 신호'를 흉내 낸다
OnMessage 0x5556, (*) => (T_Keys[TrigName] := 0, T_Release())      ; 줄에 서 있는 '고른 키를 뗀 신호'
SetTimer T_Run, -1500

T_Error(err, mode) {
    try T_Log("ERROR|" err.Message "|" err.What "|" err.Line)
    return 1
}

; 기록 파일에 한 줄 적는다. 시험이 그 파일을 읽는 순간과 겹쳐도 써지게 공유 모드로 열고, 그래도 안 되면 잠깐 뒤에 다시 한다.
; 어떤 경우에도 오류를 내지 않는다. 여기서 오류가 나면 AutoHotkey 의 오류 창이 쓰는 사람의 화면에 뜬다.
T_Log(line) {
    loop 100 {
        try {
            f := FileOpen(T_Out, "a", "UTF-8-RAW")
            f.Write(line "`n")
            f.Close()
            return
        }
        Sleep 15
    }
}
T_Mark(tag) => T_Log("MARK|" tag)
T_Val(name, value) => T_Log("VAL|" name "|" value)

; 키 신호를 받았을 때 불리는 함수를 불러 본다. 그런 함수는 Critical 을 켜는데, 실제로는 신호마다 따로 도는 것이라 끝나면 풀린다.
; 여기서는 시험이 직접 부르므로 다시 꺼 준다. 안 그러면 시험이 기다리는 동안 타이머가 돌지 못한다.
T_Do(fn, args*) {
    r := fn(args*)
    Critical T_Crit
    return r
}
; 잇달아 오는 키 신호를 흉내 낼 때 켠다. 켜 둔 동안에는 타이머가 끼어들지 못한다 (신호 사이에 틈이 없는 것과 같다).
T_Crit := "Off"
T_Together(on) {
    global T_Crit := on ? "On" : "Off"
    Critical T_Crit
}
T_Up(sc) => T_Do(KeyUp, sc, "")

; 누르고 있을 키를 누르거나 뗀 것으로 해 둔다 (Ctrl 같은 키일 때는 키 상태도 함께)
T_Hold(on) {
    if TrigMod
        T_Keys[TrigName] := on, T_Keys[TrigName "|P"] := on
    on ? T_Do(TriggerDown) : T_Release()
    if on
        T_Ago(1000)                         ; 고른 키를 누른 지 1초 지난 것으로 (시험은 틈 없이 부르므로, 안 그러면 한꺼번에 보낸 단축키로 본다)
}

; 고른 키를 누른 지 ms 밀리초 지난 것으로 해 둔다
T_Ago(ms) {
    global TrigClock := ClockMs() - ms
}

; 고른 키를 뗀 것으로 처리한다. 뗀 조금 뒤에 도는 뒷정리(Unstick)는 기다리지 않고 바로 돌린다 (적히는 순서가 늘 같게)
T_Release() {
    T_Do(TriggerUp)
    SetTimer Unstick, 0
    if TrigMod
        T_Do(Unstick)
}

; 고른 키의 누름 처리(TriggerDown)를 거치지 않고, 누르고 있는 상태로만 해 둔다
T_HeldOnly(on) {
    global TrigDown, TrigSeen
    if TrigMod
        T_Keys[TrigName] := on, T_Keys[TrigName "|P"] := on
    TrigDown := on, TrigSeen := A_TickCount
}

; 메뉴가 열려 있는 동안 불린다 (윈도우의 타이머. 스크립트의 타이머는 그동안 돌지 않는다). 그때의 상태를 적고 메뉴를 닫는다.
T_MenuMode := 0
T_InMenu(hwnd, msg, id, time) {
    static early := 0
    if !InMenu() && ++early < 150      ; PC 가 바쁘면 메뉴가 열리기 전에 불린다. 그때 적고 닫으면 뒤늦게 열린 메뉴를 닫을 것이 없어 시험이 멈춘다
        return                         ; 열릴 때까지 다음 번(0.2초 뒤)을 기다린다. 30초가 지나도 열리지 않으면 그대로 적는다
    early := 0
    DllCall("KillTimer", "Ptr", A_ScriptHwnd, "UPtr", 77)
    if T_MenuMode = 1 {
        T_Val("in-menu", InMenu() "|" Pending "|" PendLong "|" IsObject(Grab))
        T_Val("repeat-in-menu", CanHold("*SC002"))  ; 막아 둔 키의 반복 신호는 계속 막는다
    } else {
        T_Val("canhold-in-menu", CanHold("*SC002")) ; 메뉴가 열린 동안에는 새로 가로채지 않는다
        SawUp("~*SC019 up")                          ; 내용을 쓴 키를 메뉴가 열려 있는 동안 뗌. 그 자리에서 풀린다
        T_Val("holding-in-menu", Holding.Has("SC019"))
        T_HeldOnly(true)
        T_Val("ready-in-menu", Ready("*SC019"))
        T_HeldOnly(false)
        if !TrigMod {
            T_HeldOnly(true), TrigTake()
            T_Val("trigger-in-menu", TrigLetUp() "|" TrigDown)  ; 메뉴가 열려 있는 동안 고른 키를 뗌. 누른 표시가 남지 않는다
        }
    }
    DllCall("EndMenu")
}
T_Menu(mode) {
    global T_MenuMode := mode
    static tick := CallbackCreate(T_InMenu)
    DllCall("SetTimer", "Ptr", A_ScriptHwnd, "UPtr", 77, "UInt", 200, "Ptr", tick)
    A_TrayMenu.Show(10, 10)
}

T_Run() {
    global TrigDown, TrigSeen, LastChar, LongPress, Custom, StartApproved, PendWin, Lifted
    T_Val("start", Trigger "|" Items.Count "|" TrigMod "|" TrigMask)
    T_Mark("combo")                         ; 고른 키를 누른 채 넣어 둔 키(P)를 누름
    T_Hold(true)
    T_Val("held", TriggerHeld())
    T_Val("ready", Ready("*SC019"))
    OnCombo("SC019", "*SC019")
    T_Val("holding", Holding.Has("SC019") "|" Marked)
    T_Mark("combo-repeat")                  ; 누르고 있는 동안 오는 반복 신호
    OnCombo("SC019", "*SC019")
    T_Mark("combo-unknown")                 ; 넣어 둔 것이 없는 키
    OnCombo("SC030", "*SC030")
    T_Mark("up-after-use")                  ; 내용을 쓴 뒤 고른 키를 먼저 뗌. 넣어 둔 키는 뗄 때까지 막아 둔다
    T_Hold(false)
    T_Val("down-after-up", TrigDown "|" Marked)
    T_Val("ready-while-holding", Ready("*SC019"))
    T_Val("ready-other", Ready("*SC002"))
    T_Up("SC019")
    T_Val("ready-after-keyup", Ready("*SC019"))
    T_Mark("tap")                           ; 고른 키만 짧게 눌렀다 뗌
    T_Hold(true)
    T_Hold(false)
    T_Mark("missed-up")                     ; Ctrl 같은 키를 관리자 창에서 떼어 뗀 신호를 놓침. 윈도우는 뗀 것으로 안다
    T_Hold(true)
    if TrigMod
        T_Keys[TrigName] := 0
    T_Val("held-fresh", TriggerHeld())      ; 방금 누른 것은 그대로 믿는다
    TrigSeen := A_TickCount - GraceMs - 50
    T_Val("held-later", TriggerHeld())      ; 조금 지나면 Ctrl 같은 키는 누르는 중으로 보지 않는다
    T_Val("ready-later", Ready("*SC019"))
    T_Hold(false)
    T_Mark("altgr")                         ; AltGr 을 누르면 끼어드는 왼쪽 Ctrl 은 왼쪽 Ctrl 을 누르고 있는 것이 아니다
    T_Hold(true)
    T_Keys["RAlt|P"] := 1
    AltGrSeen[ActiveLayout()] := true       ; AltGr 이 있는 자판
    T_Val("held-altgr", TriggerHeld())
    AltGrSeen[ActiveLayout()] := false      ; AltGr 이 없는 자판 (오른쪽 Alt 는 그냥 Alt)
    T_Val("held-ralt", TriggerHeld())
    AltGrSeen.Clear()
    T_Keys["RAlt|P"] := 0
    T_Hold(false)
    T_Mark("stale")                         ; 뗀 신호를 놓친 채 오래 지남
    TrigDown := true, TrigSeen := A_TickCount - StaleMs - 1000
    T_Val("stale-held", TriggerHeld())
    T_Mark("unreadable")                    ; 저장 파일을 읽지 못하는 키(2)
    T_Hold(true)
    OnCombo("SC003", "*SC003")
    T_Hold(false)
    T_Up("SC003")
    T_Val("entry-open", IsObject(Entry) && DllCall("IsWindowVisible", "Ptr", Entry.Hwnd))
    T_Mark("canhold")                       ; 길게 누르기를 받지 않을 때
    LastChar := A_TickCount
    T_Val("canhold-typing", CanHold("*SC002"))
    LastChar := 0
    Passing["SC002"] := A_TickCount         ; 통과시킨 키를 아직 누르고 있음
    T_Val("canhold-passing", CanHold("*SC002"))
    Passing.Delete("SC002")
    LongPress := false                      ; 길게 누르기를 꺼 둠
    T_Val("canhold-off", CanHold("*SC002"))
    LongPress := true
    T_Keys["LShift"] := 1                   ; Shift 를 누른 채
    T_Val("canhold-shift", CanHold("*SC002"))
    T_Keys["LShift"] := 0
    T_Val("idle", Pending "|" IsObject(Grab))
    T_Mark("long")                          ; 넣어 둔 키(1)만 길게 누르고 0.6초 뒤에 뗌
    T_Val("canhold", CanHold("*SC002"))     ; 받는다. 그 자리에서 기다리기 시작한다
    T_Val("waiting", Pending "|" PendLong "|" IsObject(Grab))
    T_Val("canhold-repeat", CanHold("*SC002"))   ; 누르고 있어서 오는 반복 신호도 막는다
    T_Val("canhold-other", CanHold("*SC019"))    ; 다른 키는 여기서 막지 않는다 (받아 두는 쪽으로 간다)
    Sleep 600
    T_Val("typed", Pending "|" PendLong "|" IsObject(Grab))
    T_Val("canhold-held", CanHold("*SC002"))     ; 써진 뒤에도 뗄 때까지 반복 신호를 막는다
    T_Up("SC002")
    T_Val("pending", Pending)
    T_Mark("short")                         ; 0.1초 만에 뗌
    LastChar := 0, CanHold("*SC002")
    Sleep 100
    T_Together(true)
    T_Up("SC002")
    T_Val("pending", Pending "|" IsObject(Grab))     ; 뗀 직후에는 잠깐 더 받아 둔다
    LastChar := 0
    T_Val("canhold-grabbing", CanHold("*SC002"))     ; 받아 두는 동안은 타자 중으로 본다
    T_Together(false)
    Sleep 200
    T_Val("grab-ended", IsObject(Grab))
    T_Mark("roll")                          ; 넣어 둔 키(1)를 누른 채 다른 키(A)를 겹쳐 침. 먼저 누른 키가 먼저 나간다
    LastChar := 0, CanHold("*SC002")
    T_Together(true)
    T_Do(GrabDown, Grab, 0x41, 0x1E)
    T_Val("pending", Pending "|" Passing.Has("SC01E"))
    T_Do(GrabUp, Grab, 0x41, 0x1E)
    T_Do(GrabUp, Grab, 0x42, 0x30)          ; 누름을 받아 두지 않은 키의 뗌은 다시 보내지 않는다
    T_Up("SC002")
    T_Val("passing", Passing.Has("SC01E"))
    T_Together(false)
    Sleep 200
    T_Mark("shift-letter")                  ; 기다리는 동안 Shift 를 누르고 글자를 침. Shift 가 글자보다 먼저 다시 눌린다
    LastChar := 0, CanHold("*SC002")
    T_Together(true)
    T_Do(GrabDown, Grab, 0xA0, 0x2A)
    T_Val("buffered", Buf.Length "|" Pending)   ; Shift 만으로는 아직 정하지 않는다
    T_Do(GrabDown, Grab, 0x41, 0x1E)
    T_Do(GrabUp, Grab, 0x41, 0x1E)
    T_Do(GrabUp, Grab, 0xA0, 0x2A)
    T_Up("SC002")
    T_Together(false)
    Sleep 200
    T_Mark("shift-long")                    ; 기다리는 동안 Shift 만 누르고 있음. 길게 누른 것으로 써지고 그 뒤에 Shift 가 다시 눌린다
    LastChar := 0, CanHold("*SC002")
    T_Do(GrabDown, Grab, 0xA0, 0x2A)
    Sleep 600
    T_Val("typed", Pending "|" PendLong)
    T_Up("SC002")
    T_Mark("packet")                        ; 다른 프로그램이 글자를 직접 보내는 신호 (키 번호 E7)
    LastChar := 0, CanHold("*SC002")
    T_Do(GrabDown, Grab, 0xE7, 0)
    T_Do(GrabChar, Grab, "가")
    T_Do(GrabChar, Grab, "x")               ; 보통 키가 만든 글자는 그 키의 누름으로 이미 받았으므로 버린다
    T_Up("SC002")
    Sleep 200
    T_Mark("combo-while-waiting")           ; 기다리는 동안 고른 키와 함께 다른 넣어 둔 키(P)를 누름. 먼저 누른 키가 먼저 나간다
    LastChar := 0, CanHold("*SC002")
    T_Hold(true)
    T_Do(OnCombo, "SC019", "*SC019")
    T_Val("pending", Pending)
    T_Hold(false)
    T_Up("SC019"), T_Up("SC002")
    Sleep 200
    T_Mark("pause-while-waiting")           ; 기다리는 동안 잠시 끄기. 막아 둔 키는 짧게 친 것으로 보낸다
    LastChar := 0, CanHold("*SC002")
    T_Do(TogglePause)
    T_Val("paused", Paused "|" Pending)
    T_Do(TogglePause)
    Sleep 200
    T_Mark("long-no-up")                    ; 길게 눌렀는데 뗀 신호를 놓침
    LastChar := 0, CanHold("*SC002")
    Sleep 600
    T_Val("held", Pending "|" PendLong)
    Sleep GoneMs + 300
    T_Val("gave-up", Pending "|" PendLong)
    T_Mark("late-up")                       ; 시간이 다 되기 전에 뗐는데, 뗀 것을 처리하기 전에 시간이 됐다. 짧게 친 것이다
    LastChar := 0, CanHold("*SC002")
    T_Together(true)
    SawUp("~*SC002 up")
    T_Do(HoldDue)
    T_Val("pending", Pending "|" PendLong)
    T_Up("SC002")
    T_Together(false)
    Sleep 200
    T_Mark("queued-up")                     ; 뗀 신호가 줄에 서 있는 채로 시간이 됐다. 그 신호부터 처리한다
    LastChar := 0, CanHold("*SC002")
    T_Together(true)
    DllCall("PostMessage", "Ptr", A_ScriptHwnd, "UInt", 0x5555, "Ptr", 0, "Ptr", 0)
    T_Do(HoldDue)
    T_Val("pending", Pending "|" PendLong)
    T_Together(false)
    Sleep 200
    T_Mark("lost-up")                       ; 뗀 신호를 받지 못했지만, 키보드로 직접 누른 키가 지금은 눌려 있지 않다. 짧게 친 것이다
    T_Keys["SC002|P"] := 1
    LastChar := 0, CanHold("*SC002")
    T_Keys["SC002|P"] := 0
    Sleep 600
    T_Val("pending", Pending "|" PendLong)
    T_Mark("held-phys")                     ; 키보드로 직접 누른 키를 끝까지 누르고 있다. 길게 누른 것이다
    T_Keys["SC002|P"] := 1
    LastChar := 0, CanHold("*SC002")
    Sleep 600
    T_Val("typed", Pending "|" PendLong)
    T_Keys["SC002|P"] := 0
    T_Up("SC002")
    Sleep 200
    T_Mark("window-changed")                ; 기다리는 동안 앞에 있는 창이 바뀌었다. 내용을 쓰지 않는다
    LastChar := 0, CanHold("*SC002")
    PendWin := -1
    Sleep 600
    T_Val("pending", Pending "|" PendLong)
    LastChar := 0
    T_Val("repeat-after-change", Passing.Has("SC002") "|" CanHold("*SC002"))   ; 아직 누르고 있어서 오는 반복 신호는 새로 받지 않는다
    Passing.Delete("SC002")
    T_Mark("up-seen-only")                  ; 길게 눌러 내용을 쓴 뒤 뗐는데, 뗀 것을 처리하는 함수가 불리지 않았다 (메뉴가 열려 있던 경우). 곧 풀린다
    LastChar := 0, CanHold("*SC002")
    Sleep 600
    SawUp("~*SC002 up")
    Sleep 250
    T_Val("released", Pending "|" PendLong)
    T_Mark("trigger-while-waiting")         ; 기다리는 동안 고른 키를 누름. Ctrl 같은 키가 아니면 먼저 누른 키부터 짧게 친 것으로 보낸다
    LastChar := 0, CanHold("*SC002")
    T_Hold(true)
    T_Val("pending", Pending)
    T_Hold(false)
    T_Up("SC002")
    Sleep 200
    T_Mark("ready-after-up")                ; 넣어 둔 키를 뗐다가 곧바로 고른 키와 함께 다시 누름. 함께 누르기로 받는다
    LastChar := 0, CanHold("*SC002")
    T_HeldOnly(true)
    T_Val("ready-same-key", Ready("*SC002") "|" CanHold("*SC002"))    ; 기다리는 키의 반복 신호는 함께 누르기가 아니다 (길게 누르기 쪽이 계속 막는다)
    SawUp("~*SC002 up")
    T_Val("ready-after-up", Ready("*SC002"))
    T_HeldOnly(false)
    T_Up("SC002")
    Sleep 200
    T_Mark("settle")                        ; 받아 둔 Shift 를 다시 눌러 둔 뒤, 내용을 써 넣는 동안 손을 뗐다. 눌린 채로 두지 않는다
    T_Keys["vkA0|P"] := 1
    LastChar := 0, CanHold("*SC002")
    T_Together(true)
    T_Do(GrabDown, Grab, 0xA0, 0x2A)
    T_Up("SC002")
    T_Together(false)
    Sleep 200
    T_Val("held", Held.Count "|" IsObject(Grab))
    T_Keys["vkA0|P"] := 0
    T_Hold(true)
    T_Do(OnCombo, "SC019", "*SC019")
    T_Hold(false)
    T_Up("SC019")
    T_Val("held", Held.Count)
    T_Mark("refresh")                       ; 긴 글을 쓰는 동안 반복 신호가 끊긴 키. 쓰고 난 뒤에도 누르고 있는 키로 남는다 (줄에 서 있던 반복 신호가 새 누름으로 읽히지 않게)
    SetTimer Sweep, 0
    Holding["SC030"] := A_TickCount - GoneMs - 100
    T_Hold(true)
    T_Do(OnCombo, "SC019", "*SC019")
    T_Val("fresh", A_TickCount - Holding.Get("SC030", 0) < 1000)
    Holding.Delete("SC030")
    T_Hold(false)
    T_Up("SC019")
    T_Mark("nested")                        ; 바깥에서 고른 키를 떼어 둔 동안 그 안에서 불린 다른 누름. 떼어 둔 표시를 지우지 않는다
    T_HeldOnly(true)
    if TrigMod
        T_Keys[TrigName] := 0
    Lifted := true
    T_Do(OnCombo, "SC019", "*SC019")
    T_Val("lifted-kept", Lifted)
    Lifted := false
    T_HeldOnly(false)
    T_Up("SC019")
    T_Mark("soft-hold")                     ; 다른 프로그램이 눌러 준 Ctrl 같은 고른 키 (키보드로 직접 누른 것으로 보이지 않는다). 쓴 뒤 되돌린다
    if TrigMod {
        T_Keys[TrigName] := 1
        T_Do(TriggerDown)
        T_Do(OnCombo, "SC019", "*SC019")
        T_Val("pressed", Pressed "|" Marked)
        T_Keys[TrigName] := 0
        T_Release()
        T_Val("pressed-after-up", Pressed "|" TrigDown "|" Marked)
        T_Up("SC019")
        T_Do(TriggerDown)                   ; 써 넣는 동안 뗀 경우: 뗀 신호가 줄에 서 있다가 되돌리기 전에 처리된다. 되돌리지 않는다
        T_Keys[TrigName] := 1
        DllCall("PostMessage", "Ptr", A_ScriptHwnd, "UInt", 0x5556, "Ptr", 0, "Ptr", 0)
        T_Do(OnCombo, "SC019", "*SC019")
        T_Val("pressed", Pressed "|" TrigDown)
        T_Up("SC019")
        Sleep 150
    }
    T_Mark("menu")                          ; 기다리는 동안 이 프로그램의 메뉴가 열림. 쓰지도 보내지도 않고 뗄 때까지 막아만 둔다
    LastChar := 0, CanHold("*SC002")
    Held["vkA0"] := true                    ; 받아 둔 Shift 를 다시 눌러 두었고, 손은 이미 뗐다. 메뉴가 닫히는 대로 뗀다
    T_Menu(1)
    Sleep 50
    T_Val("after-menu", Pending "|" PendLong "|" IsObject(Grab) "|" Held.Count)
    Sleep GoneMs + 300
    T_Val("released", Pending "|" PendLong)
    T_Mark("menu-idle")                     ; 메뉴가 열려 있는 동안 누른 키는 가로채지 않는다 (메뉴가 받는다)
    LastChar := 0
    Holding["SC019"] := A_TickCount
    SawUp("~*SC019 up")                     ; 메뉴가 열려 있지 않을 때는 뗌을 처리하는 함수(KeyUp)가 푼다
    T_Val("holding-kept", Holding.Has("SC019"))
    T_Menu(2)
    T_Val("canhold-after-menu", CanHold("*SC002"))
    T_Up("SC002")
    Sleep 200
    T_Mark("menu-key")                      ; 메뉴 키. 뗀 신호만 지나가도 바로 가기 메뉴가 열리므로, 누름을 막았을 때만 뗌도 막는다
    LastChar := A_TickCount                 ; 글자를 막 친 뒤: 누름을 막지 않으므로 뗌도 막지 않는다
    T_Val("menu-passed", MenuReady("*SC15D") "|" MenuCanHold("*SC15D") "|" MenuUp("*SC15D up"))
    LastChar := 0                           ; 쉬었다가 누름: 막고 기다린다. 뗌도 막고, 뗐다는 것을 적어 둔다
    T_Val("menu-taken", MenuReady("*SC15D") "|" MenuCanHold("*SC15D") "|" MenuUp("*SC15D up") "|" PendUp)
    T_Up("SC15D")
    Sleep 200
    T_HeldOnly(true)                        ; 고른 키와 함께
    T_Val("menu-combo", MenuReady("*SC15D") "|" MenuUp("*SC15D up"))
    T_HeldOnly(false)
    Passing["SC15D"] := A_TickCount
    T_Up("SC15D")
    T_Val("menu-forgotten", Passing.Has("SC15D"))
    Watch("SC15D")                          ; 메뉴 키 자리는 넣어 둔 것이 없어도 메뉴 키로 본다
    T_Val("menu-watched", IsMenuKey("SC15D") "|" IsMenuKey("SC002"))
    Watch("SC15D", false)
    Items["SC06B"] := NewItem(0x5D, 0x6B)   ; 다른 프로그램이 메뉴 키로 바꿔 보낸 키: 자리는 달라도 키 번호가 메뉴 키(vk5D)이면 메뉴 키로 다룬다
    Watch("SC06B")
    T_Val("menu-by-vk", IsMenuKey("SC06B") "|" IsMenuKey("SC002"))
    LastChar := A_TickCount                 ; 메뉴 키 자리는 막지 않은 것으로 해 두고
    MenuReady("*SC15D"), MenuCanHold("*SC15D")
    LastChar := 0                           ; 이 키의 누름을 막는다. 막았는지는 키마다 따로 적으므로, 메뉴 키 자리의 뗌은 막지 않는다
    ; 뗌 단축키의 이름은 처음 만든 때의 것이 넘어온다. 앞에 ~ 가 붙은 이름이어도 자리를 맞게 읽는다
    T_Val("menu-vk-taken", MenuReady("*SC06B") "|" MenuCanHold("*SC06B") "|" MenuUp("*SC15D up") "|" MenuUp("*SC06B up") "|" MenuUp("~*SC06B up"))
    T_Up("SC06B")                           ; 짧게 친 것: 그 자리의 원래 키가 아니라 메뉴 키로 다시 보낸다
    Sleep 200
    Items["SC06B"] := NewItem(0x99, 0x6B)   ; 같은 자리가 보통 키로 바뀌어 다시 저장됨: 막았다고 적어 둔 것을 지운다
    Watch("SC06B")
    T_Val("menu-role", IsMenuKey("SC06B") "|" MenuTaken.Has("SC06B") "|" MenuUp("*SC06B up"))
    LastChar := 0
    T_Val("plain-taken", Ready("*SC06B") "|" CanHold("*SC06B") "|" MenuTaken.Has("SC06B"))
    T_Up("SC06B")                           ; 보통 키를 짧게 친 것: 자리 번호만 보낸다
    Sleep 200
    Items.Delete("SC06B")
    Watch("SC06B", false)
    T_Mark("numpad")                        ; 숫자판 1 자리: NumLock 켜짐, 꺼짐. 글자 키는 지금 자판의 그 자리 키로. Pause 는 자리 번호만
    TapKey("SC04F", true), TapKey("SC04F", false), TapKey("SC01E", true), TapKey("SC045", false)
    Items["SC04F"] := NewItem(0x5D, 0x4F)   ; 숫자판 자리가 메뉴 키로 오는 경우: NumLock 이 켜져 있어도 메뉴 키로 보낸다
    TapKey("SC04F", true)
    Items.Delete("SC04F")
    T_Twins()
    T_Shortcuts()
    T_Mark("pause")                         ; 잠시 끄기와 다시 켜기
    T_Do(TogglePause)
    T_Val("paused", Paused "|" A_IsSuspended "|" A_IconTip "|" Hint() "|" Conf("Paused"))
    T_Do(TogglePause)
    T_Val("resumed", Paused "|" A_IsSuspended "|" A_IconTip "|" Conf("Paused"))
    T_Mark("text")
    T_Val("sec", SecText(350) "|" SecText(1000) "|" SecText(200))
    T_Val("repeats", Repeats(0x08) Repeats(0x25) Repeats(0x41) Repeats(0x70))
    ; 둘이 거의 동시에 켜졌을 때 먼저 켜진 쪽 가리기: 켜진 때를 모르면 먼저 켜진 것으로, 같으면 번호가 작은 쪽이 먼저
    T_Val("older", IsOlder(0, 9, 5, 2) IsOlder(5, 9, 0, 2) IsOlder(10, 9, 5, 2) IsOlder(5, 9, 10, 2) IsOlder(5, 9, 5, 2) IsOlder(5, 2, 5, 9))
    ; 윈도우의 '시작 앱'에서 꺼 둔 표시 읽기. 시험용으로 만든 레지스트리 자리에 값을 적어 보고 지운다
    keep := StartApproved, StartApproved := T_Reg "\StartupFolder", Custom := false
    off := StartDisabled()                                  ; 값이 없음 → 켜 둔 것
    RegWrite "030000000000000000000000", "REG_BINARY", StartApproved, AppId ".lnk"
    off .= StartDisabled()                                 ; 첫 바이트 03 → 꺼 둔 것
    RegWrite "020000000000000000000000", "REG_BINARY", StartApproved, AppId ".lnk"
    off .= StartDisabled()                                 ; 첫 바이트 02 → 켜 둔 것
    RegDeleteKey T_Reg
    StartApproved := keep, Custom := true
    T_Val("startup-off", off)
    T_Mark("end")
    ExitApp
}

; 같은 자리에 파일이 둘 남은 경우 (키 번호가 바뀌어 다시 저장했는데 옛 파일을 지우지 못했을 때): 나중에 저장한 것을 읽고,
; 저장하거나 지울 때 나머지를 치운다. 파일 이름 순서로는 vk5D 가 vk78 보다 먼저 읽힌다
T_Twins() {
    a := DataDir "\vk78sc043.dat", b := DataDir "\vk5Dsc043.dat"
    SaveData("vk78sc043", "f9", "fake-twin-1"), SaveData("vk5Dsc043", "apps", "fake-twin-2")
    FileSetTime "20200101000000", a, "M"
    LoadItems()
    T_Val("twin-newer-first", Items["SC043"].id "|" Items["SC043"].name "|" IsMenuKey("SC043"))
    FileSetTime "20190101000000", b, "M"
    Items.Delete("SC043")
    LoadItems()
    T_Val("twin-newer-last", Items["SC043"].id "|" Items["SC043"].name "|" IsMenuKey("SC043"))
    T_Val("twin-keep", DropFiles(0x43, "vk78sc043") "|" (!!FileExist(a)) "|" (!!FileExist(b)))
    SaveData("vk5Dsc043", "apps", "fake-twin-2")
    T_Val("twin-drop", DropFiles(0x43) "|" (!!FileExist(a)) "|" (!!FileExist(b)))
    Items.Delete("SC043")
    Watch("SC043", false)
}

; 고른 키와 넣어 둔 키(P)가 함께 눌렸지만 다른 단축키인 경우. 가로채지 않는다 (고른 키가 Caps Lock 같은 키이면 겹칠 단축키가 없어 전처럼 받는다)
T_Shortcuts() {
    T_Mark("shortcut")
    T_Hold(true)
    got := ""
    for vk, name in ModNames {              ; 고른 키 말고 Ctrl, Shift, Alt, Windows 키를 하나씩 더 누름. 고른 키 자신은 세지 않는다
        if vk = TrigVK
            continue
        T_Keys[name] := 1
        got .= Ready("*SC019")
        T_Keys[name] := 0
    }
    T_Val("extra-mod", got "|" Ready("*SC019"))
    Caught["160|42"] := true                ; 길게 누르는지 기다리는 동안 받아 둔 왼쪽 Shift 도 누른 것으로 본다
    T_Val("extra-caught", Ready("*SC019"))
    Caught.Clear()
    T_Keys["LShift|P"] := 1                 ; Shift 를 누른 채 숫자판을 누르면 윈도우는 Shift 를 뗀 것으로 안다. 숫자판일 때만 키보드에서 받은 상태를 본다
    T_Val("extra-numpad", OtherShortcut("SC04F") OtherShortcut("SC052") OtherShortcut("SC053") OtherShortcut("SC04A") OtherShortcut("SC14F") OtherShortcut("SC019"))
    T_Keys["LShift|P"] := 0
    ; 두 누름 사이의 틈: 키보드로 누른 고른 키, 다른 프로그램이 보낸 고른 키와 키보드로 누른 P, 둘 다 다른 프로그램이 보낸 것
    phys := [1, 0, 0], item := [0, 1, 0], got := ""
    loop 3 {
        T_Keys[TrigName "|P"] := phys[A_Index], T_Keys["SC019|P"] := item[A_Index]
        got .= "|"
        for ms in [0, 6, 14, 25] {
            T_Ago(ms)
            got .= Ready("*SC019")
        }
    }
    T_Val("burst", got)
    T_Keys[TrigName "|P"] := 0, T_Keys["SC019|P"] := 0
    T_Ago(1000)
    Passing["SC019"] := A_TickCount         ; 단축키로 지나가게 둔 키를 계속 누르고 있다. Shift 를 먼저 떼어도 반복 신호로 내용이 써지지 않는다
    T_Val("repeat-after-pass", Ready("*SC019"))
    CanHold("*SC019"), SawUp("~*SC019 up")  ; 가로채지 않은 누름에서는 AutoHotkey 가 뗌의 조건까지 물어 온다. 뗀 것으로 읽지 않는다
    T_Val("still-passing", Passing.Has("SC019") "|" Ready("*SC019"))
    CanHold("*SC019"), SawUp("~*SC019 up")
    SawUp("~*SC019 up")                     ; 뗀 것은 그 자리에서 적는다. 곧바로 다시 누르면 새 누름이다
    T_Val("again-after-pass", Passing.Has("SC019") "|" Ready("*SC019"))
    T_Hold(false)
    T_Keys["LControl"] := 1                 ; 길게 누르기는 고른 키와 상관없이 Ctrl 같은 키를 누르고 있으면 받지 않는다
    LastChar := 0
    T_Val("hold-with-ctrl", CanHold("*SC002"))
    T_Keys["LControl"] := 0
    T_Trigger()
    if TrigVK = 0xA5 {                      ; 오른쪽 Alt: AltGr 이 있는 자판이면 끼어드는 왼쪽 Ctrl 은 세지 않는다. AltGr 이 없는 자판이면 센다
        T_Hold(true)
        T_Keys["LControl"] := 1
        AltGrSeen[ActiveLayout()] := true
        got := Ready("*SC019")
        AltGrSeen[ActiveLayout()] := false
        T_Val("altgr-ctrl", got "|" Ready("*SC019"))
        AltGrSeen.Clear()
        T_Keys["LControl"] := 0
        T_Hold(false)
    }
}

; 고른 키의 누름을 받는 조건들 (SawTrig, TrigTake, TrigLetUp)과, 길게 누르는지 기다리는 동안 온 단축키
T_Trigger() {
    global TrigClock, TrigVK, LastChar
    if !TrigMod {
        got := ""
        for name in ["", "LAlt", "RControl", "LWin", "RShift"] {    ; 고른 키를 누를 때 함께 눌려 있던 키. Caps Lock 은 Shift 만으로는 놓치지 않는다
            if name != ""
                T_Keys[name] := 1
            got .= TrigTake() TrigLetUp() TrigLetUp() " "
            if name != ""
                T_Keys[name] := 0
        }
        keep := TrigVK, TrigVK := 0x09, T_Keys["RShift"] := 1       ; Tab 이면 Shift+Tab 도 지나가게 둔다
        got .= TrigTake() TrigLetUp()
        TrigVK := keep, T_Keys["RShift"] := 0
        T_Val("trigger-take", got)
        got := TrigTake() TrigLetUp() TrigTake() TrigLetUp()        ; 떼지 않은 채 Shift 를 먼저 뗌: 반복 신호도 뗄 때까지 지나간다
        TrigLetUp()                                                 ; 뗌
        T_Val("trigger-still-passing", got "|" TrigTake() TrigLetUp())
        TrigTake(), T_Do(TriggerDown), T_Keys["LAlt"] := 1          ; 막아 둔 채 누르고 있는 동안 Alt 를 더 눌러도 반복 신호를 놓치지 않는다
        T_Val("trigger-repeat", TrigTake() "|" TrigLetUp())
        T_Keys["LAlt"] := 0
        T_Release()
        return
    }
    TrigClock := 0
    T_Do(TriggerDown)                       ; 줄을 서서 불리는 쪽은 시각을 건드리지 않는다
    got := TrigClock "|" SawTrig()
    T_Val("trigger-clock", got "|" (ClockMs() - TrigClock < 500))
    T_Release()
    T_Mark("burst-while-waiting")           ; 기다리는 동안 단축키(고른 키+Shift+P)가 한꺼번에 옴. 기다리던 키를 먼저 보내고 온 순서 그대로 다시 보낸다
    LastChar := 0, CanHold("*SC002")
    T_Together(true)
    SawTrig(), T_Do(TriggerDown), T_Do(GrabDown, Grab, TrigVK, TrigSC)
    TrigClock := 0
    T_Val("caught", TrigCaught() "|" SawTrig() "|" TrigClock)       ; 받아 둔 채 누르고 있어서 오는 반복 신호로는 시각을 고치지 않는다
    SawTrigUp(), SawTrig()                  ; 뗀 것이 아직 처리되지 않았어도 다시 누른 것이면 시각을 새로 적는다
    T_Val("again", ClockMs() - TrigClock < 500)
    T_Do(GrabDown, Grab, 0xA0 + (TrigVK = 0xA0), 0x2A)
    T_Val("ready", Ready("*SC019") "|" CanHold("*SC019"))
    T_Do(GrabDown, Grab, 0x50, 0x19), T_Do(GrabUp, Grab, 0x50, 0x19)
    T_Do(GrabUp, Grab, 0xA0 + (TrigVK = 0xA0), 0x2A), T_Do(GrabUp, Grab, TrigVK, TrigSC)
    T_Val("marked", Marked "|" TrigCaught() "|" Held.Count)
    T_Release()
    T_Up("SC002")
    T_Together(false)
    Sleep 200
    T_Mark("person-while-waiting")          ; 기다리는 동안 손으로 고른 키를 누르고 조금 뒤 P 를 누름. 윈도우는 고른 키가 눌린 것을 아직 모르지만 내용을 쓴다
    LastChar := 0, CanHold("*SC002")
    T_Together(true)
    SawTrig(), T_Do(TriggerDown), T_Do(GrabDown, Grab, TrigVK, TrigSC)
    T_Ago(300)
    global TrigSeen := A_TickCount - GraceMs - 50
    T_Val("ready", Ready("*SC019"))
    phys := Format("vk{:02X}|P", TrigVK), T_Keys[phys] := 1
    T_Keys[TrigName] := 1, T_Keys[TrigName "|P"] := 1               ; 다시 보낸 뒤에는 윈도우도 안다
    T_Do(OnCombo, "SC019", "*SC019")
    T_Val("held", Held.Count)               ; 우리가 눌러 둔 키로 적어 둔다 (뗌을 놓쳐도 Settle 이 뗀다)
    T_Keys[TrigName] := 0, T_Keys[TrigName "|P"] := 0, T_Keys[phys] := 0
    T_Do(GrabUp, Grab, TrigVK, TrigSC)
    T_Release()
    T_Up("SC019"), T_Up("SC002")
    T_Together(false)
    Sleep 200
    T_Val("clean", Marked "|" Held.Count "|" IsObject(Grab) "|" Pending)
    T_Mark("item-first")                    ; 넣어 둔 키를 먼저, 고른 키를 나중에 눌러 길게 누르기가 됨. 고른 키를 떼어도 시작 메뉴가 열리지 않게 가린다
    LastChar := 0, CanHold("*SC002")
    T_Do(TriggerDown), T_Do(GrabDown, Grab, TrigVK, TrigSC)
    Sleep 600
    T_Val("typed", Pending "|" PendLong "|" Marked)
    T_Release()
    T_Up("SC002")
    T_Val("clean", Marked "|" Held.Count)
    T_Mark("shortcut-end")
}
