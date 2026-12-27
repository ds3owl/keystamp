; 시험용. /include 로 본 스크립트 앞에 끼운다. desk.py 의 보이지 않는 데스크톱에서 쓴다.
; 키보드를 지켜보는 부분(InputHook)의 시작·멈춤·기다림을 가짜로 바꾼다. 그래서 키보드를 전혀 지켜보지 않고, 쓰는 사람의 타자도 건드리지 않는다.
; 시험은 창 메시지로 '이 키를 눌렀다', '뗐다'를 알려 주고, 여기서 그것을 '키 고르기'가 걸어 둔 함수에 그대로 넘긴다.
; 써 넣으려는 것은 실제로 보내지 않고 파일에 적는다.
T_Out := EnvGet("QI_TEST_OUT")
T_Hook := 0                    ; 가장 최근에 시작한 것 ('키 고르기'가 기다리는 동안에는 그것)
A_IconHidden := true
InputHook.Prototype.DefineProp("Start", {Call: T_Start})
InputHook.Prototype.DefineProp("Stop", {Call: (h) => h.T_On := false})
InputHook.Prototype.DefineProp("Wait", {Call: T_Wait})
InputHook.Prototype.DefineProp("KeyOpt", {Call: (*) => 0})
Send(keys) => T_Log("Send|" keys)
SendText(text) => T_Log("SendText|" text)
WinActive(*) => 1              ; 보이지 않는 데스크톱에는 앞에 있는 창이 없으므로, 설정 창이 앞에 있는 것으로 알게 한다
OnError T_Error
OnMessage 0x8001, T_Key        ; wParam = 키 번호 (0x10000 을 더하면 누름, 아니면 뗌), lParam = 위치 번호
OnMessage 0x8002, T_Cmd        ; wParam = 할 일, lParam = 위치 번호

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

T_Error(err, mode) {
    try T_Log("ERROR|" err.Message "|" err.What "|" err.Line)
    return 1
}

T_Start(h) {
    global T_Hook
    h.T_On := true, T_Hook := h
}

T_Wait(h, *) {
    while h.T_On
        Sleep 15
}

T_Key(wp, lp, *) {
    h := T_Hook
    if !(h && h.T_On)
        return (T_Log("NoHook"), 0)
    f := (wp & 0x10000) ? h.OnKeyDown : h.OnKeyUp
    if f
        f(h, wp & 0xFFFF, lp)
    return 1
}

T_Cmd(wp, lp, *) {
    global Pending, PendLong, PendUp
    sc := Format("SC{:03X}", lp)
    switch wp {
        case 1:                    ; 10초 동안 아무 키도 오지 않은 것처럼 기다림을 끝낸다
            if T_Hook
                T_Hook.T_On := false
        case 2:                    ; 지금 상태를 적는다
            T_Log("State|" A_IsSuspended "|" Items.Count "|" Trigger "|" Holding.Count)
        case 3:                    ; 누르고 있을 키를 누른 채 이 자리의 키를 눌렀다 뗀다
            TriggerDown()
            OnCombo(sc, "*" sc)
            TriggerUp()
            KeyUp(sc, "")
        case 4:                    ; 이 자리의 키를 지금 누르고 있는 것으로 해 둔다 (단추를 누른 Enter 처럼)
            Passing[sc] := A_TickCount
        case 5:                    ; 트레이 메뉴의 잠시 끄기
            TogglePause()
        case 6:                    ; 지금 자판에 AltGr 이 있는 것으로(1), 없는 것으로(0) 해 둔다
            AltGrSeen[ActiveLayout()] := !!lp
        case 7:                    ; 이 프로그램의 메뉴가 열린다
            MenuOpens()
        case 8:                    ; 이 자리의 키로 내용을 쓴 뒤 아직 누르고 있는 것으로 해 둔다 (함께 누르기)
            Holding[sc] := A_TickCount
        case 9:                    ; 이 자리의 키를 길게 눌러 내용을 쓴 뒤 아직 누르고 있는 것으로 해 둔다
            Pending := sc, PendLong := true, PendUp := false
        case 10:                   ; 8 로 해 둔 것을 푼다
            if Holding.Has(sc)
                Holding.Delete(sc)
        case 11:                   ; 새로 생긴 스레드가 Critical 로 시작하는지 적는다 (이 알림을 받은 스레드가 새 스레드이다)
            T_Log("Crit|" A_IsCritical)
        case 12:                   ; 트레이 메뉴의 끝내기를 고른다 (메뉴 항목을 고르면 윈도우가 보내는 알림을 그대로 보낸다)
            m := A_TrayMenu.Handle
            loop DllCall("GetMenuItemCount", "Ptr", m, "Int") {
                buf := Buffer(600, 0)
                DllCall("GetMenuStringW", "Ptr", m, "UInt", A_Index - 1, "Ptr", buf, "Int", 290, "UInt", 0x400)
                if StrGet(buf) = T("trayExit") {
                    DllCall("PostMessage", "Ptr", A_ScriptHwnd, "UInt", 0x111, "Ptr", DllCall("GetMenuItemID", "Ptr", m, "Int", A_Index - 1, "UInt"), "Ptr", 0)
                    return 1
                }
            }
            T_Log("NoExitItem")
        case 13:                   ; 주 창에 적어 둔 상태를 지운다 (상태를 적어 두지 않는 0.1.2 까지의 것처럼)
            DllCall("RemoveProp", "Ptr", A_ScriptHwnd, "Str", AppId "State", "Ptr")
        case 14:                   ; 이 자리의 키를 메뉴 키로 다루는지 적는다
            T_Log("Menu|" IsMenuKey(sc) "|" (Items.Has(sc) ? Items[sc].id : ""))
    }
    return 1
}
