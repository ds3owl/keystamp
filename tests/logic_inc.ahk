; 시험용. /include 로 본 스크립트 앞에 끼운다.
; 키를 실제로 보내지 않고 보낼 것을 파일에 적은 뒤, 키를 눌렀을 때 불리는 함수들을 직접 불러 본다.
T_Out := EnvGet("QI_TEST_OUT")
Send(keys) => T_Log("Send|" keys)
SendText(text) => T_Log("SendText|" text)
OnError T_Error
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

T_Run() {
    global TrigDown, TrigSeen, LastChar, LongPress, Custom, StartApproved
    T_Val("start", Trigger "|" Items.Count "|" TrigMod "|" TrigMask)
    T_Mark("combo")                         ; 고른 키를 누른 채 넣어 둔 키(P)를 누름
    TriggerDown()
    T_Val("held", TriggerHeld())
    T_Val("ready", Ready("*SC019"))
    OnCombo("SC019", "*SC019")
    T_Val("holding", Holding.Has("SC019"))
    T_Mark("combo-repeat")                  ; 누르고 있는 동안 오는 반복 신호
    OnCombo("SC019", "*SC019")
    T_Mark("combo-unknown")                 ; 넣어 둔 것이 없는 키
    OnCombo("SC030", "*SC030")
    T_Mark("up-after-use")                  ; 내용을 쓴 뒤 고른 키를 먼저 뗌. 넣어 둔 키는 뗄 때까지 막아 둔다
    TriggerUp()
    T_Val("down-after-up", TrigDown)
    T_Val("ready-while-holding", Ready("*SC019"))
    T_Val("ready-other", Ready("*SC002"))
    KeyUp("SC019", "")
    T_Val("ready-after-keyup", Ready("*SC019"))
    T_Mark("tap")                           ; 고른 키만 짧게 눌렀다 뗌
    TriggerDown()
    TriggerUp()
    T_Mark("stale")                         ; 뗀 신호를 놓친 채 오래 지남
    TrigDown := true, TrigSeen := A_TickCount - StaleMs - 1000
    T_Val("stale-held", TriggerHeld())
    T_Mark("unreadable")                    ; 저장 파일을 읽지 못하는 키(2)
    TriggerDown()
    OnCombo("SC003", "*SC003")
    TriggerUp()
    KeyUp("SC003", "")
    T_Val("entry-open", IsObject(Entry) && DllCall("IsWindowVisible", "Ptr", Entry.Hwnd))
    T_Mark("canhold")                       ; 길게 누르기를 받을 때와 받지 않을 때
    LastChar := 0
    T_Val("canhold", CanHold("*SC002"))
    LastChar := A_TickCount
    T_Val("canhold-typing", CanHold("*SC002"))
    LastChar := 0
    Passing["SC002"] := A_TickCount         ; 통과시킨 키를 아직 누르고 있음
    T_Val("canhold-passing", CanHold("*SC002"))
    Passing.Delete("SC002")
    LongPress := false                      ; 길게 누르기를 꺼 둠
    T_Val("canhold-off", CanHold("*SC002"))
    LongPress := true
    T_Mark("long")                          ; 넣어 둔 키(1)만 길게 누르고 0.6초 뒤에 뗌
    SetTimer () => KeyUp("SC002", ""), -600
    OnLetter("SC002", "*SC002")
    T_Val("pending", Pending)
    T_Mark("short")                         ; 0.1초 만에 뗌
    SetTimer () => KeyUp("SC002", ""), -100
    OnLetter("SC002", "*SC002")
    T_Val("pending", Pending)
    T_Mark("long-no-up")                    ; 길게 눌렀는데 뗀 신호를 놓침
    began := A_TickCount
    OnLetter("SC002", "*SC002")
    T_Val("gave-up", (A_TickCount - began > 2000) "|" Pending)
    T_Mark("numpad")                        ; 숫자판 1 자리: NumLock 켜짐, 꺼짐. 글자 키는 그대로
    TapKey("SC04F", true), TapKey("SC04F", false), TapKey("SC01E", true)
    T_Mark("pause")                         ; 잠시 끄기와 다시 켜기
    TogglePause()
    T_Val("paused", Paused "|" A_IsSuspended "|" A_IconTip "|" Hint())
    TogglePause()
    T_Val("resumed", Paused "|" A_IsSuspended "|" A_IconTip)
    T_Mark("text")
    T_Val("sec", SecText(350) "|" SecText(1000) "|" SecText(200))
    T_Val("repeats", Repeats(0x08) Repeats(0x25) Repeats(0x41) Repeats(0x70))
    ; 윈도우의 '시작 앱'에서 꺼 둔 표시 읽기. 시험용으로 만든 레지스트리 자리에 값을 적어 보고 지운다
    keep := StartApproved, StartApproved := "HKCU\Software\KeystampTest\StartupFolder", Custom := false
    off := StartDisabled()                                  ; 값이 없음 → 켜 둔 것
    RegWrite "030000000000000000000000", "REG_BINARY", StartApproved, AppId ".lnk"
    off .= StartDisabled()                                 ; 첫 바이트 03 → 꺼 둔 것
    RegWrite "020000000000000000000000", "REG_BINARY", StartApproved, AppId ".lnk"
    off .= StartDisabled()                                 ; 첫 바이트 02 → 켜 둔 것
    RegDeleteKey "HKCU\Software\KeystampTest"
    StartApproved := keep, Custom := true
    T_Val("startup-off", off)
    T_Mark("end")
    ExitApp
}
