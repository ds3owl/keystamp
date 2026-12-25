; 사이트에 실을 그림을 뽑을 때 쓴다. /include 로 본 스크립트 앞에 끼운다.
; 키를 지켜보지도 가로채지도 않게 하고(단축키와 InputHook 을 끈다), 설정 창을 화면 밖 자리에 포커스 없이 띄운다.
; 그래서 쓰는 사람의 화면에 아무것도 보이지 않고, 가짜 자료에 넣어 둔 키(P, A 등)를 눌러도 아무 일도 일어나지 않는다.
T_Out := EnvGet("QI_TEST_OUT")
A_IconHidden := true
Hotkey(*) => 0
InputHook.Prototype.DefineProp("Start", {Call: (*) => 0})
OnError T_Error
SetTimer () => (BuildEntry(), Entry.Opt("+Owner"), Entry.Show("NA x-20000 y-20000"), T_Log("Built|" Entry.Hwnd)), -700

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
