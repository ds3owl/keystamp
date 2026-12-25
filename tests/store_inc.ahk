; 시험용. /include 로 본 스크립트 앞에 끼운다. Microsoft Store 판(MSIX 꾸러미)에서만 쓰는 처리를 본다.
; 키를 지켜보지도 가로채지도 않고(단축키와 InputHook 을 끈다) 창도 띄우지 않는다. 결과를 저장 폴더의 store_log.txt 에 적고 끝낸다.
T_Dir := ""
for T_Arg in A_Args
    if T_Arg != "/background"
        T_Dir := T_Arg
T_Out := T_Dir "\store_log.txt"
A_IconHidden := true
Hotkey(*) => 0
InputHook.Prototype.DefineProp("Start", {Call: (*) => 0})
OnError T_Error
SetTimer T_Run, -700

T_Val(name, value) => T_Log("VAL|" name "|" value)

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

; 윈도우가 알려 주는 실행 종류 (0 = 직접 켬, 1020 = 시작 작업). 꾸러미가 아니면 none.
T_Kind() {
    try {
        app := RtStatics("Windows.ApplicationModel.AppInstance", "{9D11E77F-9EA6-47AF-A6EC-46784C5BA254}")
        ComCall(7, app, "Ptr*", &ptr := 0)
        if !ptr
            return "none"
        args := ComValue(13, ptr)
        ComCall(6, args, "Int*", &kind := 0)
        return kind
    } catch as e
        return "ERR " e.Message
}

; 시작 작업의 상태 (0 = 꺼짐, 1 = 윈도우 설정에서 끔, 2 = 켜짐)
T_State() {
    try {
        ComCall(8, StartTask(), "Int*", &state := 0)
        return state
    } catch as e
        return "ERR " e.Message
}

T_Run() {
    T_Val("packaged", Packaged)
    T_Val("kind", T_Kind())
    T_Val("byWindows", StartedByWindows())
    T_Val("background", Background)
    if Packaged {
        T_Val("state0", T_State())
        T_Val("on0", TaskOn())
    }
    T_Val("enable", SetAutoStart(true))
    if Packaged
        T_Val("state1", T_State())
    T_Val("ini1", Conf("AutoStart"))
    T_Val("link1", FileExist(StartLink) ? 1 : 0)
    T_Val("disable", SetAutoStart(false))
    if Packaged
        T_Val("state2", T_State())
    T_Val("ini2", Conf("AutoStart"))
    T_Val("link2", FileExist(StartLink) ? 1 : 0)
    T_Val("done", 1)
    ExitApp
}
